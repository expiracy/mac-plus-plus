// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: Accessibility only; the card hangs under the System
// Settings window and follows it, with the app's icon on it to drag into the list; Screen Recording and
// translations removed.

import AppKit
import Combine
import SwiftUI

/// The floating permission guide: a small non-activating card that appears
/// when a permission request sends the person to System Settings, walks them
/// through the steps and notices the grant by itself (the app's
/// permission refresh already observes it). It hangs under the Settings window,
/// so adding the app is one drag of its icon into the list above, shows only while
/// that window is in front, and goes once access is on or Settings is closed.
///
/// Nothing exists while the card is hidden: the window, the hosting view and
/// the Combine subscription are created on show and released on dismiss.
final class PermissionGuideOverlay {
    static let shared = PermissionGuideOverlay()

    private var panel: NSPanel?
    private var model: PermissionGuideModel?
    private var grantWatcher: AnyCancellable?
    private var dismissWork: DispatchWorkItem?
    private var staleWork: DispatchWorkItem?
    private var follow: Timer?
    /// Whether the Settings window has been seen since the card was asked for, so its closing can
    /// close the card too (rather than the card closing before Settings has had time to open).
    private var sawSettings = false
    private let windows = WindowListProvider()
    private let pollingDemandID = UUID()
    /// Long enough for the trip to System Settings and back; short enough
    /// that someone staring at a switch that is already on is not left alone.
    private static let staleAfter: TimeInterval = 12
    private static let settingsBundleID = "com.apple.systempreferences"

    private init() {}

    func show() {
        dismiss()
        let model = PermissionGuideModel()
        self.model = model
        let view = PermissionGuideCard(model: model, onStartOver: { Permissions.shared.startOver() }) { [weak self] in
            self?.dismiss()
        }
        // Choosing allowed apps may take time. Never suggest resetting those
        // choices based on the time spent in the new privacy pane.
        if !Permissions.supportsScopedAccess {
            let stale = DispatchWorkItem { [weak self] in
                model.stale = true
                // The hint makes the card taller once SwiftUI has laid it out.
                DispatchQueue.main.async { self?.place() }
            }
            staleWork = stale
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.staleAfter, execute: stale)
        }

        let host = NSHostingView(rootView: view)
        // Non-activating, so System Settings keeps focus while the card
        // floats above it; joins every Space so the trip back finds it.
        let panel = OverlayPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                                 styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .utilityWindow
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = host
        self.panel = panel
        sawSettings = false
        place()
        follow = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.place() }
        Permissions.shared.setActivePermissionSurface(pollingDemandID, visible: true)

        grantWatcher = Permissions.shared.$accessibilityScope
            .map(\.isGranted)
            .removeDuplicates()
            .filter { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                model.partial = Permissions.shared.accessibilityIsPartial
                model.granted = true
                model.stale = false
                self?.staleWork?.cancel()
                self?.scheduleDismiss()
            }
    }

    /// The success beat stays on screen for a moment, then the card leaves.
    private func scheduleDismiss() {
        dismissWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.dismiss() }
        dismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }

    func dismiss() {
        dismissWork?.cancel()
        dismissWork = nil
        staleWork?.cancel()
        staleWork = nil
        follow?.invalidate()
        follow = nil
        grantWatcher = nil
        panel?.orderOut(nil)
        panel = nil
        model = nil
        Permissions.shared.setActivePermissionSurface(pollingDemandID, visible: false)
    }

    /// Dock under the Settings window, wherever it is now, and show only while that window is the one in
    /// front: switch to another app and the card steps aside, come back and it is there again. Close
    /// once Settings has come and gone.
    private func place() {
        guard let panel, let model else { return }
        let settingsApp = NSRunningApplication.runningApplications(withBundleIdentifier: Self.settingsBundleID).first
        let settings = settingsApp.flatMap(settingsWindowFrame)
        if settings != nil {
            sawSettings = true
        } else if sawSettings, !model.granted {
            dismiss()
            return
        }
        guard let settings, settingsApp?.isActive == true || model.granted else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let screen = NSScreen.screens.first { $0.frame.intersects(settings) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame, let size = panel.contentView?.fittingSize else { return }
        let frame = PermissionDropdownPlacement.frame(size: size, settingsWindow: settings, visibleFrame: visible)
        if frame != panel.frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    /// The System Settings window's frame in AppKit coordinates, or nil while it isn't on screen.
    private func settingsWindowFrame(_ app: NSRunningApplication) -> CGRect? {
        guard let window = PermissionDropdownPlacement.settingsWindow(in: windows.snapshot(),
                                                                      ownerPid: app.processIdentifier)
        else { return nil }
        return AXCoordinateConverter.flipRect(window.frame, primaryHeight: WindowControlService.primaryHeight)
    }
}

/// The card's mutable state: `granted` flips once when the grant arrives;
/// `stale` once the wait has gone on long enough that the usual cause is an
/// entry left by an earlier copy of the app.
final class PermissionGuideModel: ObservableObject {
    @Published var granted: Bool
    @Published var partial = false
    @Published var stale: Bool

    init(granted: Bool = false, stale: Bool = false) {
        self.granted = granted
        self.stale = stale
    }
}

struct PermissionGuideCard: View {
    @ObservedObject var model: PermissionGuideModel
    var appURL = Bundle.main.bundleURL
    var scoped = Permissions.supportsScopedAccess
    let onStartOver: () -> Void
    let onClose: () -> Void
    @State private var iconHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text("One step left")
                    .font(.system(size: 13, weight: .semibold))
                Text(scoped ? "App control" : "Accessibility")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 12)
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Close")
                .accessibilityLabel("Close")
            }

            HStack(spacing: 14) {
                appIcon
                VStack(alignment: .leading, spacing: 6) {
                    stepRow(1, scoped ? "Open App control in Privacy & Security." : "Drag this icon into the list above.")
                    stepRow(2, scoped ? "Choose the apps mac++ can control." : "Turn mac++ on in that list.")
                    stepRow(3, "Come back. This card notices by itself.")
                }
            }

            HStack(spacing: 7) {
                if model.granted {
                    Image(systemName: model.partial ? "circle.lefthalf.filled" : "checkmark.circle.fill")
                        .foregroundStyle(model.partial ? .orange : .green)
                    Text(model.partial ? "Partial access" : "Permission granted!")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(model.partial ? .orange : .green)
                } else {
                    ProgressView()
                        .controlSize(.small)
                    Text("Waiting for the permission…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 2)

            if scoped, !model.granted {
                Button("Open System Settings") { Permissions.shared.openAccessibilitySettings() }
                    .controlSize(.small)
            } else if model.stale, !model.granted {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Already on in that list? That entry belongs to an earlier copy of the app. Start over to replace it.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Start over", action: onStartOver)
                        .controlSize(.small)
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(width: 340, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.regularMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )
        )
        .animation(.easeOut(duration: 0.2), value: model.granted)
        .animation(.easeOut(duration: 0.2), value: model.stale)
    }

    /// The app's icon, and the thing you drag: its payload is the app bundle itself.
    @ViewBuilder private var appIcon: some View {
        let image = MacPlusPlusLogo(size: 52)
            .scaleEffect(iconHovered && !model.granted ? 1.06 : 1)
            .animation(.easeOut(duration: 0.12), value: iconHovered)
        if appURL.pathExtension == "app", !model.granted {
            image
                .onDrag { NSItemProvider(contentsOf: appURL) ?? NSItemProvider() }
                .onHover { inside in
                    iconHovered = inside
                    if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
                }
                .help("Drag mac++ into the list")
                .accessibilityLabel("mac++, drag into the list")
        } else {
            image.accessibilityHidden(true)
        }
    }

    private func stepRow(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 16, height: 16)
                .background(Circle().fill(Color.accentColor))
            Text(text)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

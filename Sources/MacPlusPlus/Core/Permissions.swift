// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: only Accessibility is kept; asking for it opens its list
// in System Settings as well as macOS's prompt, with the guide card under that window.

import AppKit
import ApplicationServices
import Combine

/// Central place to check, request and watch Accessibility, the one permission the app needs: MacsPane
/// moves other apps' windows through it and MacsBored's event tap needs it. (Network Limiter can also use
/// Location, for Wi-Fi names: `WiFiNames`.)
final class Permissions: ObservableObject {
    static let shared = Permissions()

    static var supportsScopedAccess: Bool { PrivacySettings.supportsScopedAccess }
    @Published private(set) var accessibilityScope = AccessibilityScope.current()
    var accessibility: Bool { accessibilityScope.isGranted }
    var accessibilityIsPartial: Bool { accessibilityScope == .partial }

    private var activePermissionTimer: Timer?
    private var activationObserver: NSObjectProtocol?
    private var permissionSurfaceDemands: Set<UUID> = []
    private var currentPollInterval: TimeInterval?

    private init() {
        scheduleActivePermissionPolling()
        // Re-check the instant the user returns from System Settings, so the
        // state reflects immediately instead of waiting for the next poll.
        activationObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                                                    object: nil, queue: .main) { [weak self] _ in
            self?.refresh()
        }
    }

    deinit {
        activePermissionTimer?.invalidate()
        if let activationObserver { NotificationCenter.default.removeObserver(activationObserver) }
    }

    private func scheduleActivePermissionPolling() {
        let interval = PermissionPollingSupport.interval(visibleSurfaceCount: permissionSurfaceDemands.count,
                                                         accessibilityIsGranted: accessibility)
        guard interval != currentPollInterval else { return }
        currentPollInterval = interval
        activePermissionTimer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = interval * 0.4
        RunLoop.main.add(timer, forMode: .common)
        activePermissionTimer = timer
    }

    /// Visible permission UI owns a stable demand identifier so repeated
    /// SwiftUI appearances cannot accidentally leave an unbalanced timer.
    func setActivePermissionSurface(_ id: UUID, visible: Bool) {
        if visible {
            permissionSurfaceDemands.insert(id)
            refresh()
        } else {
            permissionSurfaceDemands.remove(id)
        }
        scheduleActivePermissionPolling()
    }

    /// A free, side-effect-free check suitable for frequent polling.
    func refresh() {
        let ax = AccessibilityScope.current()
        DispatchQueue.main.async {
            if self.accessibilityScope != ax { self.accessibilityScope = ax }
            // A flip can change which cadence applies (e.g. the grant
            // landed while the app was in the background).
            self.scheduleActivePermissionPolling()
        }
    }

    /// Several switches call this unconditionally. A partial grant is a valid
    /// choice, not an invitation to prompt for more on every toggle.
    func requestAccessibility() {
        guard !AXIsProcessTrusted() else {
            refresh()
            return
        }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        refresh()
        guard !trusted else { return }
        openAccessibilitySettings()
        PermissionGuideOverlay.shared.show()
    }

    /// Drops this app's entry from the list and asks again. The entry macOS
    /// keeps is bound to the app's code signature, so a copy signed
    /// differently (a local build, an update signed another way) finds the
    /// switch on and the permission gone; nothing short of removing the entry
    /// makes the system ask afresh. `tccutil` does that for the calling
    /// user's own entries with no privilege, and is the command Apple
    /// documents for the purpose.
    func startOver() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        // Off the main thread through the bounded runner: a stuck tccutil must
        // not hang the UI. The hop back also lets the button's click finish
        // before the card that holds the button is rebuilt by the new request.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            // A grant may have landed between the guide showing and this click.
            if !AXIsProcessTrusted() {
                _ = BoundedProcess.run("/usr/bin/tccutil", ["reset", "Accessibility", bundleID],
                                       timeout: 5, captureOutput: false)
            }
            DispatchQueue.main.async { self?.requestAccessibility() }
        }
    }

    func openAccessibilitySettings() {
        let url = PrivacySettings.url(for: "Privacy_Accessibility")
        if !NSWorkspace.shared.open(url), url != PrivacySettings.overview {
            NSWorkspace.shared.open(PrivacySettings.overview)
        }
    }
}

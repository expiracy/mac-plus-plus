// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the login switch and the way it follows macOS
// kept; the permission and the menu's size are mac++'s own rows, and the language, appearance, shortcut
// and feedback cards are removed.

import AppKit
import ServiceManagement
import SwiftUI

/// General: what belongs to mac++ as a whole and covers both tools.
struct GeneralSettings: View {
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var panel = MenuPanelFocus.shared
    @State private var permissionDemand = UUID()

    var body: some View {
        SettingsPageLayout("General") {
            SettingsCard(title: "Permissions") {
                SettingsRow(symbol: "hand.raised", title: "Accessibility",
                            caption: "Moving windows and seeing keys both need it. One grant covers both tools.") {
                    if permissions.accessibilityIsPartial {
                        Button("Choose Apps") { permissions.openAccessibilitySettings() }
                            .help("Some apps are left out in System Settings")
                    } else if permissions.accessibility {
                        Label("On", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Grant") { permissions.requestAccessibility() }.buttonStyle(.borderedProminent)
                    }
                }
            }
            SettingsCard(title: "Menu bar") {
                LaunchAtLoginRow(caption: "Both tools are ready whenever you are.")
                SettingsChoiceRow(symbol: "textformat.size", title: "Menu size", selection: $panel.size) {
                    ForEach(MenuSize.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
        }
        // Accessibility can change in System Settings while this shows.
        .onAppear { permissions.setActivePermissionSurface(permissionDemand, visible: true) }
        .onDisappear { permissions.setActivePermissionSurface(permissionDemand, visible: false) }
    }
}

/// Open at login: the switch, what macOS made of it, and the way to System Settings while it still
/// wants approval there.
struct LaunchAtLoginRow: View {
    let caption: String
    var controlSize: ControlSize = .regular

    // Seeded from the stored choice so the switch does not flash off while
    // the status read is still on its way.
    @State private var registration: LaunchAtLoginSupport.Registration =
        UserDefaults.standard.bool(forKey: DefaultsKey.launchAtLoginWanted) ? .enabled : .off
    @State private var failure: String?
    @State private var pending = false
    @State private var refreshID = UUID()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsRow(symbol: "power", title: "Open at login", caption: caption) {
                if pending { ProgressView().controlSize(.small) }
                // Waiting on approval it is still registered, so it reads on and
                // switching it off unregisters it, which also clears the note.
                Toggle("Open at login", isOn: Binding(get: { registration != .off }, set: { set($0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(controlSize)
                    .disabled(pending)
            }
            if registration == .needsApproval {
                Text("macOS still needs your approval. In System Settings, let mac++ open at login and run in the background.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open System Settings") { SMAppService.openSystemSettingsLoginItems() }
            } else if let failure {
                Text(failure)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: LaunchAtLoginSupport.settingsRefreshRequested)) { _ in
            refresh()
        }
    }

    // Reads come with every visit and activation, so they update the switch
    // quietly; only a change makes it wait. A read that replaces a change's
    // answer runs after that change, so it frees the switch too.
    private func refresh() {
        let requestID = UUID()
        refreshID = requestID
        LaunchAtLogin.refresh { current in
            guard refreshID == requestID else { return }
            registration = current
            failure = nil
            pending = false
        }
    }

    private func set(_ enabled: Bool) {
        let requestID = UUID()
        refreshID = requestID
        // Hold the switch where the user put it while the system answers,
        // instead of letting it spring back until the change lands.
        registration = enabled ? .enabled : .off
        failure = nil
        pending = true
        MacsBoredService.shared.setOpenAtLogin(enabled) { current, error in
            guard refreshID == requestID else { return }
            registration = current
            // Approval guidance follows current system status, including on a
            // fresh page, instead of retaining an error from a previous attempt.
            failure = current == .needsApproval ? nil : error?.localizedDescription
            pending = false
        }
    }
}

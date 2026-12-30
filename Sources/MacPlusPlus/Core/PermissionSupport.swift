// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: only Accessibility is kept.

import ApplicationServices
import Foundation

enum AccessibilityScope: Equatable {
    case missing, partial, granted

    // A partial grant still powers the apps the user selected.
    var isGranted: Bool { self != .missing }

    static func resolve(trusted: Bool, allApplications: () -> Bool?) -> Self {
        guard trusted else { return .missing }
        return allApplications() == false ? .partial : .granted
    }

    // Builds against older SDKs must still use the public 27.3 constants
    // on new systems. Cache only their addresses, never the user's answers.
    private static func constant(_ name: String) -> String? {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return symbol.load(as: Unmanaged<CFString>?.self)?.takeUnretainedValue() as String?
    }

    private static let targetKey = constant("kAXTrustedCheckOptionTargetBundleIdentifier")
    private static let allTargets = constant("kAXTrustedCheckTargetAllApplications")

    static func current() -> Self {
        resolve(trusted: AXIsProcessTrusted()) {
            guard #available(macOS 27.3, *), let targetKey, let allTargets else { return nil }
            return AXIsProcessTrustedWithOptions([targetKey: allTargets] as CFDictionary)
        }
    }
}

enum PrivacySettings {
    static var supportsScopedAccess: Bool {
        if #available(macOS 27.3, *) { return true }
        return false
    }

    static let overview = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")!

    // The extension's Accessibility route opens System & App Protection
    // Override on 27.3.
    static func url(for pane: String, scoped: Bool = supportsScopedAccess) -> URL {
        if scoped && pane == "Privacy_Accessibility" {
            return URL(string: "\(overview.absoluteString)?\(pane)")!
        }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!
    }
}

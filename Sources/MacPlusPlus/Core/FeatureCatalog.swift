// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the features are mac++'s own tools, all always
// installed, and the one permission is Accessibility, for the two that need it.

import Foundation

/// The app's features: mac++'s tools. A feature's name, icon and place (its panel tab, its Settings
/// page, its lessons) are read from here; `FeatureRuntime` ties each to the service that runs it.
enum AppFeature: String, CaseIterable, Identifiable {
    case windows = "macspane"
    case actions = "macsbored"
    case network = "network-limiter"

    var id: String { rawValue }

    /// The tool's own name.
    var tool: String {
        switch self {
        case .windows: "MacsPane"
        case .actions: "MacsBored"
        case .network: "Network Limiter"
        }
    }

    /// What it is for, in a plain word: its name in the panel and in Settings.
    var title: String {
        switch self {
        case .windows: "Windows"
        case .actions: "Actions"
        case .network: "Network"
        }
    }

    var symbol: String {
        switch self {
        case .windows: "rectangle.split.2x1"
        case .actions: "bolt"
        case .network: "gauge.with.dots.needle.33percent"
        }
    }
}

enum PermissionPollingSupport {
    /// Quickly while something shows the permission or it is missing, rarely once it is granted.
    static func interval(visibleSurfaceCount: Int, accessibilityIsGranted: Bool) -> TimeInterval {
        visibleSurfaceCount > 0 || !accessibilityIsGranted ? 2.5 : 60
    }
}

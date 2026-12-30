// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: mac++'s name and links; only the version is read.

import Foundation

/// Static identity of the app, shared by its windows and menus.
enum AppInfo {
    static let name = "mac++"
    static let repositoryURL = URL(string: "https://github.com/expiracy/mac-plus-plus")!
    /// The project mac++'s panel, Settings, onboarding and structure are modified from.
    static let vorssaintURL = URL(string: "https://github.com/vorssaint/vorssaint-utils")!

    /// "Version 0.1.0 (12)", or that it wasn't run from the app bundle.
    static var versionLine: String {
        let info = Bundle.main.infoDictionary
        guard let short = info?["CFBundleShortVersionString"] as? String else { return "Built from source" }
        return "Version " + short + ((info?["CFBundleVersion"] as? String).map { " (\($0))" } ?? "")
    }
}

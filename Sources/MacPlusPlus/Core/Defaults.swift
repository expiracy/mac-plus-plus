// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the one list of preference keys, holding mac++'s own.
// Each tool's settings are in its config.json, not here.

import Foundation

/// Every preference key of the app itself, in one place.
enum DefaultsKey {
    /// The panel's size (`MenuSize`).
    static let menuSize = "MacPlusPlusMenuSize"
    /// The tool whose page the panel shows, by name.
    static let menuTab = "MacPlusPlusMenuTab"
    static let settingsWindowWidth = "MacPlusPlusSettingsWidth"
    static let settingsWindowHeight = "MacPlusPlusSettingsHeight"
    /// The person's own choice, kept because the system's record of it can be lost.
    static let launchAtLoginWanted = "MacPlusPlusLaunchAtLoginWanted"
    /// Set while a launch is under way, so one that died on the way up is known about.
    static let startupDidNotFinish = "MacPlusPlusStartupDidNotFinish"
}

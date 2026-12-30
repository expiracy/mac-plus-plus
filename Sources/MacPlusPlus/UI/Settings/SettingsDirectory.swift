// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the sidebar's items (from
// SettingsSidebarSupport.swift) and the one map of pages kept; the pages are mac++'s own, and
// features' rows, hardware checks and translations are removed.

import Foundation

/// A page as the sidebar lists it and search finds it.
struct SettingsSidebarItem: Identifiable {
    let page: SettingsPage
    let title: String
    let icon: String
    /// The settings on the page, by the names it shows them under: search finds the page by them.
    let keywords: [String]
    var id: SettingsPage { page }

    init(page: SettingsPage, title: String, icon: String, keywords: [String] = []) {
        self.page = page
        self.title = title
        self.icon = icon
        self.keywords = keywords
    }

    /// A tool's page, by the tool's plain name; its own name finds it too.
    init(page: SettingsPage, feature: AppFeature, keywords: [String]) {
        self.init(page: page, title: feature.title, icon: feature.symbol, keywords: [feature.tool] + keywords)
    }

    var searchItem: SettingsSearchItem {
        SettingsSearchItem(page: page, title: title, icon: icon, keywords: keywords)
    }
}

/// A category in the sidebar.
struct SettingsSidebarSection: Identifiable {
    let title: String
    let items: [SettingsSidebarItem]
    var id: String { title }
}

/// The single map of the Settings window: sections, pages, icons and search
/// keywords. One list, so a page added here is findable everywhere.
enum SettingsDirectory {
    static let sections = [
        SettingsSidebarSection(title: "Essentials", items: [
            SettingsSidebarItem(page: .general, title: "General", icon: "gearshape",
                                keywords: ["Accessibility", "Open at login", "Menu size"]),
        ]),
        SettingsSidebarSection(title: "Tools", items: [
            SettingsSidebarItem(page: .windows, feature: .windows, keywords: ["Hold for", "Settings file"]),
            SettingsSidebarItem(page: .actions, feature: .actions,
                                keywords: ["Caps Lock as Hyper", "Pause passthrough", "Settings file"]),
            SettingsSidebarItem(page: .network, feature: .network, keywords: ["Helper", "Upload", "Download", "Wi-Fi"]),
        ]),
        SettingsSidebarSection(title: "Support", items: [
            SettingsSidebarItem(page: .help, title: "Help", icon: "questionmark.circle"),
            SettingsSidebarItem(page: .about, title: "About", icon: "info.circle", keywords: ["Version", "License"]),
        ]),
    ]

    static var items: [SettingsSidebarItem] { sections.flatMap(\.items) }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: from FeatureVisibilitySupport.swift, keeping
// the page list, now mac++'s own, and the router with its history; sections within a page and hidden
// pages removed.

import Combine
import Foundation

/// The Settings pages. A page's raw value names it in `--open-settings`.
enum SettingsPage: String, CaseIterable, Hashable {
    case general, windows = "macspane", actions = "macsbored", network = "network-limiter", help, about
}

/// Selects a Settings page, and remembers the ones visited for Back and Forward.
final class SettingsRouter: ObservableObject {
    static let shared = SettingsRouter()

    @Published private(set) var page: SettingsPage = .general
    /// Fresh for every request, even one for the page already showing.
    @Published private(set) var requestID = UUID()

    private var history: [SettingsPage] = [.general]
    private var historyIndex = 0

    init() {}

    /// Show `page`. Anything that was ahead in the history goes, as in a browser.
    func request(_ page: SettingsPage) {
        if page != self.page {
            history.removeSubrange((historyIndex + 1)..<history.count)
            history.append(page)
            historyIndex += 1
            self.page = page
        }
        requestID = UUID()
    }

    func goBack() { navigateHistory(step: -1) }
    func goForward() { navigateHistory(step: 1) }

    var canGoBack: Bool { history.indices.contains(historyIndex - 1) }
    var canGoForward: Bool { history.indices.contains(historyIndex + 1) }

    private func navigateHistory(step: Int) {
        guard history.indices.contains(historyIndex + step) else { return }
        historyIndex += step
        page = history[historyIndex]
        requestID = UUID()
    }
}

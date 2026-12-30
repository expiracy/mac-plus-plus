// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: from FeatureVisibilitySupport.swift, keeping only the
// router and its history; pages are the app's own rather than a fixed list of features.

import Combine
import Foundation

/// Selects a Settings page, and remembers the ones visited for Back and Forward.
public final class SettingsRouter: ObservableObject {
    @Published public private(set) var page: String
    /// Fresh for every request, even one for the page already showing.
    @Published private(set) var requestID = UUID()

    private var history: [String]
    private var historyIndex = 0

    public init(page: String) {
        self.page = page
        history = [page]
    }

    /// Show `page`. Anything that was ahead in the history goes, as in a browser.
    public func request(_ page: String) {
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

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: matching, ranking, grouping, selection,
// the window's sizing
// and placement kept; everything about features, their availability and their search terms removed.

import AppKit

/// One selectable row of the search results: a page, or one of the settings on it.
struct SettingsSearchSuggestion: Identifiable, Equatable {
    enum ID: Hashable {
        case page(SettingsPage)
        case keyword(SettingsPage, Int)
    }

    let id: ID
    let title: String
    let icon: String
    /// The page it opens.
    let page: SettingsPage
}

/// macOS Settings-style search group: the page is shown once, followed
/// by every matching setting that lives inside it.
struct SettingsSearchGroup: Identifiable {
    let page: SettingsSearchSuggestion
    let parentMatches: Bool
    let suggestions: [SettingsSearchSuggestion]

    var id: SettingsSearchSuggestion.ID { page.id }
}

/// A page as search sees it.
struct SettingsSearchItem {
    let page: SettingsPage
    let title: String
    let icon: String
    /// The settings on the page, by the names it shows them under.
    let keywords: [String]
}

/// Pure filtering for the Settings sidebar search field, so the matching
/// rules (case, accents, containment) are covered by unit tests.
enum SettingsSearchSupport {
    private enum MatchRank {
        case exactTitle
        case title
        case keyword
    }

    /// Filters and ranks one query in a single stable pass: exact normalized
    /// titles, then title containment, then keyword-only matches.
    static func matchingItems(query: String,
                               items: [SettingsSearchItem]) -> [SettingsSearchItem] {
        let foldedQuery = fold(query)
        guard !foldedQuery.isEmpty else { return items }

        var exactTitleMatches: [SettingsSearchItem] = []
        var titleMatches: [SettingsSearchItem] = []
        var keywordMatches: [SettingsSearchItem] = []
        for item in items {
            switch matchRank(foldedQuery: foldedQuery,
                             title: item.title,
                             keywords: item.keywords) {
            case .exactTitle: exactTitleMatches.append(item)
            case .title: titleMatches.append(item)
            case .keyword: keywordMatches.append(item)
            case nil: break
            }
        }
        return exactTitleMatches + titleMatches + keywordMatches
    }

    /// Groups ranked matches beneath their Settings pages. Page keywords
    /// become visible setting rows instead of silently producing only a page
    /// result.
    static func groupedMatchingItems(query: String,
                                     items: [SettingsSearchItem]) -> [SettingsSearchGroup] {
        let foldedQuery = fold(query)
        guard !foldedQuery.isEmpty else { return [] }

        return matchingItems(query: query, items: items).map { item in
            SettingsSearchGroup(
                page: SettingsSearchSuggestion(id: .page(item.page), title: item.title,
                                               icon: item.icon, page: item.page),
                parentMatches: matchRank(foldedQuery: foldedQuery, title: item.title, keywords: []) != nil,
                suggestions: item.keywords.enumerated().compactMap { index, keyword in
                    guard fold(keyword).contains(foldedQuery) else { return nil }
                    return SettingsSearchSuggestion(id: .keyword(item.page, index), title: keyword,
                                                    icon: item.icon, page: item.page)
                })
        }
    }

    private static func fold(_ value: String) -> String {
        // No locale: Turkish folds a dotted I to a dotless one, which would
        // make this page search answer differently there.
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                     locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func matchRank(foldedQuery: String,
                                   title: String,
                                   keywords: [String]) -> MatchRank? {
        if fold(title) == foldedQuery { return .exactTitle }
        if fold(title).contains(foldedQuery) { return .title }
        if keywords.contains(where: { fold($0).contains(foldedQuery) }) { return .keyword }
        return nil
    }

    /// Returns the next selection index with deterministic wrapping.
    static func moveSelection(index: Int?, delta: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let current = index.map { min(max($0, 0), count - 1) }
            ?? (delta >= 0 ? count - 1 : 0)
        let remainder = (current + delta % count) % count
        return remainder >= 0 ? remainder : remainder + count
    }
}

/// Content sizing for the resizable Settings window: tall enough by default
/// to show the whole sidebar without scrolling, and a size the user chose is
/// restored as is. Kept pure so the unit harness pins the rules.
enum SettingsWindowSupport {
    /// The layout's design size; the window can only grow from here.
    static let minContentWidth: Double = 772
    static let minContentHeight: Double = 528
    /// Tall default so every sidebar entry is visible on regular screens.
    static let preferredContentHeight: Double = 838
    /// Settings opens on the Space the user is looking at rather than on the
    /// Space it was last shown on. As an auxiliary window it can also join
    /// another app's full-screen Space; without that, opening it from the menu
    /// bar panel there switches to a desktop Space while the window appears
    /// somewhere else. It stays full-screen primary too, so it keeps its own
    /// full-screen mode. The behavior is set once: a window already on screen
    /// does not take a later change to it on the Space it is on.
    static let collectionBehavior: NSWindow.CollectionBehavior =
        [.moveToActiveSpace, .fullScreenPrimary, .fullScreenAuxiliary]

    /// Settings normally makes mac++ a regular app (Dock icon, Command
    /// Tab). Over a full-screen app it stays an accessory app instead: macOS
    /// puts a regular app's pop-up menus, and their glass backing window, on
    /// a desktop Space, so every dropdown in Settings opened out of sight.
    static func keepsAppRegular(overFullScreenApp: Bool) -> Bool {
        !overFullScreenApp
    }

    static func isValidContentSize(width: Double, height: Double) -> Bool {
        width >= minContentWidth && height >= minContentHeight
    }

    /// A saved size wins when it is at least the minimum (0 means unset);
    /// otherwise the tall default, capped to the screen's available height.
    static func initialContentSize(savedWidth: Double, savedHeight: Double,
                                   availableHeight: Double) -> (width: Double, height: Double) {
        if isValidContentSize(width: savedWidth, height: savedHeight) {
            return (savedWidth, savedHeight)
        }
        let height = min(preferredContentHeight, max(availableHeight, minContentHeight))
        return (minContentWidth, height)
    }

    static func panelPlacement(preferredFrame: CGRect,
                               panelFrame: CGRect,
                               visibleFrame: CGRect) -> (frame: CGRect, closesPanel: Bool) {
        let avoidedFrame = frame(preferredFrame, avoiding: panelFrame, in: visibleFrame)
        let closesPanel = avoidedFrame.intersects(panelFrame)
        return (closesPanel ? clamped(preferredFrame, to: visibleFrame) : avoidedFrame,
                closesPanel)
    }

    private static func frame(_ frame: CGRect, avoiding panelFrame: CGRect,
                              in visibleFrame: CGRect) -> CGRect {
        let gap: CGFloat = 28
        let margin: CGFloat = 20
        var adjusted = frame

        let leftX = panelFrame.minX - gap - frame.width
        let rightX = panelFrame.maxX + gap
        if panelFrame.midX >= visibleFrame.midX, leftX >= visibleFrame.minX + margin {
            adjusted.origin.x = min(frame.origin.x, leftX)
        } else if panelFrame.midX < visibleFrame.midX,
                  rightX + frame.width <= visibleFrame.maxX - margin {
            adjusted.origin.x = max(frame.origin.x, rightX)
        } else {
            let belowY = panelFrame.minY - gap - frame.height
            let aboveY = panelFrame.maxY + gap
            if belowY >= visibleFrame.minY + margin {
                adjusted.origin.y = min(frame.origin.y, belowY)
            } else if aboveY + frame.height <= visibleFrame.maxY - margin {
                adjusted.origin.y = max(frame.origin.y, aboveY)
            }
        }

        return clamped(adjusted, to: visibleFrame)
    }

    private static func clamped(_ frame: CGRect, to visibleFrame: CGRect) -> CGRect {
        let margin: CGFloat = 20
        var clamped = frame
        clamped.origin.x = min(max(clamped.origin.x, visibleFrame.minX + margin),
                               visibleFrame.maxX - frame.width - margin)
        clamped.origin.y = min(max(clamped.origin.y, visibleFrame.minY + margin),
                               visibleFrame.maxY - frame.height - margin)
        return clamped
    }
}

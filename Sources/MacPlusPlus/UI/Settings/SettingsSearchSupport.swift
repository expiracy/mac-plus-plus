// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: matching, ranking, grouping and selection
// kept; everything about features, their availability and their search terms removed.

import Foundation

/// One selectable row of the search results: a page, or one of the settings on it.
struct SettingsSearchSuggestion: Identifiable, Equatable {
    enum ID: Hashable {
        case page(String)
        case keyword(String, Int)
    }

    let id: ID
    let title: String
    let icon: String
    /// The page it opens.
    let page: String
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
    let page: String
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

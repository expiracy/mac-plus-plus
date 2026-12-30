// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the window's sidebar, search and navigation kept, over
// pages the app hands in; every feature page, updates, release notes, support and translations
// removed. The sidebar's items are from SettingsSidebarSupport.swift.

#if canImport(AppKit)
import AppKit
import SwiftUI

/// A page of the Settings window, a row of its sidebar.
public struct SettingsSidebarItem: Identifiable {
    public let id: String
    let title: String
    let icon: String
    /// The settings on the page, by the names it shows them under: search finds the page by them.
    let keywords: [String]
    let content: AnyView

    public init(id: String, title: String, icon: String, keywords: [String] = [], content: AnyView) {
        self.id = id
        self.title = title
        self.icon = icon
        self.keywords = keywords
        self.content = content
    }

    var searchItem: SettingsSearchItem {
        SettingsSearchItem(page: id, title: title, icon: icon, keywords: keywords)
    }
}

/// A category in the sidebar.
public struct SettingsSidebarSection: Identifiable {
    let title: String
    public let items: [SettingsSidebarItem]
    public var id: String { title }

    public init(title: String, items: [SettingsSidebarItem]) {
        self.title = title
        self.items = items
    }
}

/// The Settings window: its pages in a sidebar that can be searched, and the one chosen beside it.
struct SettingsView: View {
    let sections: [SettingsSidebarSection]
    @ObservedObject var router: SettingsRouter
    @State private var searchQuery = ""
    @State private var activeSearchIndex: Int?
    @State private var collapsedSectionIDs: Set<String> = []
    /// The row just picked in the sidebar, until the router has taken it.
    @State private var sidebarPick: String?
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @FocusState private var sidebarSearchFocused: Bool

    private var items: [SettingsSidebarItem] { sections.flatMap(\.items) }

    private var sidebarSelection: Binding<String?> {
        Binding(
            get: { sidebarPick ?? router.page },
            // The list sets its selection during a view update, where the
            // router must not publish, so the pick is routed once it ends.
            set: { if let picked = $0 { sidebarPick = picked } }
        )
    }

    private var hasSearchQuery: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        let groups = SettingsSearchSupport.groupedMatchingItems(query: searchQuery, items: items.map(\.searchItem))
        let results = groups.flatMap { ($0.parentMatches ? [$0.page] : []) + $0.suggestions }

        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar(groups: groups, results: results)
                .navigationSplitViewColumnWidth(min: 198, ideal: 210, max: 240)
        } detail: {
            items.first { $0.id == router.page }?.content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .id(router.page)
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            // SwiftUI adds its sidebar button only to windows it creates, and
            // this one is AppKit's. Without it, a sidebar dragged shut could
            // only be dragged back from a one-point strip at the window's edge.
            ToolbarItem(placement: .navigation) {
                let title = sidebarShown ? "Hide Sidebar" : "Show Sidebar"
                Button(action: toggleSidebar) {
                    Label(title, systemImage: "sidebar.left")
                }
                .keyboardShortcut("s", modifiers: [.control, .command])
                .help(title)
            }
            ToolbarItemGroup(placement: .navigation) {
                Button { router.goBack() } label: {
                    Label("Back", systemImage: "chevron.backward")
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!router.canGoBack)
                .help("Back")

                Button { router.goForward() } label: {
                    Label("Forward", systemImage: "chevron.forward")
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!router.canGoForward)
                .help("Forward")
            }
        }
        .frame(minWidth: SettingsWindowController.minContentSize.width, maxWidth: .infinity,
               minHeight: SettingsWindowController.minContentSize.height, maxHeight: .infinity)
        .onChange(of: searchQuery) { _, _ in activeSearchIndex = results.isEmpty ? nil : 0 }
        .onChange(of: router.requestID) { _, _ in
            searchQuery = ""
            activeSearchIndex = nil
            expandSelectedSection()
        }
    }

    /// macOS 27 backs the pinned sidebar search field with a hard top scroll
    /// edge, so rows fade out cleanly under it. On macOS 26 that effect does
    /// not render inside split-view sidebars and the pinned field has no
    /// backing of its own, so rows would slide legibly across the placeholder;
    /// there the field lives on a fixed header above the list, where rows can
    /// never reach it. Earlier systems keep the classic opaque sidebar chrome.
    @ViewBuilder
    private func sidebar(groups: [SettingsSearchGroup], results: [SettingsSearchSuggestion]) -> some View {
#if compiler(>=6.2)
        if #available(macOS 27, *) {
            sidebarList(groups: groups, results: results)
                .searchable(text: $searchQuery, placement: .sidebar, prompt: "Search")
                .scrollEdgeEffectStyle(.hard, for: .top)
        } else if #available(macOS 26, *) {
            VStack(spacing: 0) {
                SidebarSearchField(query: $searchQuery, isFocused: $sidebarSearchFocused)
                sidebarList(groups: groups, results: results)
            }
        } else {
            sidebarList(groups: groups, results: results)
                .searchable(text: $searchQuery, placement: .sidebar, prompt: "Search")
        }
#else
        sidebarList(groups: groups, results: results)
            .searchable(text: $searchQuery, placement: .sidebar, prompt: "Search")
#endif
    }

    /// A sidebar dragged shut reports `.detailOnly` here as well.
    private var sidebarShown: Bool { columnVisibility != .detailOnly }

    private func toggleSidebar() {
        let next: NavigationSplitViewVisibility = sidebarShown ? .detailOnly : .all
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            columnVisibility = next
        } else {
            withAnimation { columnVisibility = next }
        }
    }

    private func sidebarList(groups: [SettingsSearchGroup], results: [SettingsSearchSuggestion]) -> some View {
        List(selection: sidebarSelection) {
            if hasSearchQuery {
                searchResultRows(groups, results: results)
            } else {
                normalSidebarRows
            }
        }
        .listStyle(.sidebar)
        .onChange(of: sidebarPick) { _, picked in
            guard let picked else { return }
            sidebarPick = nil
            if items.contains(where: { $0.id == picked }) { router.request(picked) }
        }
        .background {
            SearchKeyMonitor(customSearchFocused: sidebarSearchFocused) { keyCode in
                handleSearchKey(keyCode, results: results)
            }
        }
    }

    private func expandSelectedSection() {
        guard let section = sections.first(where: { $0.items.contains { $0.id == router.page } }) else { return }
        collapsedSectionIDs.remove(section.id)
    }

    @ViewBuilder
    private var normalSidebarRows: some View {
        ForEach(sections) { section in
            Section {
                if !collapsedSectionIDs.contains(section.id) {
                    ForEach(section.items) { item in
                        HStack(spacing: 9) {
                            Image(systemName: item.icon)
                                .foregroundStyle(router.page == item.id
                                    ? AnyShapeStyle(.primary) : AnyShapeStyle(.tint))
                                .frame(width: 18)
                            Text(item.title)
                        }
                        .tag(item.id)
                        .help(item.title)
                    }
                }
            } header: {
                Button {
                    if !collapsedSectionIDs.insert(section.id).inserted {
                        collapsedSectionIDs.remove(section.id)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: collapsedSectionIDs.contains(section.id)
                            ? "chevron.right" : "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .frame(width: 12)
                        Text(section.title)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func searchResultRows(_ groups: [SettingsSearchGroup], results: [SettingsSearchSuggestion]) -> some View {
        ForEach(groups) { group in
            searchRow(group.page, results: results).fontWeight(.semibold)
            ForEach(group.suggestions) { suggestion in
                searchRow(suggestion, results: results).padding(.leading, 18)
            }
        }
    }

    private func searchRow(_ suggestion: SettingsSearchSuggestion,
                           results: [SettingsSearchSuggestion]) -> some View {
        let index = results.firstIndex { $0.id == suggestion.id }
        let isSelected = index != nil && index == activeSearchIndex
        return Button {
            router.request(suggestion.page)
        } label: {
            Label(suggestion.title, systemImage: suggestion.icon)
                .searchResultRowStyle(isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func handleSearchKey(_ keyCode: UInt16, results: [SettingsSearchSuggestion]) -> Bool {
        guard !results.isEmpty else { return false }
        switch keyCode {
        case 126: // Up
            activeSearchIndex = SettingsSearchSupport.moveSelection(
                index: activeSearchIndex, delta: -1, count: results.count)
        case 125: // Down
            activeSearchIndex = SettingsSearchSupport.moveSelection(
                index: activeSearchIndex, delta: 1, count: results.count)
        case 36, 76: // Return / Keypad Enter
            guard let index = activeSearchIndex, results.indices.contains(index) else { return false }
            router.request(results[index].page)
        default:
            return false
        }
        return true
    }

    private struct SearchKeyMonitor: NSViewRepresentable {
        var customSearchFocused: Bool
        var handleKey: (UInt16) -> Bool

        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            context.coordinator.install(for: view)
            return view
        }

        func updateNSView(_ nsView: NSView, context: Context) {
            context.coordinator.customSearchFocused = customSearchFocused
            context.coordinator.handleKey = handleKey
        }

        func makeCoordinator() -> Coordinator {
            Coordinator(customSearchFocused: customSearchFocused, handleKey: handleKey)
        }

        static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
            coordinator.removeMonitor()
        }

        final class Coordinator: NSObject {
            var customSearchFocused: Bool
            var handleKey: (UInt16) -> Bool
            private var monitor: Any?

            init(customSearchFocused: Bool, handleKey: @escaping (UInt16) -> Bool) {
                self.customSearchFocused = customSearchFocused
                self.handleKey = handleKey
            }

            func install(for view: NSView) {
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) {
                    [weak self, weak view] event in
                    guard let self, let view, let window = view.window,
                          event.window === window,
                          Self.isNavigationKey(event),
                          let editor = window.firstResponder as? NSTextView,
                          editor.isFieldEditor,
                          (customSearchFocused || Self.isSidebarSearchEditor(editor, near: view)),
                          !editor.hasMarkedText() else { return event }
                    return handleKey(event.keyCode) ? nil : event
                }
            }

            func removeMonitor() {
                guard let monitor else { return }
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }

            private static func isNavigationKey(_ event: NSEvent) -> Bool {
                let blockedModifiers: NSEvent.ModifierFlags = [.command, .control, .option, .shift]
                guard event.modifierFlags.intersection(blockedModifiers).isEmpty else { return false }
                return [UInt16(126), 125, 36, 76].contains(event.keyCode)
            }

            private static func isSidebarSearchEditor(_ editor: NSTextView,
                                                      near monitorView: NSView) -> Bool {
                guard let searchField = editor.delegate as? NSSearchField else { return false }
                let searchMidX = searchField.convert(searchField.bounds, to: nil).midX
                let sidebarFrame = monitorView.convert(monitorView.bounds, to: nil)
                return sidebarFrame.minX...sidebarFrame.maxX ~= searchMidX
            }
        }
    }
}

// MARK: - About

/// The About page: which mac++ this is, whose work it is, and the licences it comes under.
public struct AboutSettings: View {
    let version: String

    public init(version: String) {
        self.version = version
    }

    public var body: some View {
        SettingsPageLayout("About") {
            VStack(spacing: 14) {
                MacPlusPlusLogo(size: 76)
                VStack(spacing: 3) {
                    Text("mac++")
                        .font(.title2.bold())
                    Text(version)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Text("MacsPane and MacsBored, behind one icon.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Link("View Source on GitHub", destination: Self.source)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)

            SettingsCard(title: "License") {
                Text("Copyright © 2026 James Gray. mac++ is free software under the GNU Affero General Public License, version 3 or later: you may share and change it under the same terms. It comes with no warranty, to the extent the law allows.")
                    .fixedSize(horizontal: false, vertical: true)
                Text("Its panel, Settings window and onboarding are modified from Vorssaint, copyright © 2026 Vorssaint, under the GNU General Public License, version 3 or later. mac++ is not affiliated with or endorsed by Vorssaint.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    document("mac++ License", bundled: "LICENSE", at: "LICENSE")
                    document("Vorssaint License", bundled: "GPL-3.0-or-later.txt", at: "LICENSES/GPL-3.0-or-later.txt")
                    document("Notices", bundled: "NOTICE.md", at: "NOTICE.md")
                    Link("Vorssaint on GitHub", destination: Self.vorssaint)
                }
            }
        }
    }

    private static let source = URL(string: "https://github.com/expiracy/mac-plus-plus")!
    private static let vorssaint = URL(string: "https://github.com/vorssaint/vorssaint-utils")!

    /// The copy in the app, opened as text; the repository's when run without an app bundle.
    private func document(_ title: String, bundled: String, at path: String) -> some View {
        Button(title) {
            if let file = Bundle.main.url(forResource: bundled, withExtension: nil),
               let editor = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit") {
                NSWorkspace.shared.open([file], withApplicationAt: editor, configuration: .init())
            } else {
                NSWorkspace.shared.open(Self.source.appendingPathComponent("blob/main").appendingPathComponent(path))
            }
        }
    }
}

/// Search field for the macOS 26 sidebar, styled after the system pill.
/// It sits on a fixed header outside the List, so scrolling rows can never
/// cross it. Esc and the clear button empty the query, matching the system
/// field.
private struct SidebarSearchField: View {
    @Binding var query: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search", text: $query)
                .textFieldStyle(.plain)
                .focused(isFocused)
                .onExitCommand { query = "" }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 7)
        .background(.quaternary.opacity(0.5), in: Capsule())
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

private extension View {
    func searchResultRowStyle(isSelected: Bool) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.accentColor.opacity(0.18) : .clear)
            }
    }
}
#endif

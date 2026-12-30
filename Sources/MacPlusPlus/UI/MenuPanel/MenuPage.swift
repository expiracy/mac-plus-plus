import AppKit
import Combine
import SwiftUI

/// A tool's page of the dropdown, sorted into the bands `MenuPageView` draws top to bottom: the name
/// with the tool's main switch, what is live now, any warnings, the general switches, then titled lists.
/// Both tools build one of these, so both pages are drawn by the same view.
struct MenuPageContent {
    /// The tool's main switch, beside its name.
    var primary: MenuEntry?
    /// What is happening now; empty draws the brand's quiet line, or no box at all.
    var live: [MenuEntry] = []
    var warnings: [MenuEntry] = []
    /// The tool's general switches and choices.
    var toggles: [MenuEntry] = []
    /// Titled lists, in the order contributed. A long list scrolls in place.
    var groups: [MenuGroup] = []
    /// A line under the name; nil shows the main switch's title.
    var liveFact: String?
    /// The row whose name is being typed in place (it was just added); nil for none.
    var renaming: String?

    init() {}
}

/// A titled list on a page: its rows, which scroll once there are more than fit, then the commands
/// that always show under them ("Restore built-in layouts"), and the + that makes a new row.
struct MenuGroup: Identifiable {
    let title: String
    var rows: [MenuEntry]
    var actions: [MenuEntry]
    /// The line shown in place of rows when there are none.
    var empty: String?
    /// Set when the rows can be dragged into another order: moves the row at the first index so it
    /// ends up at the second.
    var move: ((Int, Int) -> Void)?
    /// Making a new row ("New preset"): the + at the end of the title, there even while it is folded.
    var add: MenuEntry?
    /// How many rows show before the rest scroll (a half row hints at more); nil for the usual.
    var visibleRows: CGFloat?
    /// A row dropped on the list outside any pack, by its `dragID`: it leaves its pack.
    var dropOut: ((String) -> Void)?
    var id: String { title }

    init(title: String, rows: [MenuEntry], add: MenuEntry? = nil, actions: [MenuEntry] = [],
                empty: String? = nil, move: ((Int, Int) -> Void)? = nil, visibleRows: CGFloat? = nil) {
        self.title = title
        self.rows = rows
        self.add = add
        self.actions = actions
        self.empty = empty
        self.move = move
        self.visibleRows = visibleRows
    }
}

/// The rows a pack row holds, and how its card shows them. It folds as a section does, kept with the
/// page's sections under the row's id.
struct MenuPack {
    var rows: [MenuEntry]
    /// Quiet words after the pack's name ("in Excel").
    var detail: String?
    /// The line in place of rows when it holds none.
    var empty: String
    /// A row dropped on the card, by its `dragID`: it goes into the pack.
    var drop: ((String) -> Void)?

    init(rows: [MenuEntry], detail: String? = nil, empty: String, drop: ((String) -> Void)? = nil) {
        self.rows = rows
        self.detail = detail
        self.empty = empty
        self.drop = drop
    }
}

/// One line of a page (`MenuPageView` draws them).
struct MenuEntry: Identifiable {
    enum Kind {
        /// A text-only title over the rows beneath it.
        case section
        /// What is happening now: what it is, one fact about it, and the one thing you would do to it
        /// from here (`accent` for the action that is the point of the line). The dropdown stays open
        /// and re-reads state after the click.
        case live(fact: String, actionTitle: String?, accent: Bool)
        /// A setting with a few named values, shown side by side; `selected` indexes `options`.
        case choice(options: [String], selected: Int)
        /// A setting that stays put: the row's switch is its one target and the dropdown stays open.
        /// A switch that cannot act now is `disabled` and keeps its row, so nothing below it moves.
        /// `primary` is the tool's main switch, which sits in the name band instead of the rows.
        case toggle(isOn: Bool, disabled: Bool, primary: Bool)
        /// Something done once; the dropdown closes. `danger` is a last-resort command.
        case command(danger: Bool)
        /// A feature that is on but cannot run, with the one click that fixes it (nil = nothing to click).
        case warning(actionTitle: String?)
    }

    /// What a row leads with.
    enum Leading {
        /// `symbol` in a tinted tile.
        case symbol
        /// An app's own icon.
        case appIcon(NSImage)
        /// A drawing of the tool's own (MacsPane's layout shapes), `width` wide.
        case drawing(AnyView, width: CGFloat)
        /// Nothing: the title starts the row.
        case none
    }

    /// One part of what a row lists when it opens in place: a heading ("When") and its items,
    /// numbered when their order matters.
    struct PeekSection {
        var title: String
        var items: [String]
        var numbered: Bool

        init(_ title: String, _ items: [String], numbered: Bool = false) {
            self.title = title
            self.items = items
            self.numbered = numbered
        }
    }

    let title: String
    var symbol: String?
    let kind: Kind
    var action: (() -> Void)?
    /// A live line's click anywhere but its button: show its detail elsewhere. The dropdown closes first.
    var open: (() -> Void)?
    /// A choice's pick, by index into its options.
    var select: ((Int) -> Void)?
    /// A row's second button, at its end (the pencil). The dropdown closes first.
    var secondary: (symbol: String, help: String, action: () -> Void)?
    /// A row's trash button, beside its second button: deletes once a second click confirms it. The
    /// dropdown stays open.
    var trash: (help: String, action: () -> Void)?
    var leading: Leading = .symbol
    /// Identity when titles can repeat; nil uses the title.
    var key: String?
    /// Takes the name typed while this row is `MenuPageContent.renaming`: the text, or nil to keep the
    /// title it has.
    var rename: ((String?) -> Void)?
    /// A command that leaves the dropdown open, such as one that adds a row to name in place.
    var keepsOpen = false
    /// Quiet text at the row's end: its keys ("⌃⌥P") or a count.
    var trailing: String?
    /// What `trailing` is, for VoiceOver ("Shortcut").
    var trailingLabel: String?
    /// Everything the row stands for, shown in place under it, on its card, when the row or its
    /// `trailing` (which then reads as a button) is clicked.
    var peek: [PeekSection] = []
    /// A command that offers a choice: clicking it opens these as a small menu, and each runs as a row would.
    var submenu: [MenuEntry] = []
    /// Set when the row is a pack of rows: drawn as a card holding them, under a line with the row's
    /// own name, switch and buttons.
    var pack: MenuPack?
    /// Set when the row can be dragged into a pack (or out of one): what a drop hands over.
    var dragID: String?
    /// What it stands for, when another row stands for it too (an action shown in two packs), so a
    /// title counts it once; nil: its own `id`.
    var countsAs: String?

    var id: String { key ?? title }

    init(title: String, symbol: String? = nil, kind: Kind, action: (() -> Void)? = nil) {
        self.title = title
        self.symbol = symbol
        self.kind = kind
        self.action = action
    }

    static func section(_ title: String) -> MenuEntry {
        MenuEntry(title: title, kind: .section)
    }

    static func live(_ title: String, symbol: String, fact: String, actionTitle: String? = nil,
                            accent: Bool = false, key: String? = nil, action: (() -> Void)? = nil) -> MenuEntry {
        var entry = MenuEntry(title: title, symbol: symbol, kind: .live(fact: fact, actionTitle: actionTitle, accent: accent),
                              action: action)
        entry.key = key
        return entry
    }

    static func choice(_ title: String, symbol: String, options: [String], selected: Int,
                              select: @escaping (Int) -> Void) -> MenuEntry {
        var entry = MenuEntry(title: title, symbol: symbol, kind: .choice(options: options, selected: selected))
        entry.select = select
        return entry
    }

    static func toggle(_ title: String, symbol: String, isOn: Bool, disabled: Bool = false, primary: Bool = false,
                              key: String? = nil,
                              secondary: (symbol: String, help: String, action: () -> Void)? = nil,
                              trash: (help: String, action: () -> Void)? = nil,
                              rename: ((String?) -> Void)? = nil,
                              action: @escaping () -> Void) -> MenuEntry {
        var entry = MenuEntry(title: title, symbol: symbol, kind: .toggle(isOn: isOn, disabled: disabled, primary: primary),
                              action: action)
        entry.key = key
        entry.secondary = secondary
        entry.trash = trash
        entry.rename = rename
        return entry
    }

    static func command(_ title: String, symbol: String, danger: Bool = false, key: String? = nil,
                               keepsOpen: Bool = false,
                               secondary: (symbol: String, help: String, action: () -> Void)? = nil,
                               trash: (help: String, action: () -> Void)? = nil,
                               rename: ((String?) -> Void)? = nil,
                               action: @escaping () -> Void) -> MenuEntry {
        var entry = MenuEntry(title: title, symbol: symbol, kind: .command(danger: danger), action: action)
        entry.key = key
        entry.keepsOpen = keepsOpen
        entry.secondary = secondary
        entry.trash = trash
        entry.rename = rename
        return entry
    }

    /// A command that opens a small menu of `items` ("New preset" → from the desktop, or drawn).
    static func submenu(_ title: String, symbol: String, key: String? = nil,
                               items: [MenuEntry]) -> MenuEntry {
        var entry = MenuEntry(title: title, symbol: symbol, kind: .command(danger: false))
        entry.key = key
        entry.submenu = items
        return entry
    }

    static func warning(_ title: String, actionTitle: String? = nil,
                               action: (() -> Void)? = nil) -> MenuEntry {
        MenuEntry(title: title, symbol: "exclamationmark.triangle", kind: .warning(actionTitle: actionTitle), action: action)
    }
}

/// A page's name, mark and section titles.
struct MenuPageBrand {
    var name: String
    /// The tool's mark, drawn at `size` beside its name.
    var logo: (CGFloat) -> AnyView
    /// The SF Symbol for the tool on the dropdown's switcher, drawn in one colour.
    var symbol: String
    /// What the tool is for, in a plain word ("Windows"): the name on its page's main switch. The
    /// tool's own name when nil.
    var feature: String?
    /// The title over the box of what is live.
    var liveTitle: String
    /// The box's line when nothing is live; nil leaves the box out until something is.
    var emptyLive: String?
    /// The title over the switches.
    var togglesTitle: String

    init(name: String, logo: @escaping (CGFloat) -> AnyView, symbol: String = "app",
                feature: String? = nil, liveTitle: String = "Now", emptyLive: String? = nil, togglesTitle: String = "Settings") {
        self.name = name
        self.logo = logo
        self.symbol = symbol
        self.feature = feature
        self.liveTitle = liveTitle
        self.emptyLive = emptyLive
        self.togglesTitle = togglesTitle
    }
}

/// What a page shows and does. Rebuilt on open, after every click that leaves the dropdown open, and
/// once a second while it is open.
final class MenuPageModel: ObservableObject {
    @Published private(set) var content = MenuPageContent()
    /// What is typed in the row being named in place (`MenuPageContent.renaming`).
    @Published var renameDraft = ""
    /// The row whose trash was clicked once: its bin is now a red "bin?" pill and a second click deletes.
    @Published var confirmingTrash: String?
    /// The row whose choices hang under it in a small bubble.
    @Published var openSubmenu: String?
    /// The row opened in place to show its peek (what starts it and what it does); one at a time.
    @Published var peeking: String?

    /// A row that peeks clicked: it opens in place, or closes if it was open.
    func togglePeek(_ entry: MenuEntry) {
        if peeking == entry.id { closePeek(); return }
        openSubmenu = nil
        peeking = entry.id
    }

    func closePeek() {
        peeking = nil
    }
    /// The sections folded to their title, by title; remembered for the page.
    @Published private(set) var collapsed: Set<String>
    /// The empty sections opened by hand (an empty section starts folded); remembered for the page.
    @Published private(set) var expanded: Set<String>
    let brand: MenuPageBrand
    /// Set by the dropdown; commands close it before they act.
    var onClose: () -> Void = {}
    private let assemble: () -> MenuPageContent

    init(brand: MenuPageBrand, assemble: @escaping () -> MenuPageContent) {
        self.brand = brand
        self.assemble = assemble
        collapsedKey = "MacPlusPlusCollapsed.\(brand.name)"
        collapsed = Set(UserDefaults.standard.stringArray(forKey: collapsedKey) ?? [])
        expanded = Set(UserDefaults.standard.stringArray(forKey: collapsedKey + ".open") ?? [])
        refresh()
    }

    private let collapsedKey: String

    /// Whether the section called `title` shows only its title: folded by hand, or empty and not
    /// opened by hand.
    func isFolded(_ title: String, isEmpty: Bool) -> Bool {
        collapsed.contains(title) || (isEmpty && !expanded.contains(title))
    }

    /// Fold the section called `title` to its title, or open it again.
    func toggleCollapsed(_ title: String, isEmpty: Bool) {
        if isFolded(title, isEmpty: isEmpty) {
            collapsed.remove(title)
            if isEmpty { expanded.insert(title) }
        } else {
            collapsed.insert(title)
            expanded.remove(title)
        }
        UserDefaults.standard.set(collapsed.sorted(), forKey: collapsedKey)
        UserDefaults.standard.set(expanded.sorted(), forKey: collapsedKey + ".open")
    }

    func refresh() {
        content = assemble()
    }

    func pick(_ entry: MenuEntry, index: Int) {
        entry.select?(index)
        refresh()
    }

    /// A live line clicked off its button: close, then show its detail.
    func open(_ entry: MenuEntry) {
        guard let open = entry.open else { return }
        onClose()
        open()
    }

    /// A row of a list dragged to a new place.
    func move(_ group: MenuGroup, from source: Int, to destination: Int) {
        group.move?(source, destination)
        refresh()
    }

    /// A row's trash button: the first click asks, the second deletes. The dropdown stays open.
    func runTrash(_ entry: MenuEntry) {
        guard confirmingTrash == entry.id else { confirmingTrash = entry.id; return }
        confirmingTrash = nil
        entry.trash?.action()
        refresh()
    }

    /// The pointer left a row that was asking to delete: it asks no more.
    func cancelTrash(_ entry: MenuEntry) {
        if confirmingTrash == entry.id { confirmingTrash = nil }
    }

    /// The row being named in place takes what was typed (Return, a click away, the dropdown closing),
    /// or keeps its name (`cancel`, esc).
    func finishRename(cancel: Bool = false) {
        guard let id = content.renaming,
              let entry = content.groups.flatMap(\.rows).first(where: { $0.id == id }) else { return }
        entry.rename?(cancel ? nil : renameDraft)
        refresh()
    }

    /// A row's second button. The dropdown closes first, unless the row `keepsOpen` (a button that
    /// opens another page of the dropdown).
    func runSecondary(_ entry: MenuEntry) {
        guard let secondary = entry.secondary else { return }
        if !entry.keepsOpen { onClose() }
        secondary.action()
    }

    /// A row with choices clicked: its bubble opens, or closes if it was open. A name being typed in
    /// place is kept first, as clicking away keeps it: its field would show through the bubble.
    func toggleSubmenu(_ entry: MenuEntry) {
        if openSubmenu != entry.id { finishRename() }
        openSubmenu = openSubmenu == entry.id ? nil : entry.id
    }

    func run(_ entry: MenuEntry) {
        openSubmenu = nil
        guard let action = entry.action else { return }
        switch entry.kind {
        case .toggle, .live, .choice:
            action()
            refresh()
            // An owner that settles a beat later is read again once it has.
            DispatchQueue.main.async { [weak self] in self?.refresh() }
        case .command where entry.keepsOpen:
            action()
            refresh()
        case .command, .warning, .section:
            onClose()
            action()
        }
    }
}

/// A tool's page of mac++'s dropdown: its `MenuPageModel` drawn by `MenuPageView`, and its Help.
final class MenuPageTab: MenuTab {
    let model: MenuPageModel
    let help: HelpContent

    /// The tool's own pages, by name (`MenuTab.subpage`).
    var pages: (String) -> TabbedMenuSubpage? = { _ in nil }
    var settings: ToolSettings?
    var onOpenPage: (String) -> Void = { _ in }

    init(model: MenuPageModel, help: HelpContent) {
        self.model = model
        self.help = help
    }

    func subpage(_ name: String) -> TabbedMenuSubpage? { pages(name) }

    var title: String { model.brand.name }
    var shownTitle: String { model.brand.feature ?? model.brand.name }
    var symbol: String { model.brand.symbol }
    func page() -> AnyView { AnyView(MenuPageView(model: model)) }
    func refresh() { model.refresh() }
    var changes: AnyPublisher<Void, Never> {
        model.$content.dropFirst().map { _ in () }
            .merge(with: model.$collapsed.dropFirst().map { _ in () })
            .merge(with: model.$expanded.dropFirst().map { _ in () })
            .eraseToAnyPublisher()
    }

    var onClose: () -> Void {
        get { model.onClose }
        set { model.onClose = newValue }
    }

    /// `esc`: cancels a name being typed, then closes an open small menu; otherwise the dropdown closes.
    func escape() -> Bool {
        if model.content.renaming != nil {
            model.finishRename(cancel: true)
        } else if model.openSubmenu != nil {
            model.openSubmenu = nil
        } else if model.peeking != nil {
            model.closePeek()
        } else {
            return false
        }
        return true
    }

    func willHide() {
        model.finishRename()   // a name being typed in place is kept
        model.openSubmenu = nil
        model.closePeek()
        model.confirmingTrash = nil
    }
}

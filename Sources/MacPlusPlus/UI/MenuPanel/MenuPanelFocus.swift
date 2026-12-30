import AppKit
import Combine
import SwiftUI

/// A page the panel opens over a tool's page, in the same space: its title (in the navigation bar, and
/// on the back button of a page opened from it), what it draws, and how to read it again (once a second
/// while it shows).
struct MenuPanelSubpage {
    var title: String
    var content: AnyView
    var refresh: () -> Void = {}
    /// A key pressed while the page is on top, before the panel's own keys (esc, ⌘1…): true when the
    /// page used it (a shortcut being recorded).
    var keyDown: ((NSEvent) -> Bool)?
    /// True while the page's own controls take every key (a key recorder listening): the panel then
    /// leaves keys alone, esc included.
    var ownsKeys: () -> Bool = { false }
    /// A bar kept in view under the page however far it scrolls (an editor's Cancel and Save).
    var bar: AnyView?
}

/// A page opened over a tool's page (its Help, an editor), in the stack of pages over it.
struct MenuPanelPage: Identifiable {
    /// The name of every tool's Help page (the ? across from its name on its page).
    static let help = "help"

    let id = UUID()
    let name: String
    let subpage: MenuPanelSubpage
    var title: String { subpage.title }
}

/// How big the panel is drawn, everything in it scaled alike (Settings' Menu size).
enum MenuSize: Int, CaseIterable, Sendable {
    case small, standard, large, larger

    var title: String {
        switch self {
        case .small: "Small"
        case .standard: "Default"
        case .large: "Large"
        case .larger: "Larger"
        }
    }

    var scale: CGFloat {
        switch self {
        case .small: 0.9
        case .standard: 1
        case .large: 1.15
        case .larger: 1.3
        }
    }

    /// The size chosen, remembered across launches.
    static var current: MenuSize {
        get { (UserDefaults.standard.object(forKey: DefaultsKey.menuSize) as? Int).flatMap(MenuSize.init(rawValue:)) ?? .standard }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: DefaultsKey.menuSize) }
    }
}

/// What the panel shows: the tool whose page it is on, the pages opened over that, and its size. The
/// popover around it belongs to the `AppDelegate`.
@MainActor
final class MenuPanelFocus: ObservableObject {
    static let shared = MenuPanelFocus()

    enum KeyOutcome { case used, notUsed, ignored }

    let tabs: [MenuPageTab]
    @Published private(set) var selected: Int
    /// Pages opened over the tool's page, deepest last; empty shows the tool's page itself.
    @Published private(set) var stack: [MenuPanelPage] = []
    @Published var size = MenuSize.current {
        didSet { MenuSize.current = size }
    }
    /// Drawn as a picture (`--snapshot-menu`): nothing in it is remembered or acts.
    let picture: Bool

    private var isVisible = false
    private var tick: Timer?
    private let permissionDemand = UUID()

    init(picture: Bool = false) {
        self.picture = picture
        tabs = [MacsPaneMenu.makeTab(), MacsBoredMenu.makeTab(), NetworkLimiterMenu.makeTab()]
        let remembered = UserDefaults.standard.string(forKey: DefaultsKey.menuTab)
        selected = tabs.firstIndex { $0.feature.tool == remembered } ?? 0
        guard !picture else { return }
        for tab in tabs {
            tab.model.onClose = { MainActor.assumeIsolated { appDelegate()?.closePopover() } }
        }
    }

    var current: MenuPageTab { tabs[selected] }

    // MARK: - Pages

    /// Open the page called `name` over what shows now: `page`, or the showing tool's own page of that
    /// name (its Help is one). One already open under it is gone back to instead.
    func open(_ name: String, _ page: MenuPanelSubpage? = nil) {
        if let index = stack.firstIndex(where: { $0.name == name }) { back(to: index + 1); return }
        guard let subpage = page ?? current.subpage(name) else { return }
        if stack.isEmpty { current.willHide() }
        subpage.refresh()
        stack.append(MenuPanelPage(name: name, subpage: subpage))
    }

    /// Back to the page at `depth` (0 is the tool's page); one page back when nil.
    func back(to depth: Int? = nil) {
        let depth = depth ?? stack.count - 1
        guard depth >= 0, depth < stack.count else { return }
        stack = Array(stack.prefix(depth))
        if stack.isEmpty { current.refresh() } else { stack.last?.subpage.refresh() }
    }

    func select(_ feature: AppFeature) {
        if let index = tabs.firstIndex(where: { $0.feature == feature }) { select(index) }
    }

    func select(_ index: Int) {
        if !stack.isEmpty { back(to: 0) }
        guard tabs.indices.contains(index), index != selected else { return }
        current.willHide()
        selected = index
        if !picture { UserDefaults.standard.set(current.feature.tool, forKey: DefaultsKey.menuTab) }
        current.refresh()
    }

    // MARK: - The panel's life

    /// The popover came on screen or left it, for a moment or for good. While it shows, the page on top
    /// is read again once a second.
    func setPopoverVisible(_ visible: Bool) {
        guard visible != isVisible else { return }
        isVisible = visible
        Permissions.shared.setActivePermissionSurface(permissionDemand, visible: visible)
        tick?.invalidate()
        tick = nil
        guard visible else { return }
        refresh()
        tick = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    /// The panel closed for good: opened again, it shows the tool's page, not a page left open over it.
    func panelDidClose() {
        if stack.isEmpty { current.willHide() }
        back(to: 0)
    }

    private func refresh() {
        if let top = stack.last { top.subpage.refresh() } else { current.refresh() }
    }

    /// The panel's keys: esc goes back a page (on a tool's page it is left to close the panel), ⌘1 to
    /// ⌘3 switch tools, ⌘, opens Settings and ⌘Q quits.
    func keyDown(_ event: NSEvent) -> KeyOutcome {
        if let page = stack.last?.subpage {
            if page.ownsKeys() { return .ignored }
            if page.keyDown?(event) == true { return .used }
        }
        let command = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
        switch (event.keyCode, event.charactersIgnoringModifiers) {
        case (53, _):
            if !stack.isEmpty { back(); return .used }
            return current.escape() ? .used : .notUsed
        case (_, "q"?) where command:
            NSApp.terminate(nil)
        case (_, ","?) where command:
            appDelegate()?.openSettingsWindow()
        case let (_, digit?) where command:
            guard let number = Int(digit), tabs.indices.contains(number - 1) else { return .notUsed }
            select(number - 1)
        default:
            return .notUsed
        }
        return .used
    }
}

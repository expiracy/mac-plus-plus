#if canImport(AppKit)
import AppKit
import ApplicationServices
import SwiftUI
import MacsShared

/// mac++'s Settings, a window with a sidebar: General (Accessibility, Open at login, the menu's
/// Size), a page for each tool's own settings, then Help (mac++'s and each tool's) and About. Each
/// tool's main switch stays on its page of the menu, where the ? beside its name opens its Help too.
final class AppSettings: ObservableObject {
    struct Actions {
        var setOpenAtLogin: (Bool) -> Void
        /// Draw the dropdown at this size.
        var setSize: (MenuSize) -> Void
        var requestAccess: () -> Void
        /// Play the onboarding (nil) or the lessons of the tool at this index again, in the
        /// onboarding window.
        var replay: (Int?) -> Void
    }

    /// The names of the window's pages that aren't a tool's.
    enum Page {
        static let general = "general", help = "help", about = "about"
    }

    /// The tools, in the order of their pages.
    let tabs: [MenuTab]
    private let actions: Actions
    @Published private(set) var granted = AXIsProcessTrusted()
    @Published private(set) var openAtLogin = LoginItem.isEnabled
    @Published private(set) var size = MenuSize.current

    init(tabs: [MenuTab], actions: Actions) {
        self.tabs = tabs
        self.actions = actions
    }

    /// Read what General shows again.
    func refresh() {
        let granted = AXIsProcessTrusted(), login = LoginItem.isEnabled
        if granted != self.granted { self.granted = granted }
        if login != openAtLogin { openAtLogin = login }
    }

    /// The window's sidebar and the pages in it.
    func sections() -> [SettingsSidebarSection] {
        [
            SettingsSidebarSection(title: "Essentials", items: [
                SettingsSidebarItem(id: Page.general, title: "General", icon: "gearshape",
                                    keywords: ["Accessibility", "Open at login", "Menu size"],
                                    content: AnyView(GeneralSettings(settings: self))),
            ]),
            SettingsSidebarSection(title: "Tools", items: tabs.compactMap { tab in
                tab.settings.map {
                    SettingsSidebarItem(id: tab.title.lowercased(), title: tab.shownTitle, icon: tab.symbol,
                                        keywords: [tab.title] + $0.keywords, content: $0.content)
                }
            }),
            SettingsSidebarSection(title: "Support", items: [
                SettingsSidebarItem(id: Page.help, title: "Help", icon: "questionmark.circle",
                                    content: AnyView(HelpSettings(settings: self))),
                SettingsSidebarItem(id: Page.about, title: "About", icon: "info.circle",
                                    keywords: ["Version", "License"],
                                    content: AnyView(AboutSettings(version: version))),
            ]),
        ]
    }

    /// The Help of the tool at `index`, or of mac++ itself (nil).
    func help(_ index: Int?) -> HelpPane {
        guard let index else {
            return HelpPane(content: Self.help, replayTitle: "Play the onboarding again") { [weak self] in
                self?.actions.replay(nil)
            }
        }
        let help = tabs[index].help
        return HelpPane(content: help, replayTitle: "Play the \(help.title ?? help.name) lessons again") { [weak self] in
            self?.actions.replay(index)
        }
    }

    /// A tool's Help, as a page of the dropdown.
    func helpPage(_ name: String) -> TabbedMenuSubpage? {
        tabs.firstIndex { TabbedMenuPage.help(for: $0.title) == name }.map { index in
            TabbedMenuSubpage(title: "Help", content: AnyView(help(index).padding(12)))
        }
    }

    // MARK: - What General does

    func setSize(_ size: MenuSize) {
        self.size = size
        actions.setSize(size)
    }

    func setOpenAtLogin(_ on: Bool) {
        actions.setOpenAtLogin(on)
        refresh()
    }

    func requestAccess() { actions.requestAccess() }

    /// mac++'s own Help: the menu, Settings, Accessibility and Quit, and the menu's keys.
    static let help = HelpContent(
        name: "mac++",
        tagline: "MacsPane and MacsBored, behind one icon.",
        logo: { AnyView(MacPlusPlusLogo(size: $0)) },
        mark: { AnyView(MacPlusPlusGlyph(filled: true).frame(width: $0, height: $0).foregroundStyle(.primary)) },
        shape: .init("What mac++ is made of", parts: [
            .init("menubar.rectangle", "The menu",
                  "Click the apple in the menu bar. Each tool has a page of it; switch between them at its top."),
            .init("square.stack", "A tool's page",
                  "The tool's switch, what it's doing now, and its lists: MacsPane's layouts, presets and shortcuts, MacsBored's actions. + Add on a list makes a new one; a row's pencil changes it."),
            .init("gearshape", "Settings and Help",
                  "Settings, at the foot of the menu, opens a window: Accessibility, Open at login and the menu's size, each tool's own settings, and every Help. The ? beside a tool's name opens its Help in the menu."),
        ], footnote: "MacsPane decides where windows go; MacsBored decides what happens when you do something."),
        topics: [
            .init("hand.raised", "Accessibility",
                  "Moving windows and seeing keys both need it. One grant, in System Settings, covers both tools."),
            .init("power", "Quit mac++",
                  "Stops both tools. MacsBored gives macOS every shortcut back first."),
        ],
        keys: [
            .init("⌘1  ⌘2", "Switch between the tools"),
            .init("⌘,", "Open Settings"),
            .init("esc", "Back a page, or close the menu"),
            .init("⌘Q", "Quit mac++"),
        ],
        footnote: "The apple in the menu bar fills in while MacsBored is passing your shortcuts to an app.")

    /// "Version 0.1.0 (12)", or that it wasn't run from the app bundle.
    private var version: String {
        let info = Bundle.main.infoDictionary
        guard let short = info?["CFBundleShortVersionString"] as? String else { return "Built from source" }
        return "Version " + short + ((info?["CFBundleVersion"] as? String).map { " (\($0))" } ?? "")
    }
}

// MARK: - The pages

/// General: what belongs to mac++ as a whole and covers both tools.
private struct GeneralSettings: View {
    @ObservedObject var settings: AppSettings
    /// Accessibility and Open at login can change in System Settings while this shows.
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        SettingsPageLayout("General") {
            SettingsCard(title: "Permissions") {
                SettingsRow(symbol: "hand.raised", title: "Accessibility",
                            caption: "Moving windows and seeing keys both need it. One grant covers both tools.") {
                    if settings.granted {
                        Label("On", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Grant") { settings.requestAccess() }.buttonStyle(.borderedProminent)
                    }
                }
            }
            SettingsCard(title: "Menu bar") {
                SettingsRow(symbol: "power", title: "Open at login",
                            caption: "Both tools are ready whenever you are.") {
                    Toggle("Open at login", isOn: Binding(get: { settings.openAtLogin },
                                                          set: { settings.setOpenAtLogin($0) }))
                        .toggleStyle(.switch).labelsHidden()
                }
                SettingsChoiceRow(symbol: "textformat.size", title: "Menu size",
                                  selection: Binding(get: { settings.size }, set: { settings.setSize($0) })) {
                    ForEach(MenuSize.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
        }
        .onAppear { settings.refresh() }
        .onReceive(tick) { _ in settings.refresh() }
    }
}

/// Help: mac++'s, or a tool's.
private struct HelpSettings: View {
    let settings: AppSettings
    @State private var tool: Int?

    var body: some View {
        SettingsPageLayout("Help") {
            Picker("Help for", selection: $tool) {
                Text("mac++").tag(Int?.none)
                ForEach(settings.tabs.indices, id: \.self) { Text(settings.tabs[$0].shownTitle).tag(Int?.some($0)) }
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            settings.help(tool)
        }
    }
}
#endif

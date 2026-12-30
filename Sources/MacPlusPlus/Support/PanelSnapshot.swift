import AppKit
import SwiftUI

/// Development only: the panel drawn offscreen, to look at a change without the menu bar: each tool's
/// page in each appearance (`menu-<tool>-light.png`, `menu-<tool>-dark.png`), each list's + that offers a
/// choice with its choices open (`menu-<tool>-add-<list>-…`), its Help (`menu-help-<tool>-…`) and the
/// tools' own pages (`menu-<page>-…`).
enum MenuPanelSnapshot {
    @MainActor static func write(into directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let focus = MenuPanelFocus(picture: true)
        func shoot(_ name: String) {
            for dark in [false, true] {
                let root = MenuPanelView(focus: focus).padding(24).background(Color(white: dark ? 0.3 : 0.7))
                let window = OffscreenSnapshot.window(root, size: nil, dark: dark)
                OffscreenSnapshot.write(window, to: directory.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png"))
                window.orderOut(nil)
            }
        }
        for (index, tab) in focus.tabs.enumerated() {
            let tool = tab.feature.rawValue
            focus.select(index)
            tab.refresh()
            shoot("menu-\(tool)")
            // Each list's + that offers a choice, open.
            for group in tab.model.content.groups {
                guard let add = group.add, !add.submenu.isEmpty else { continue }
                tab.model.openSubmenu = add.id
                shoot("menu-\(tool)-add-\(group.title.lowercased().replacingOccurrences(of: " ", with: "-"))")
                tab.model.openSubmenu = nil
            }
            for (page, name) in [(MenuPanelPage.help, "help-\(tool)"), (NewShortcutModel.page, NewShortcutModel.page),
                                 (MacsBoredMenu.editorPage, MacsBoredMenu.editorPage),
                                 (NetworkLimiterMenu.editorPage, NetworkLimiterMenu.editorPage)] where tab.subpage(page) != nil {
                focus.open(page)
                shoot("menu-\(name)")
                focus.back(to: 0)
            }
        }
    }
}

/// Development only: Settings' pages and every step of onboarding, written once the lessons' pictures
/// have settled.
enum WindowsSnapshot {
    @MainActor static func write(into directory: URL, done: @escaping () -> Void) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var shots: [(String, NSWindow)] = []
        let parts = OnboardingModel.appParts()
        for index in 0..<parts.reduce(0, { $0 + $1.steps.count }) {
            let model = OnboardingModel(parts: parts)
            model.current = index
            shots.append((String(format: "onboarding-%02d", index + 1),
                          OffscreenSnapshot.window(OnboardingView(model: model)
                              .background(Color(nsColor: .windowBackgroundColor)),
                                                   size: OnboardingView.size, dark: false)))
        }
        for page in SettingsPage.allCases {
            for dark in [false, true] {
                // Without the sidebar, whose material doesn't draw off the screen.
                shots.append(("settings-\(page.rawValue)-\(dark ? "dark" : "light")",
                              OffscreenSnapshot.window(SettingsPageView(page: page)
                                  .background(Color(nsColor: .windowBackgroundColor)),
                                                       size: CGSize(width: SettingsWindowSupport.minContentWidth - 210,
                                                                    height: SettingsWindowSupport.minContentHeight),
                                                       dark: dark)))
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            for (name, window) in shots {
                OffscreenSnapshot.write(window, to: directory.appendingPathComponent("\(name).png"))
            }
            parts.forEach { $0.didShow(step: nil) }
            done()
        }
    }
}

/// Development only: any view drawn in an offscreen window and written as a PNG.
enum OffscreenSnapshot {
    /// `view` in a borderless window off the screen, at `size` (nil: the view's own), drawn as the
    /// front window draws its controls.
    @MainActor static func window<V: View>(_ view: V, size: CGSize?, dark: Bool) -> NSWindow {
        let root = view
            .environment(\.colorScheme, dark ? .dark : .light)
            .environment(\.controlActiveState, .key)
        let host = NSHostingView(rootView: root)
        let size = size ?? host.fittingSize
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: NSRect(origin: CGPoint(x: -10_000, y: -10_000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        window.orderFrontRegardless()
        return window
    }

    @MainActor static func write(_ window: NSWindow, to url: URL) {
        guard let host = window.contentView else { return }
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}

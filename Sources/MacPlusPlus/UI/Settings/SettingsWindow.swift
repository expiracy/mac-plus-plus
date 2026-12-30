// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: button captures, hidden pages, keyboard-layout
// lookups and translations removed.

import AppKit

/// The Settings window. Handles the mouse's side buttons (Back and Forward) before the hosted SwiftUI controls can consume them.
class SettingsWindow: NSWindow {
    var router = SettingsRouter.shared
    private var navigationButtons: Set<Int> = []

    static func navigationMenu() -> NSMenu {
        let menu = NSMenu(title: "Go")
        menu.addItem(NSMenuItem(title: "Back", action: #selector(goBack(_:)), keyEquivalent: "["))
        menu.addItem(NSMenuItem(title: "Forward", action: #selector(goForward(_:)), keyEquivalent: "]"))
        return menu
    }

    private var canNavigate: Bool {
        isKeyWindow && attachedSheet == nil && NSApp.modalWindow == nil
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(goBack(_:)): return canNavigate && router.canGoBack
        case #selector(goForward(_:)): return canNavigate && router.canGoForward
        default: return super.validateMenuItem(menuItem)
        }
    }

    @objc func goBack(_ sender: Any?) {
        guard canNavigate else { return }
        router.goBack()
    }

    @objc func goForward(_ sender: Any?) {
        guard canNavigate else { return }
        router.goForward()
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .otherMouseDown:
            guard canNavigate, [3, 4].contains(event.buttonNumber) else {
                super.sendEvent(event)
                return
            }
            navigationButtons.insert(event.buttonNumber)
            if event.buttonNumber == 3 { goBack(nil) } else { goForward(nil) }
        case .otherMouseUp:
            // Keep the entire gesture together, even if navigation changes focus.
            if navigationButtons.remove(event.buttonNumber) != nil { return }
            super.sendEvent(event)
        case .otherMouseDragged:
            if navigationButtons.contains(event.buttonNumber) { return }
            super.sendEvent(event)
        default:
            super.sendEvent(event)
        }
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the window's creation from AppDelegate.swift, in a
// controller of its own; its side-button and Go-menu handling removed.

#if canImport(AppKit)
import AppKit
import SwiftUI

/// The Settings window, opened with the size, place and page it was left on. While it is open the app has a Dock icon, so the window can be found with ⌘⇥.
public final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let sections: [SettingsSidebarSection]
    private let router: SettingsRouter
    private var window: NSWindow?

    /// The layout's design size; the window can only grow from here.
    static let minContentSize = NSSize(width: 772, height: 528)
    private static let frameName = "MacPlusPlusSettings"

    public init(sections: [SettingsSidebarSection], router: SettingsRouter) {
        self.sections = sections
        self.router = router
    }

    /// Open Settings, or bring it forward, on the page called `page` (nil keeps the last one).
    public func show(_ page: String? = nil) {
        if let page, sections.contains(where: { $0.items.contains { $0.id == page } }) { router.request(page) }
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let host = NSHostingController(rootView: SettingsView(sections: sections, router: router))
        // Empty on purpose: any automatic option here lets SwiftUI's content, which
        // varies page to page, drive the window's size, which is the user's to drag.
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.title = "mac++ Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        // Settings opens on the Space the user is looking at rather than on the Space it was last
        // shown on, another app's full-screen Space included.
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenPrimary, .fullScreenAuxiliary]
        window.contentMinSize = Self.minContentSize
        window.setContentSize(Self.minContentSize)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.delegate = self
        if !window.setFrameUsingName(Self.frameName) { window.center() }
        window.setFrameAutosaveName(Self.frameName)
        return window
    }

    /// Development only: `page` offscreen, for a picture. Without the sidebar, whose material doesn't
    /// draw off the screen.
    @MainActor public static func snapshot(_ page: SettingsSidebarItem, dark: Bool) -> NSWindow {
        OffscreenSnapshot.window(page.content.background(Color(nsColor: .windowBackgroundColor)),
                                 size: CGSize(width: minContentSize.width - 210, height: minContentSize.height), dark: dark)
    }

    /// The window goes once closed, so no page of it is left reading the system for nobody.
    public func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window?.setFrameAutosaveName("")
        AppWindowController.leaveDockIfLast(closing: window)
        window = nil
    }
}
#endif

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: one item with mac++'s apple, filled in while MacsBored
// hands macOS's shortcuts to an app; metrics, countdown, badges and the clipboard item removed.

import AppKit
import Combine

/// Owns the menu bar presence: the glyph and its tooltip. Click handling is delegated back to the
/// AppDelegate.
@MainActor
final class StatusItemController {
    var onLeftClick: (() -> Void)?
    var onRightClick: (() -> Void)?

    private(set) var statusItem: NSStatusItem!
    private var cancellables = Set<AnyCancellable>()
    private static let mainAutosaveName = "MacPlusPlusMenuBarItem"

    var button: NSStatusBarButton? { statusItem.button }

    func containsStatusItem(at screenPoint: NSPoint) -> Bool {
        guard statusItem.isVisible, let button,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(screenPoint) }) else { return false }
        return localPoint(screenPoint, on: screen, in: button) != nil
    }

    func localPoint(_ point: NSPoint, on screen: NSScreen, in button: NSStatusBarButton) -> NSPoint? {
        let reported = button.window?.convertToScreen(button.convert(button.bounds, to: nil))
        return StatusItemAnchorSupport.statusItemPoint(point, on: screen.frame,
                                                      accessibilityFrame: button.accessibilityFrame(),
                                                      reportedFrame: reported, bounds: button.bounds,
                                                      flipped: button.isFlipped)
    }

    init() {
        installStatusItem()
        bind()
    }

    /// Creates the status item and configures its button. The menu bar item is the
    /// app's entry point, so an empty behavior set keeps it from being dragged off
    /// the bar (reordering still works), and forcing isVisible undoes any hidden
    /// state macOS may have persisted. If it ever goes missing, re-opening the app
    /// recovers access (see applicationShouldHandleReopen).
    private func installStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // A stable identity so macOS remembers the item's position across launches
        // and across rebuilds, instead of re-placing it at the crowded default spot.
        statusItem.autosaveName = Self.mainAutosaveName
        statusItem.behavior = []
        statusItem.isVisible = true
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateIconAppearance(passing: MacsBoredService.shared.isPassingThrough)
    }

    /// Tears the status item down and builds a fresh one, dropping the hidden state
    /// macOS remembered for it so the rebuilt one is not put straight back out of
    /// sight, while keeping the spot the person arranged, which a brand new
    /// identity would throw away.
    func recreateStatusItem() {
        // The item goes away first: AppKit writes its placement and remembered
        // visibility back under its own name as it is removed, which would put
        // back whatever was cleared a moment earlier.
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        for key in ["Visible", "VisibleCC"] {
            UserDefaults.standard.removeObject(forKey: "NSStatusItem \(key) \(Self.mainAutosaveName)")
        }
        installStatusItem()
    }

    private func bind() {
        MacsBoredService.shared.$config.combineLatest(MacsBoredService.shared.$plan)
            .map { $0.isEnabled && $1.isActive }
            .removeDuplicates()
            .sink { [weak self] in self?.updateIconAppearance(passing: $0) }
            .store(in: &cancellables)
    }

    /// mac++'s apple, solid with the "++" cut out while MacsBored is handing macOS's shortcuts to an
    /// app, so it is plain from the menu bar that ⌘⇥ and the rest are going somewhere else.
    private func updateIconAppearance(passing: Bool) {
        button?.image = MacPlusPlusGlyph.templateImage(filled: passing)
        button?.toolTip = passing ? "mac++ · shortcuts going to the app in front" : "mac++"
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { onRightClick?() } else { onLeftClick?() }
    }
}

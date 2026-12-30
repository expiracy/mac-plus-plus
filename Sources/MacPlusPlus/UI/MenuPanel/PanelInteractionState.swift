// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: a chooser opened from the panel is the one thing that
// holds it open; the running operations of Vorssaint's features removed.

import AppKit

/// Shared hints between the panel content and the AppKit popover host.
final class PanelInteractionState {
    static let shared = PanelInteractionState()

    /// A modal file chooser is up over the panel. Its clicks land in another process, and closing the
    /// panel underneath it would throw away what the chooser was opened for.
    var isPresentingPopoverModal = false

    /// The one answer every AppKit dismissal path uses.
    var preventsPopoverDismissal: Bool { isPresentingPopoverModal }

    /// The screen the menu bar icon is on, so the panel caps its height against
    /// that display instead of whichever one happens to be main. Deliberately
    /// not published: the panel reads it while measuring itself, and announcing
    /// a change mid layout would bounce the very height it is capping.
    var anchorScreen: NSScreen?

    private init() {}
}

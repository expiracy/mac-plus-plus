// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the app's name in comments; only the yield is kept.

import AppKit

/// Every yield goes through here. `yieldActivation(to:)` only hands over
/// activation this app holds, and mac++ (`LSUIElement`, non-activating
/// panels) can hold none by the time the panel has closed, so the yield gave away
/// nothing and the cooperative `activate(from:)` after it was refused.
/// Self-activating first gives the yield something to hand over.
enum ActivationHandoff {
    static func yield(to app: NSRunningApplication) {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.yieldActivation(to: app)
    }
}

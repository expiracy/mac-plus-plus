// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: only the test for a parked window is kept.

import CoreGraphics

/// Pure decisions about windows that live on a Space the user is not currently looking at. Kept free
/// of AppKit and window-server calls so the unit tests can exercise every branch.
enum SpaceHopSupport {
    /// A window the window server places on at least one Space, none of which
    /// is visible right now, is a real window parked elsewhere. A window on no
    /// Space at all is a leftover surface (the ghosts the Accessibility veto
    /// exists for), and a window on a visible Space needs no special handling.
    static func isParkedOnHiddenSpace(windowSpaces: [UInt64], visibleSpaces: Set<UInt64>) -> Bool {
        guard !windowSpaces.isEmpty, !visibleSpaces.isEmpty else { return false }
        return !windowSpaces.contains { visibleSpaces.contains($0) }
    }
}

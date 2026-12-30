// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the brand badge, metric colours and the notch and
// Liquid Glass surfaces removed; the panel's surface can stand on the window's colour, for a picture.

import AppKit
import SwiftUI

/// Shared look & feel.
enum Theme {
    static let spaceGradient = LinearGradient(
        colors: [Color(white: 0.10),
                 Color(white: 0.04),
                 Color.black],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// The panel's surfaces and card styling.
enum PanelSurface {
    /// Whether the menu popover hosts the panel across its whole balloon, so the
    /// panel's own surface can reach the arrow. Only macOS 26 lays the content
    /// out that way. On macOS 15, `hasFullSizeContent` publishes the full-size
    /// safe area but leaves the view at its content size in the frame's
    /// lower-left corner: the popover grows by that safe area, the panel sits off
    /// center, and a band of system material shows along the top and right edges.
    static var popoverHostsFullSizeContent: Bool {
        if #available(macOS 26.0, *) { return true }
        return false
    }

    static func baseFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.white.opacity(0.68) : Color.black.opacity(0.42)
    }

    static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .light ? Color.white.opacity(0.38) : Color.white.opacity(0.075)
    }

    /// Raised contrast is asked for by someone who cannot see a hairline at a
    /// tenth of an opacity, so the outlines that separate one card from the
    /// next are the ones that answer. A panel is rebuilt every time it opens,
    /// which is when a change to this setting shows.
    static func border(for scheme: ColorScheme) -> Color {
        let raised = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        return scheme == .light
            ? Color.black.opacity(raised ? 0.24 : 0.09)
            : Color.white.opacity(raised ? 0.28 : 0.11)
    }

    /// `cardFill` and `border` as colours that follow the appearance they are drawn in, for views
    /// that take a colour rather than ask for the scheme.
    static let card = following(cardFill)
    static let outline = following(border)

    private static func following(_ color: @escaping (ColorScheme) -> Color) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            NSColor(color(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light))
        })
    }
}

func sectionTitle(_ text: String) -> some View {
    Text(text.uppercased())
        .font(.system(size: 10, weight: .semibold))
        .kerning(0.5)
        .foregroundStyle(.secondary)
}

extension View {
    /// The rounded card background used by every panel section. A card
    /// holding a list of rows is not padded: each row brings its own insets,
    /// so hover highlights and separators can reach the card's edges.
    func panelCard(padded: Bool = true) -> some View {
        modifier(PanelCardModifier(padded: padded))
    }
}

private struct PanelCardModifier: ViewModifier {
    var padded = true
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(padded ? 10 : 0)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(PanelSurface.cardFill(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.7)
            )
    }
}

extension View {
    /// The panel's own surface. `picture` stands it on the window's colour: a picture has no popover
    /// around it, and no desktop behind.
    func panelGlassSurface(picture: Bool = false) -> some View {
        modifier(PanelGlassSurface(picture: picture))
    }
}

private struct PanelGlassSurface: ViewModifier {
    let picture: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View { content.background(background) }

    @ViewBuilder
    private var background: some View {
        // Content stays in the safe area, so nothing interactive can end up
        // under the arrow; only this background bleeds into it. The popover clips
        // it to its own balloon, so the surface is a plain rectangle: rounding would
        // expose the system material at the corners, while stroking would duplicate
        // the outline AppKit already draws. Before macOS 26, inset content uses
        // the native popover material alone: a separate rounded card cannot
        // follow the balloon's corners and leaves a second outline.
        if picture {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PanelSurface.baseFill(for: colorScheme))
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor)))
        } else if PanelSurface.popoverHostsFullSizeContent {
            Rectangle()
                .fill(.regularMaterial)
                .overlay(Rectangle().fill(PanelSurface.baseFill(for: colorScheme)))
                .ignoresSafeArea()
        } else {
            Color.clear
        }
    }
}

@MainActor
func appDelegate() -> AppDelegate? {
    NSApp.delegate as? AppDelegate
}

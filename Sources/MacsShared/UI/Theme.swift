// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the brand badge, metric colours and the notch and
// Liquid Glass surfaces removed; the panel's surface drawn behind mac++'s bubble.

#if canImport(AppKit)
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
public enum PanelSurface {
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
    public static let card = following(cardFill)
    public static let outline = following(border)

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
    public func panelCard(padded: Bool = true) -> some View {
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

/// The panel's tint over its material, in the bubble's shape. The material is `PanelMaterial`,
/// behind it; a picture of the panel, which has no desktop behind it, stands on the window's colour.
struct PanelGlassSurface: View {
    var nubX: CGFloat?
    var picture: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = SpeechBubbleShape(nubX: nubX)
        shape
            .fill(PanelSurface.baseFill(for: colorScheme))
            .background(shape.fill(picture ? Color(nsColor: .windowBackgroundColor) : .clear))
            .overlay(shape.stroke(PanelSurface.border(for: colorScheme), lineWidth: 1))
    }
}

/// The desktop behind the panel, blurred, cut to the bubble. SwiftUI's materials blur only what is in
/// the window, and the panel's window is clear, so this is AppKit's, with the bubble as its mask.
struct PanelMaterial: NSViewRepresentable {
    var nubX: CGFloat?
    /// The size the bubble is drawn at (`MenuSize`): this view is not scaled with the panel's content.
    var scale: CGFloat

    func makeNSView(context: Context) -> BubbleEffectView {
        let view = BubbleEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: BubbleEffectView, context: Context) {
        view.nubX = nubX
        view.scale = scale
        view.cut()
    }

    final class BubbleEffectView: NSVisualEffectView {
        var nubX: CGFloat?
        var scale: CGFloat = 1

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            cut()
        }

        func cut() {
            guard bounds.width > 0, bounds.height > 0 else { return }
            let (nubX, scale) = (nubX, scale)
            maskImage = NSImage(size: bounds.size, flipped: true) { rect in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                context.scaleBy(x: scale, y: scale)
                let unscaled = CGRect(x: 0, y: 0, width: rect.width / scale, height: rect.height / scale)
                context.addPath(SpeechBubbleShape(nubX: nubX).path(in: unscaled).cgPath)
                context.setFillColor(.black)
                context.fillPath()
                return true
            }
        }
    }
}
#endif

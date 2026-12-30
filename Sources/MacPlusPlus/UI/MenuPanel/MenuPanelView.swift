// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: the panel, its chrome and its rows' look are kept
// (header, section tabs, back header, footer, row metrics, separator, highlight, shortcut hint, button
// face, fold titles, choice chips, overlay scroller and the row that needs attention); the tabs are
// mac++'s tools, with their pages opening over them; wider, and drawn at the size chosen in Settings.
// Every section and feature is removed.

import SwiftUI

/// The panel under the menu-bar icon: mac++'s mark, the tools' tabs, any app-wide warning, the chosen
/// tool's page, then the footer that belongs to the whole app: Settings and Quit. Help and a tool's own
/// pages open in the same space, a back header in the tabs' place and no footer. Laid out at its own
/// size, then drawn (and clicked) at the size chosen.
struct MenuPanelView: View {
    @ObservedObject var focus: MenuPanelFocus

    var body: some View {
        ScaledLayout(scale: focus.size.scale) {
            MenuPanelContent(focus: focus).scaleEffect(focus.size.scale, anchor: .topLeading)
        }
        .panelGlassSurface(picture: focus.picture)
    }
}

/// Its one child at the child's own size, reporting that size times `scale`.
private struct ScaledLayout: Layout {
    var scale: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(.unspecified)
        return CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        child.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(child.sizeThatFits(.unspecified)))
    }
}

private struct MenuPanelContent: View {
    @ObservedObject var focus: MenuPanelFocus
    @ObservedObject private var permissions = Permissions.shared

    private enum Metric {
        static let width: CGFloat = 440
        static let edge: CGFloat = 12
        /// The back header and the page's bar, with their padding.
        static let header: CGFloat = 36
        static let bar: CGFloat = 60
        /// All of the panel but the tool's page: the mark, the tabs, the footer and the space between.
        static let chrome: CGFloat = 162
        /// The row that asks for Accessibility, and the space over it.
        static let attention: CGFloat = 58
    }

    /// The tallest the panel draws: the visible height of the screen the menu bar icon is on, less a
    /// margin, in the view's own points at the size chosen.
    private var maxHeight: CGFloat {
        let screen = PanelInteractionState.shared.anchorScreen ?? NSScreen.main
        return max(360, ((screen?.visibleFrame.height ?? 800) - 28) / focus.size.scale)
    }

    var body: some View {
        VStack(spacing: 0) {
            if let top = focus.stack.last {
                PanelNavigationHeader(title: top.title, previous: previousTitle) { focus.back() }
                    .padding([.horizontal, .top], Metric.edge)
                // Drawn edge to edge, as a tool's page is: each page keeps its own margin. Its own
                // height, until that would run the panel off the screen; then it scrolls.
                ScrollView {
                    top.subpage.content
                        .environment(\.closePage) { focus.back() }
                        .overlayScroller()
                        .environment(\.stepAway) { work in
                            if let delegate = appDelegate() { delegate.withPanelSteppedAside(work) } else { work() }
                        }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: maxHeight - Metric.header - (top.subpage.bar == nil ? 0 : Metric.bar))
                .fixedSize(horizontal: false, vertical: true)
                .id(top.id)
                if let bar = top.subpage.bar {
                    Divider()
                    bar
                        .environment(\.closePage) { focus.back() }
                        .padding(Metric.edge)
                }
            } else {
                VStack(spacing: Metric.edge) {
                    MenuPanelHeader()
                    PanelSectionNavigation(tabs: focus.tabs, selected: focus.selected) { focus.select($0) }
                    if needsAccessibility {
                        PanelAttentionRow(title: "mac++ needs Accessibility", caption: nil, buttonTitle: "Grant") {
                            appDelegate()?.closePopover()
                            permissions.requestAccessibility()
                        }
                    }
                }
                .padding([.horizontal, .top], Metric.edge)
                MenuPageView(model: focus.current.model,
                             maxHeight: maxHeight - Metric.chrome - (needsAccessibility ? Metric.attention : 0))
                    .environment(\.openHelp) { focus.open(MenuPanelPage.help) }
                    .id(focus.selected)
                    // Over the footer, so a row's choices bubble that runs past the page isn't drawn under it.
                    .zIndex(1)
                footer
            }
        }
        .frame(width: Metric.width)
    }

    private var needsAccessibility: Bool { !permissions.accessibility && !focus.picture }

    /// The page back goes to.
    private var previousTitle: String {
        focus.stack.dropLast().last?.title ?? focus.current.feature.title
    }

    /// The whole app's buttons: Settings (its own window, which opens beside the panel) and Quit.
    private var footer: some View {
        HStack(spacing: 8) {
            PanelFooterButton(title: "Settings", systemImage: "gearshape", help: "mac++ settings (⌘,)") {
                if !focus.picture { appDelegate()?.openSettingsWindow() }
            }
            PanelFooterButton(title: "Quit", systemImage: "power", help: "Quit mac++ (⌘Q)") {
                if !focus.picture { NSApp.terminate(nil) }
            }
        }
        .padding([.horizontal, .bottom], Metric.edge)
    }
}

/// The mark across the top of the panel.
struct MenuPanelHeader: View {
    var body: some View {
        MacPlusPlusGlyph(filled: true)
            .foregroundStyle(.primary)
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)
            .frame(height: 28)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
    }
}

/// The panel's tabs, one a tool, as symbols in one box.
struct PanelSectionNavigation: View {
    let tabs: [MenuPageTab]
    let selected: Int
    let select: (Int) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                let isActive = selected == index
                Button {
                    select(index)
                } label: {
                    Image(systemName: tab.feature.symbol)
                        .font(.system(size: 13.5, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(isActive ? Color.accentColor : Color.secondary.opacity(0.86))
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isActive ? navigationActiveFill : Color.clear)
                )
                .help("\(tab.feature.title) (⌘\(index + 1))")
                // Icon-only tabs: VoiceOver reads the tool's name, not the
                // symbol's, and hears which one is showing.
                .accessibilityLabel(tab.feature.title)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(PanelSurface.cardFill(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.7)
        )
    }

    private var navigationActiveFill: Color {
        colorScheme == .light ? Color.accentColor.opacity(0.13) : Color.accentColor.opacity(0.20)
    }
}

/// The header of a page opened over a tool's page: back, then the page's title.
struct PanelNavigationHeader: View {
    let title: String
    /// The page it goes back to.
    let previous: String
    let back: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 8) {
            Button(action: back) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 24, height: 24)
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(PanelSurface.cardFill(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.7)
            )
            .help("Back to \(previous) (esc)")
            .accessibilityLabel("Back to \(previous)")

            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// One of the footer's buttons, which belong to the whole app.
struct PanelFooterButton: View {
    let title: String
    let systemImage: String
    let help: String
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .labelStyle(.titleAndIcon)
                .padding(.horizontal, 7)
                .frame(maxWidth: .infinity, minHeight: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(PanelSurface.cardFill(for: colorScheme))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(PanelSurface.border(for: colorScheme), lineWidth: 0.8)
                )
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help(help)
        .accessibilityLabel(help)
    }
}

// MARK: - Grouped rows

/// Spacing shared by the rows of one card. Separators start under the
/// titles rather than the icons.
enum PanelRowMetrics {
    static let iconWidth: CGFloat = 26
    static let iconSpacing: CGFloat = 9
    static let horizontalInset: CGFloat = 10
    static let separatorInset = horizontalInset + iconWidth + iconSpacing
}

/// The hover fill of a tappable row, inset from the group's edges so it
/// never crosses the rounded corners of the card around it.
struct PanelRowHighlight: View {
    let isVisible: Bool

    init(isVisible: Bool) { self.isVisible = isVisible }

    var body: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(Color.primary.opacity(isVisible ? 0.06 : 0))
            .padding(3)
    }
}

/// A row's icon: a plain symbol in the accent, or quiet while the row is off.
struct PanelRowIcon: View {
    let systemImage: String
    var tint: Color

    init(_ systemImage: String, tint: Color = .accentColor) {
        self.systemImage = systemImage
        self.tint = tint
    }

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: PanelRowMetrics.iconWidth)
            .accessibilityHidden(true)
    }
}

/// A section's title that folds it: a chevron before the name in small capitals; click it to fold the
/// section to its title or open it again.
struct FoldTitle: View {
    let title: String
    let folded: Bool
    let toggle: () -> Void

    var body: some View {
        Button { withAnimation(.easeOut(duration: 0.15)) { toggle() } } label: {
            HStack(spacing: 6) {
                FoldChevron(folded: folded)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(folded ? "Show \(title)" : "Hide \(title)")
        .accessibilityLabel(title)
        .accessibilityValue(folded ? "Collapsed" : "Expanded")
    }
}

/// The chevron before something that folds: right while folded, down while open.
struct FoldChevron: View {
    let folded: Bool

    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 8.5, weight: .bold))
            .foregroundStyle(.secondary)
            .rotationEffect(.degrees(folded ? 0 : 90))
    }
}

/// One of a few choices, side by side: a capsule, in the accent when it is the one chosen.
struct PanelChipStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .frame(minHeight: 22)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(isSelected
                ? Color.accentColor.opacity(configuration.isPressed ? 0.8 : 1)
                : Color.primary.opacity(configuration.isPressed ? 0.16 : 0.07)))
            .contentShape(Capsule())
    }
}

/// Something that needs fixing before it works: its row in orange, with the one button that fixes it.
struct PanelAttentionRow: View {
    let title: String
    let caption: String?
    let buttonTitle: String?
    let action: () -> Void

    var body: some View {
        HStack(spacing: PanelRowMetrics.iconSpacing) {
            PanelRowIcon("exclamationmark.triangle.fill", tint: .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let caption {
                    Text(caption)
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            if let buttonTitle {
                Button(action: action) {
                    Label(buttonTitle, systemImage: "hand.raised.fill")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .panelCard()
    }
}

/// Keeps the scroll view it is in on an overlay scroller, so it never reserves a legacy gutter on the
/// right (which, when the system is set to always show scroll bars, would push the fixed-width panel
/// content off-center).
private struct OverlayScroller: NSViewRepresentable {
    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        func apply() {
            enclosingScrollView?.scrollerStyle = .overlay
            enclosingScrollView?.autohidesScrollers = true
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ probe: Probe, context: Context) { probe.apply() }
}

extension View {
    /// On what a scroll view of the panel holds: scrolls under an overlay scroller, whatever the system's
    /// own setting.
    func overlayScroller() -> some View { background(OverlayScroller()) }

    /// The hairline over every row of a card but the first.
    func panelRowSeparator(first: Bool, leading: CGFloat = PanelRowMetrics.separatorInset) -> some View {
        overlay(alignment: .top) {
            if !first {
                Divider()
                    .padding(.leading, leading)
                    .padding(.trailing, PanelRowMetrics.horizontalInset)
                    .accessibilityHidden(true)
            }
        }
    }

    /// A row's keys, on a small rounded square.
    func panelShortcutHint(isLit: Bool = false) -> some View {
        font(.system(size: 10, weight: .semibold, design: .rounded))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.primary.opacity(isLit ? 0.12 : 0.06))
            )
    }

    /// The face of the panel's small buttons and choices: a card in miniature, tinted with the accent
    /// as the chosen tab is.
    func panelButtonFace(selected: Bool = false, hovering: Bool = false, height: CGFloat = 26) -> some View {
        modifier(PanelButtonFace(selected: selected, hovering: hovering, height: height))
    }
}

private struct PanelButtonFace: ViewModifier {
    let selected: Bool
    let hovering: Bool
    let height: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        content
            .font(.system(size: 11, weight: selected ? .semibold : .medium))
            .foregroundStyle(selected ? Color.accentColor : Color.primary)
            .padding(.horizontal, 8)
            .frame(height: height)
            .background(shape.fill(selected ? Color.accentColor.opacity(colorScheme == .light ? 0.13 : 0.20)
                                   : PanelSurface.cardFill(for: colorScheme)))
            .background(shape.fill(Color.primary.opacity(hovering ? 0.06 : 0)))
            .overlay(shape.strokeBorder(selected ? Color.accentColor.opacity(0.45) : PanelSurface.border(for: colorScheme),
                                        lineWidth: 0.8))
            .contentShape(shape)
    }
}

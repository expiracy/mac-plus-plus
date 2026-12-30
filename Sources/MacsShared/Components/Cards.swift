#if canImport(AppKit)
import AppKit
import SwiftUI

// The pieces every surface of mac++ is built from (the dropdown, onboarding, Settings, Help and each
// tool's own windows), so a card, a tile or a lesson step looks the same wherever it appears.

/// A card's corner, fill and edge in one place: the panel's own (`panelCard`).
public enum CardStyle {
    public static let corner: CGFloat = 10
    public static let fill = PanelSurface.card
    public static let stroke = PanelSurface.outline
    /// A row's height; and, for a row that is a card of its own, its corner and the gap to the next.
    public static let rowHeight: CGFloat = 36
    public static let rowCorner: CGFloat = 10
    public static let rowGap: CGFloat = 6
}

/// A section's name over its cards: small capitals, spaced out, in the secondary colour.
public struct SectionLabel: View {
    let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        sectionTitle(text)
            .lineLimit(1)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The ? beside a name that opens its Help: quiet until the pointer is on it.
public struct HelpButton: View {
    let subject: String
    let action: () -> Void
    @State private var hovering = false

    public init(subject: String, action: @escaping () -> Void) {
        self.subject = subject
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(hovering ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("\(subject) Help")
        .accessibilityLabel("\(subject) Help")
    }
}

extension EnvironmentValues {
    /// Set by the dropdown on a tool's page: opens that tool's Help over it.
    @Entry public var openHelp: (() -> Void)? = nil
    /// Set by the dropdown on a page opened over a tool's page: goes back to the page under it.
    @Entry public var closePage: (() -> Void)? = nil
    /// Set by the dropdown on a page opened over a tool's page: runs something that leaves the
    /// dropdown for a moment (a modal file chooser) with the dropdown hidden, and brings it back after.
    @Entry public var stepAway: (() -> Void) -> Void = { $0() }
}

/// A small title, with anything at its end (a switch for them all), over a rounded panel of rows (the rows draw their own padding and hairlines).
public struct TitledCard<Content: View>: View {
    let title: String
    let trailing: AnyView?
    let content: Content

    public init(_ title: String, trailing: AnyView? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionLabel(title)
                Spacer()
                trailing
            }
            .padding(.horizontal, 4)
            VStack(spacing: 0) { content }
                .background(RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous).fill(CardStyle.fill))
                .overlay(RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous).strokeBorder(CardStyle.stroke))
                .clipShape(RoundedRectangle(cornerRadius: CardStyle.corner, style: .continuous))
        }
    }
}

/// The line above a lesson's picture, with its buttons at its right.
public struct LessonIntro<Trailing: View>: View {
    let text: String
    let trailing: Trailing

    public init(text: String, @ViewBuilder trailing: () -> Trailing) {
        self.text = text
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: 6) {
            Text(text).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                .contentTransition(.numericText())
            Spacer()
            trailing
        }
        .controlSize(.small)
        .frame(height: 24)
    }
}

extension LessonIntro where Trailing == EmptyView {
    public init(text: String) { self.init(text: text) { EmptyView() } }
}

/// One thing to do in a lesson, ticked once it has been done.
public struct LessonStep: View {
    let title: String
    let detail: String
    let done: Bool

    public init(title: String, detail: String, done: Bool) {
        self.title = title
        self.detail = detail
        self.done = done
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? Color.accentColor : Color.secondary)
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "Done" : "Not yet")
    }
}

/// App icons by bundle identifier, looked up once.
public enum AppIcons {
    private static var cache: [String: NSImage] = [:]

    public static func icon(bundleID: String) -> NSImage? {
        if let cached = cache[bundleID] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        image.size = NSSize(width: 64, height: 64)
        cache[bundleID] = image
        return image
    }
}
#endif

import AppKit
import SwiftUI

/// What a Help page says (a tool's, or mac++'s): what it is for, the shape of what you make with it
/// (the parts one is made of, in the order they act, with a few whole examples), how the rest of it
/// works, and its keys.
struct HelpContent {
    /// The general shape of the thing a tool makes ("an action": a trigger, its steps, and where and
    /// when), so the page explains what people can do before how each control works.
    struct Shape {
        /// One part, in the order the parts act.
        struct Part: Identifiable {
            let symbol: String
            let title: String
            /// What the part is, in general, with the kinds it can be.
            let text: String
            var id: String { title }

            init(_ symbol: String, _ title: String, _ text: String) {
                self.symbol = symbol
                self.title = title
                self.text = text
            }
        }

        /// The section's heading: "What an action is made of".
        let title: String
        let parts: [Part]
        /// Whole examples, each a phrase per part in the parts' order (fewer phrases leave the
        /// later parts out).
        let examples: [[String]]
        /// A word under the parts, such as what happens when a part is left empty.
        let footnote: String?

        init(_ title: String, parts: [Part], examples: [[String]] = [], footnote: String? = nil) {
            self.title = title
            self.parts = parts
            self.examples = examples
            self.footnote = footnote
        }
    }

    struct Topic: Identifiable {
        let symbol: String
        let title: String
        let text: String
        var id: String { title }

        init(_ symbol: String, _ title: String, _ text: String) {
            self.symbol = symbol
            self.title = title
            self.text = text
        }
    }

    struct Key: Identifiable {
        let keys: String
        let what: String
        var id: String { keys + what }

        init(_ keys: String, _ what: String) {
            self.keys = keys
            self.what = what
        }
    }

    /// Something Help can do beside explain, such as show a file in Finder. It leaves the dropdown.
    struct Link: Identifiable {
        let title: String
        let action: () -> Void
        var id: String { title }

        init(_ title: String, action: @escaping () -> Void) {
            self.title = title
            self.action = action
        }
    }

    var name: String
    /// One line under the name: what the tool does.
    var tagline: String
    var logo: (CGFloat) -> AnyView
    /// What the Help page calls the tool ("Windows"), when not `name`.
    var title: String?
    /// The one-colour mark at the top of the Help page, drawn at a size, when not `logo`.
    var mark: ((CGFloat) -> AnyView)?
    /// What you make with the tool and the parts it's made of, drawn above `topics`.
    var shape: Shape?
    var topics: [Topic]
    var keys: [Key]
    /// A last word, such as where the tool keeps its settings.
    var footnote: String?
    /// Drawn above the lessons, under the last word.
    var links: [Link]

    init(name: String, tagline: String, logo: @escaping (CGFloat) -> AnyView, title: String? = nil,
                mark: ((CGFloat) -> AnyView)? = nil, shape: Shape? = nil, topics: [Topic], keys: [Key] = [],
                footnote: String? = nil, links: [Link] = []) {
        self.shape = shape
        self.links = links
        self.name = name
        self.tagline = tagline
        self.logo = logo
        self.title = title
        self.mark = mark
        self.topics = topics
        self.keys = keys
        self.footnote = footnote
    }
}
extension HelpContent {
    /// A `mark` drawn from an SF Symbol, in one colour, about the size asked for.
    static func symbolMark(_ symbol: String) -> (CGFloat) -> AnyView {
        { size in
            AnyView(Image(systemName: symbol).font(.system(size: size * 0.8, weight: .regular))
                .foregroundStyle(.primary).frame(width: size, height: size).accessibilityHidden(true))
        }
    }
}

/// A Help page, in the dropdown (a tool's) or the Settings window, on Settings' cards: what it is for,
/// the shape of what you make with it, how the rest works, its keys and any last word, then its
/// lessons again (in the onboarding window).
struct HelpPane: View {
    let content: HelpContent
    let replayTitle: String
    let onReplay: () -> Void

    init(content: HelpContent, replayTitle: String, onReplay: @escaping () -> Void) {
        self.content = content
        self.replayTitle = replayTitle
        self.onReplay = onReplay
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 6) {
                (content.mark ?? content.logo)(40)
                Text(content.title ?? content.name).font(.system(size: 15, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(content.tagline).font(.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            if let shape = content.shape { HelpShapeCards(shape: shape) }
            SettingsCard(title: content.shape == nil ? "How it works" : "Good to know") {
                ForEach(content.topics) { SettingsRow(symbol: $0.symbol, title: $0.title, caption: $0.text) }
            }
            if !content.keys.isEmpty {
                SettingsCard(title: "Keys") {
                    ForEach(content.keys) { key in
                        HStack {
                            Text(key.what)
                            Spacer(minLength: 12)
                            Text(key.keys).foregroundStyle(.secondary).fixedSize().panelShortcutHint()
                        }
                    }
                }
            }
            SettingsCard(note: content.footnote) {
                HStack(spacing: 8) {
                    ForEach(content.links) { Button($0.title, action: $0.action) }
                    Button(replayTitle, action: onReplay)
                }
            }
        }
    }
}

/// A shape's cards: its parts joined by arrows, then each part on a row of its own, then its
/// examples, each one whole, its phrases joined by the same arrows.
private struct HelpShapeCards: View {
    let shape: HelpContent.Shape

    var body: some View {
        SettingsCard(title: shape.title, note: shape.footnote) {
            flow
            ForEach(shape.parts) { SettingsRow(symbol: $0.symbol, title: $0.title, caption: $0.text) }
        }
        if !shape.examples.isEmpty {
            SettingsCard(title: "For example") {
                ForEach(Array(shape.examples.enumerated()), id: \.offset) { _, phrases in
                    Self.sentence(phrases)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// The parts' names in order, an arrow between each: the shape at a glance. Drawn smaller, then
    /// without the parts' symbols, when the menu is too narrow for it (the larger sizes).
    private var flow: some View {
        ViewThatFits(in: .horizontal) {
            strip(font: .callout, spacing: 8, symbols: true)
            strip(font: .caption, spacing: 5, symbols: true)
            strip(font: .caption, spacing: 4, symbols: false)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func strip(font: Font, spacing: CGFloat, symbols: Bool) -> some View {
        HStack(spacing: spacing) {
            ForEach(Array(shape.parts.enumerated()), id: \.offset) { index, part in
                if index > 0 { Self.arrow.accessibilityHidden(true) }
                HStack(spacing: 5) {
                    if symbols {
                        Image(systemName: part.symbol).font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    Text(part.title).font(font.weight(.semibold)).lineLimit(1)
                }
                .padding(.horizontal, spacing)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                .fixedSize()
            }
        }
    }

    private static var arrow: some View {
        Image(systemName: "arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(.tertiary)
    }

    /// "⌥Space → Open Terminal → Only in Finder", the arrows faint.
    private static func sentence(_ phrases: [String]) -> Text {
        phrases.filter { !$0.isEmpty }.enumerated().reduce(Text("")) { text, item in
            item.offset == 0 ? text + Text(item.element)
                : text + Text("  →  ").foregroundStyle(.tertiary) + Text(item.element)
        }
    }
}

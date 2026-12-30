// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: rows tied to Vorssaint's features removed; a card can
// carry a note under its rows; SettingsPageLayout added from its pages' shared layout.

#if canImport(AppKit)
import SwiftUI

/// One rounded group of related controls on a Settings page, with an optional
/// heading, and an optional note under them.
public struct SettingsCard<Content: View>: View {
    let title: String?
    let note: String?
    let content: Content

    public init(title: String? = nil, note: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            if let title {
                Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            }
            content
            if let note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Where a row's text column starts, so follow-up controls can line up with it.
let settingsRowTextInset: CGFloat = 26 + 12

/// Icon, title, a few words of explanation and the control on the right.
public struct SettingsRow<Accessory: View>: View {
    let symbol: String
    let title: String
    let caption: String?
    let accessory: Accessory

    public init(symbol: String, title: String, caption: String? = nil,
                @ViewBuilder accessory: () -> Accessory) {
        self.symbol = symbol
        self.title = title
        self.caption = caption
        self.accessory = accessory()
    }

    public var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 26, height: 26)
                .background(Color.accentColor.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let caption {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            accessory
        }
    }
}

extension SettingsRow where Accessory == EmptyView {
    public init(symbol: String, title: String, caption: String? = nil) {
        self.init(symbol: symbol, title: title, caption: caption) { EmptyView() }
    }
}

/// A row that picks one of a few options: segments beside the title while the
/// row fits on one line, under the title otherwise, and a menu there when the
/// segments don't fit either. A row wider than its column would center the page
/// and cut it on both sides.
public struct SettingsChoiceRow<Value: Hashable, Options: View>: View {
    let symbol: String
    let title: String
    let caption: String?
    @Binding var selection: Value
    let options: Options

    public init(symbol: String, title: String, caption: String? = nil, selection: Binding<Value>,
                @ViewBuilder options: () -> Options) {
        self.symbol = symbol
        self.title = title
        self.caption = caption
        _selection = selection
        self.options = options()
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            SettingsRow(symbol: symbol, title: title, caption: caption) {
                picker.pickerStyle(.segmented).fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                SettingsRow(symbol: symbol, title: title, caption: caption)
                ViewThatFits(in: .horizontal) {
                    picker.pickerStyle(.segmented).fixedSize()
                    picker.pickerStyle(.menu).fixedSize()
                }
                .padding(.leading, settingsRowTextInset)
            }
        }
    }

    private var picker: some View {
        Picker(title, selection: $selection) { options }.labelsHidden()
    }
}

/// A page of the Settings window: its title over its cards, scrolling once they are taller than it.
public struct SettingsPageLayout<Content: View>: View {
    let title: String
    let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                content
            }
            .frame(maxWidth: 760, alignment: .leading)
            .padding(22)
            .frame(maxWidth: .infinity)
        }
    }
}
#endif

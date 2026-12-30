// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: only the card's drawing is kept; the app's icon, which is
// dragged into the list, beside the steps; hung from mac++'s bubble.

#if canImport(AppKit)
import SwiftUI

/// The card that walks through granting a permission in System Settings: what it is about, the app's
/// icon beside the numbered steps, then whether it is still waiting.
public struct PermissionGuideCard<Icon: View, More: View>: View {
    let title: String
    let permissionName: String
    let steps: [String]
    let waiting: String
    /// What is said once access is on; nil until it is.
    let granted: String?
    let icon: Icon
    let more: More

    public static var width: CGFloat { 360 }

    public init(title: String, permissionName: String, steps: [String], waiting: String, granted: String?,
                @ViewBuilder icon: () -> Icon, @ViewBuilder more: () -> More) {
        self.title = title
        self.permissionName = permissionName
        self.steps = steps
        self.waiting = waiting
        self.granted = granted
        self.icon = icon()
        self.more = more()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(permissionName)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 12)
                more
            }

            HStack(spacing: 14) {
                icon
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { stepRow($0 + 1, $1) }
                }
            }

            HStack(spacing: 7) {
                if let granted {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(granted)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.green)
                } else {
                    ProgressView()
                        .controlSize(.small)
                    Text(waiting)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 2)
        }
        .padding(14)
        .padding(.top, SpeechBubbleShape.standardNub.height)
        .frame(width: Self.width, alignment: .leading)
        .background(SpeechBubbleShape().fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(SpeechBubbleShape().stroke(Color.primary.opacity(0.12), lineWidth: 1))
        .animation(.easeOut(duration: 0.2), value: granted)
    }

    private func stepRow(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 16, height: 16)
                .background(Circle().fill(Color.accentColor))
            Text(text)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
#endif

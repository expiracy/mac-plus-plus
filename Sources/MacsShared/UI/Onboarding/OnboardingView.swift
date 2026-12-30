// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: Vorssaint's own steps, languages and feature catalogue
// removed; the steps come from each tool's `OnboardingPart`; wider, for the lessons' pictures; mac++'s
// apple on the banner.

#if canImport(AppKit)
import AppKit
import SwiftUI

/// First-run experience, also reachable later through Settings › Help.
public struct OnboardingView: View {
    @ObservedObject var model: OnboardingModel

    /// Room for a lesson's picture at the width it is drawn for.
    public static let size = CGSize(width: 760, height: 730)
    static let gutter: CGFloat = 28

    public init(model: OnboardingModel) {
        self.model = model
    }

    public var body: some View {
        let steps = model.flat
        VStack(spacing: 0) {
            // Scrollable so a step taller than the window can never push the
            // navigation bar out of the fixed frame.
            ScrollView {
                content(steps[min(model.current, steps.count - 1)].step)
                    .frame(maxWidth: .infinity, alignment: .top)
            }
            // Each step starts at its top.
            .id(model.current)

            Divider()
            navigationBar(count: steps.count)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color(nsColor: .windowBackgroundColor))
        // The banner runs under the see-through title bar.
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func content(_ step: OnboardingStep) -> some View {
        if step.hasBanner {
            step.content()
        } else {
            VStack(spacing: 16) {
                StepHeader(icon: step.symbol, title: step.title, subtitle: step.subtitle)
                step.content()
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.horizontal, Self.gutter)
            }
            .padding(.bottom, 20)
        }
    }

    private func navigationBar(count: Int) -> some View {
        HStack {
            Button("Back") {
                withAnimation(.easeInOut(duration: 0.2)) { model.current = max(0, model.current - 1) }
            }
            .disabled(model.current == 0)

            Spacer()

            HStack(spacing: 6) {
                ForEach(0..<count, id: \.self) { i in
                    Capsule()
                        .fill(i == model.current ? Color.accentColor : Color.primary.opacity(0.15))
                        .frame(width: i == model.current ? 18 : 7, height: 7)
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: model.current)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(model.current + 1) of \(count)")

            Spacer()

            Button(model.isLast ? "Start using mac++" : "Continue") {
                if model.isLast {
                    model.finish()
                } else {
                    withAnimation(.easeInOut(duration: 0.2)) { model.current += 1 }
                }
            }
            .keyboardShortcut(.defaultAction)
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
    }
}

/// The first and last steps' banner: mac++'s mark, a title and a line, on the dark gradient.
public struct OnboardingBanner: View {
    let markWidth: CGFloat
    let title: String
    let line: String
    let height: CGFloat

    public init(markWidth: CGFloat, title: String, line: String, height: CGFloat) {
        self.markWidth = markWidth
        self.title = title
        self.line = line
        self.height = height
    }

    public var body: some View {
        ZStack {
            Theme.spaceGradient
            VStack(spacing: 10) {
                MacPlusPlusLogo(size: markWidth)
                Text(title)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
                Text(line)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            .padding(.top, 12)
        }
        .frame(height: height)
    }
}

/// A feature in a few words: its symbol on the dark tile, its name and a line or two on it.
public struct FeatureRow: View {
    let icon: String
    let title: String
    let text: String

    public init(_ icon: String, _ title: String, _ text: String) {
        self.icon = icon
        self.title = title
        self.text = text
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            OnboardingTile(icon: icon, size: 30, corner: 8, symbol: 13)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(text)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Something to tick: its icon (dimmed while it isn't), name and caption, and a check at its end.
public struct FeatureCard<Icon: View>: View {
    let title: String
    let caption: String
    let selected: Bool
    let icon: Icon
    let action: () -> Void

    public init(title: String, caption: String, selected: Bool, action: @escaping () -> Void,
                @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.caption = caption
        self.selected = selected
        self.action = action
        self.icon = icon()
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary.opacity(0.45))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .onboardingChoice(selected: selected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title). \(caption)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A permission: whether mac++ has it, and, until it does, the button that asks for it.
public struct PermissionRow: View {
    let name: String
    let granted: Bool
    let request: () -> Void

    public init(name: String, granted: Bool, request: @escaping () -> Void) {
        self.name = name
        self.granted = granted
        self.request = request
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(granted ? .green : .orange)
                Text(name)
                Spacer()
                Text(granted ? "Granted" : "Not granted")
                    .font(.caption)
                    .foregroundStyle(granted ? .green : .orange)
            }
            if !granted {
                Button("Grant Access", action: request)
                    .controlSize(.small)
            }
        }
    }
}

extension View {
    /// The rounded, faintly filled panel a step's content sits on.
    public func onboardingCard(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
    }

    /// A choice's fill, in the accent once it is picked.
    public func onboardingChoice(selected: Bool) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.09) : Color.primary.opacity(0.035))
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// A white symbol on a tile of the dark gradient.
private struct OnboardingTile: View {
    let icon: String
    let size: CGFloat
    let corner: CGFloat
    let symbol: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(Theme.spaceGradient)
                .frame(width: size, height: size)
            Image(systemName: icon)
                .font(.system(size: symbol, weight: .semibold))
                .foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Shared header

private struct StepHeader: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            OnboardingTile(icon: icon, size: 56, corner: 14, symbol: 24)
            Text(title)
                .font(.system(size: 19, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 48)
        }
        .padding(.top, 30)
    }
}
#endif

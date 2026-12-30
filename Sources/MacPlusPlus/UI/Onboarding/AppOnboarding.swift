import AppKit
import SwiftUI

/// mac++'s own onboarding steps before the tools' lessons: what mac++ is, and the one permission
/// two of them need.
final class WelcomeOnboarding: OnboardingPart {
    private let permissionDemand = UUID()

    var steps: [OnboardingStep] {
        [
            OnboardingStep(title: "Welcome to mac++", subtitle: "Three tools for your Mac, behind one icon in the menu bar.",
                           symbol: "hand.wave.fill", hasBanner: true) {
                AnyView(WelcomeStep())
            },
            OnboardingStep(title: "Permissions",
                           subtitle: "mac++ needs one, for MacsPane and MacsBored.",
                           symbol: "key.horizontal.fill") {
                AnyView(AccessStep())
            },
        ]
    }

    /// The grant is read quickly only while its step shows.
    func didShow(step: Int?) {
        Permissions.shared.setActivePermissionSurface(permissionDemand, visible: step == 1)
    }

    func finish() {}
    func close() { didShow(step: nil) }
}

/// The last step, after every tool's lessons: where mac++ lives, and Open at login.
final class MenuBarOnboarding: OnboardingPart {
    var steps: [OnboardingStep] {
        [
            OnboardingStep(title: "You're all set", subtitle: "Your tools are ready in your menu bar.",
                           symbol: "menubar.arrow.up.rectangle", hasBanner: true) {
                AnyView(DoneStep())
            },
        ]
    }

    func didShow(step: Int?) {}
    func finish() {}
    func close() {}
}

// MARK: - Steps

/// What mac++ is: its mark on the banner, then a line for each tool and how the menu works.
private struct WelcomeStep: View {
    var body: some View {
        VStack(spacing: 0) {
            OnboardingBanner(markWidth: 100, title: "mac++",
                             line: "Three tools for your Mac, behind one icon in the menu bar.", height: 220)
            VStack(alignment: .leading, spacing: 16) {
                FeatureRow(AppFeature.windows.symbol, AppFeature.windows.tool, MacsPaneHelp.tagline)
                FeatureRow(AppFeature.actions.symbol, AppFeature.actions.tool, MacsBoredHelp.tagline)
                FeatureRow(AppFeature.network.symbol, AppFeature.network.tool, NetworkLimiterHelp.tagline)
                FeatureRow("menubar.rectangle", "One icon, one menu",
                           "Click mac++'s apple in the menu bar. Each tool has a page of the menu: switch between them at its top, or with ⌘1, ⌘2 and ⌘3.")
                FeatureRow("graduationcap.fill", "A lesson for each tool",
                           "Next, see what each one does. Nothing changes on your Mac until you choose it.")
            }
            .padding(24)
        }
    }
}

private struct AccessStep: View {
    @ObservedObject private var permissions = Permissions.shared
    /// Grant Access was clicked, so System Settings is open at the list.
    @State private var asked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("What moving windows and seeing keys need")
                    .font(.headline)
                VStack(alignment: .leading, spacing: 8) {
                    PermissionRow(name: "Accessibility", granted: permissions.accessibility) {
                        asked = true
                        permissions.requestAccessibility()
                    }
                    Text("MacsPane moves other apps' windows through it, and MacsBored sees keys before macOS acts on them. mac++ reads nothing else.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Used by: MacsPane, MacsBored")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .onboardingCard()

            HStack(alignment: .top, spacing: 18) {
                LessonStep(title: "Click Grant Access", detail: "System Settings opens at the Accessibility list.",
                           done: asked || permissions.accessibility)
                LessonStep(title: "Switch mac++ on",
                           detail: "If it isn't in the list, drag it in from the box under the window.",
                           done: permissions.accessibility)
                LessonStep(title: "Come back here",
                           detail: "This step notices as soon as it's on.", done: permissions.accessibility)
            }
            .onboardingCard()

            Text(permissions.accessibility
                    ? "All set: MacsPane can move your windows and MacsBored can see your keys."
                    : "Until it's on, dragging a window to the notch does nothing and macOS keeps every shortcut. You can grant it later from the menu.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
    }
}

private struct DoneStep: View {
    var body: some View {
        VStack(spacing: 0) {
            OnboardingBanner(markWidth: 130, title: "You're all set",
                             line: "Your tools are ready in your menu bar.", height: 300)

            VStack(spacing: 10) {
                Image(systemName: "menubar.arrow.up.rectangle")
                    .font(.system(size: 26))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Click mac++'s apple, up by the clock, for everything your tools do. Settings and Help are in the same menu.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 60)
                Button("Show Me") { appDelegate()?.openPanel() }
                    .help("Open the menu under the apple")
            }
            .padding(.top, 36)

            LaunchAtLoginRow(caption: "So your tools are ready whenever you are.", controlSize: .small)
            .onboardingCard(padding: 12)
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 20)
        }
    }
}

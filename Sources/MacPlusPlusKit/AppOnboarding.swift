#if canImport(AppKit)
import AppKit
import ApplicationServices
import SwiftUI
import MacsShared

/// Whether mac++ has Accessibility (one grant covers both tools), read again once a second while
/// something shows it.
final class AccessWatch: ObservableObject {
    @Published private(set) var granted = AXIsProcessTrusted()
    /// Grant Access was clicked, so System Settings is open at the list.
    @Published var asked = false
    private var timer: Timer?

    func start() {
        guard timer == nil else { return }
        granted = AXIsProcessTrusted()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = AXIsProcessTrusted()
            if now != self.granted { self.granted = now }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}

/// mac++'s own onboarding steps before the tools' lessons: what mac++ is, and the one permission
/// both tools need.
final class WelcomeOnboarding: OnboardingPart {
    private let access = AccessWatch()
    private let tools: [MenuTab]
    private let requestAccess: () -> Void

    init(tools: [MenuTab], requestAccess: @escaping () -> Void) {
        self.tools = tools
        self.requestAccess = requestAccess
    }

    var steps: [OnboardingStep] {
        [
            OnboardingStep(title: "Welcome to mac++", subtitle: "Two tools for your Mac, behind one icon in the menu bar.",
                           symbol: "hand.wave.fill", hasBanner: true) { [tools] in
                AnyView(WelcomeStep(tools: tools))
            },
            OnboardingStep(title: "Permissions",
                           subtitle: "mac++ needs one, for both tools.",
                           symbol: "key.horizontal.fill") { [access, requestAccess] in
                AnyView(AccessStep(access: access, request: requestAccess))
            },
        ]
    }

    /// The grant is read once a second only while its step shows.
    func didShow(step: Int?) {
        if step == 1 { access.start() } else { access.stop() }
    }

    func finish() {}
    func close() { access.stop() }
}

/// The last step, after every tool's lessons: where mac++ lives, and Open at login.
final class MenuBarOnboarding: OnboardingPart {
    private let showMenu: () -> Void
    private let setOpenAtLogin: (Bool) -> Void

    init(showMenu: @escaping () -> Void, setOpenAtLogin: @escaping (Bool) -> Void) {
        self.showMenu = showMenu
        self.setOpenAtLogin = setOpenAtLogin
    }

    var steps: [OnboardingStep] {
        [
            OnboardingStep(title: "You're all set", subtitle: "Both tools are ready in your menu bar.",
                           symbol: "menubar.arrow.up.rectangle", hasBanner: true) { [showMenu, setOpenAtLogin] in
                AnyView(DoneStep(showMenu: showMenu, setOpenAtLogin: setOpenAtLogin))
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
    let tools: [MenuTab]

    var body: some View {
        VStack(spacing: 0) {
            OnboardingBanner(markWidth: 100, title: "mac++",
                             line: "Two tools for your Mac, behind one icon in the menu bar.", height: 220)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(tools, id: \.help.name) { FeatureRow($0.symbol, $0.help.name, $0.help.tagline) }
                FeatureRow("menubar.rectangle", "One icon, one menu",
                           "Click mac++'s apple in the menu bar. Each tool has a page of the menu: switch between them at its top, or with ⌘1 and ⌘2.")
                FeatureRow("graduationcap.fill", "A lesson for each tool",
                           "Next, try each tool on samples. Nothing changes on your Mac until you choose it.")
            }
            .padding(24)
        }
    }
}

private struct AccessStep: View {
    @ObservedObject var access: AccessWatch
    let request: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("What both tools need")
                    .font(.headline)
                VStack(alignment: .leading, spacing: 8) {
                    PermissionRow(name: "Accessibility", granted: access.granted) {
                        access.asked = true
                        request()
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
                           done: access.asked || access.granted)
                LessonStep(title: "Switch mac++ on",
                           detail: "If it isn't in the list, drag it in from the box under the window.",
                           done: access.granted)
                LessonStep(title: "Come back here",
                           detail: "This step notices as soon as it's on.", done: access.granted)
            }
            .onboardingCard()

            Text(access.granted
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
    let showMenu: () -> Void
    let setOpenAtLogin: (Bool) -> Void
    @State private var openAtLogin = LoginItem.isEnabled

    var body: some View {
        VStack(spacing: 0) {
            OnboardingBanner(markWidth: 130, title: "You're all set",
                             line: "Both tools are ready in your menu bar.", height: 300)

            VStack(spacing: 10) {
                Image(systemName: "menubar.arrow.up.rectangle")
                    .font(.system(size: 26))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Click mac++'s apple, up by the clock, for everything both tools do. Settings and Help are in the same menu.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 60)
                Button("Show Me", action: showMenu)
                    .help("Open the menu under the apple")
            }
            .padding(.top, 36)

            SettingsRow(symbol: "power", title: "Open at login", caption: "So both tools are ready whenever you are.") {
                Toggle("Open mac++ at login", isOn: Binding(get: { openAtLogin }, set: { on in
                    setOpenAtLogin(on)
                    openAtLogin = LoginItem.isEnabled
                }))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            .onboardingCard(padding: 12)
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 20)
        }
    }
}
#endif

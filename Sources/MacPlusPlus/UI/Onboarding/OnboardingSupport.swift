import AppKit
import SwiftUI

/// One step of the onboarding window: its heading, and what it draws under it.
struct OnboardingStep {
    let title: String
    let subtitle: String
    let symbol: String
    /// The step draws its own `OnboardingBanner` from edge to edge, in place of the heading.
    let hasBanner: Bool
    let content: () -> AnyView

    init(title: String, subtitle: String, symbol: String, hasBanner: Bool = false,
                content: @escaping () -> AnyView) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.hasBanner = hasBanner
        self.content = content
    }
}

/// A run of onboarding steps that belong together: mac++'s own (welcome, Accessibility, the menu bar)
/// or one tool's lessons.
protocol OnboardingPart: AnyObject {
    var steps: [OnboardingStep] { get }
    /// Which of this part's steps is showing now, or nil when none is (a lesson can stop listening).
    func didShow(step: Int?)
    /// The last step's button was clicked: keep what was chosen and remember onboarding is done.
    func finish()
    /// The window is going, finished or not: stop listening, and don't open onboarding at launch again.
    func close()
}

/// The onboarding window's state: every part's steps, one after another, and which is showing.
final class OnboardingModel: ObservableObject {
    let parts: [OnboardingPart]
    @Published var current = 0 {
        didSet { if current != oldValue { announce() } }
    }
    /// Closes the window (the last step's button).
    var onDone: () -> Void = {}

    init(parts: [OnboardingPart], startAt part: Int = 0) {
        self.parts = parts
        current = Self.firstStep(of: part, in: parts)
        announce()
    }

    /// The whole app's onboarding: mac++'s welcome and Accessibility, each tool's lessons in the order of
    /// `AppFeature`, then the menu bar.
    @MainActor static func appParts() -> [OnboardingPart] {
        [WelcomeOnboarding(), MacsPaneOnboarding(app: .shared), MacsBoredOnboarding(model: .shared),
         NetworkLimiterOnboarding(), MenuBarOnboarding()]
    }

    /// Goes to the first step of the part at `part`.
    func start(at part: Int) {
        current = Self.firstStep(of: part, in: parts)
    }

    private static func firstStep(of part: Int, in parts: [OnboardingPart]) -> Int {
        parts.prefix(part).reduce(0) { $0 + $1.steps.count }
    }

    /// Every step, with the part it belongs to and its place in that part.
    var flat: [(part: Int, index: Int, step: OnboardingStep)] {
        parts.enumerated().flatMap { p, part in part.steps.enumerated().map { (p, $0.offset, $0.element) } }
    }

    var isLast: Bool { current == flat.count - 1 }

    func finish() {
        parts.forEach { $0.finish() }
        onDone()
    }

    func close() {
        parts.forEach { $0.didShow(step: nil) }
        parts.forEach { $0.close() }
    }

    private func announce() {
        let steps = flat
        guard steps.indices.contains(current) else { return }
        let showing = steps[current]
        for (p, part) in parts.enumerated() {
            part.didShow(step: p == showing.part ? showing.index : nil)
        }
    }
}

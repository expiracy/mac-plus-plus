#if canImport(AppKit)
import AppKit
import SwiftUI

/// One step of the onboarding window: its heading, and what it draws under it.
public struct OnboardingStep {
    public let title: String
    public let subtitle: String
    public let symbol: String
    /// The step draws its own `OnboardingBanner` from edge to edge, in place of the heading.
    public let hasBanner: Bool
    public let content: () -> AnyView

    public init(title: String, subtitle: String, symbol: String, hasBanner: Bool = false,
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
public protocol OnboardingPart: AnyObject {
    var steps: [OnboardingStep] { get }
    /// Which of this part's steps is showing now, or nil when none is (a lesson can stop listening).
    func didShow(step: Int?)
    /// The last step's button was clicked: keep what was chosen and remember onboarding is done.
    func finish()
    /// The window is going, finished or not: stop listening, and don't open onboarding at launch again.
    func close()
}

/// The onboarding window's state: every part's steps, one after another, and which is showing.
public final class OnboardingModel: ObservableObject {
    public let parts: [OnboardingPart]
    @Published public var current = 0 {
        didSet { if current != oldValue { announce() } }
    }
    /// Closes the window (the last step's button).
    var onDone: () -> Void = {}

    public init(parts: [OnboardingPart], startAt part: Int = 0) {
        self.parts = parts
        current = parts.prefix(part).reduce(0) { $0 + $1.steps.count }
        announce()
    }

    /// Every step, with the part it belongs to and its place in that part.
    var flat: [(part: Int, index: Int, step: OnboardingStep)] {
        parts.enumerated().flatMap { p, part in part.steps.enumerated().map { (p, $0.offset, $0.element) } }
    }

    var isLast: Bool { current == flat.count - 1 }

    public func finish() {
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

/// Opens the onboarding window, one at a time. Closing it, finished or not, counts as done, so it
/// doesn't open at launch again; Settings and each tool's Help bring it back.
public final class OnboardingController {
    private let window = AppWindowController()
    private var model: OnboardingModel?
    /// The window closed, finished or not.
    public var onClose: () -> Void = {}

    public init() {
        window.onClose = { [weak self] in
            self?.model?.close()
            self?.model = nil
            self?.onClose()
        }
    }

    public var isShown: Bool { window.isShown }

    /// Show the onboarding made of `parts`, at the first step of the part at `part`.
    public func show(parts: [OnboardingPart], startAt part: Int = 0) {
        if let model, window.isShown {
            model.current = model.parts.prefix(part).reduce(0) { $0 + $1.steps.count }
            window.front()
            return
        }
        let model = OnboardingModel(parts: parts, startAt: part)
        model.onDone = { [weak self] in self?.window.close() }
        self.model = model
        window.show(title: "mac++ onboarding", size: OnboardingView.size, showsInDock: true) {
            OnboardingView(model: model)
        }
    }

    public func close() { window.close() }
}
#endif

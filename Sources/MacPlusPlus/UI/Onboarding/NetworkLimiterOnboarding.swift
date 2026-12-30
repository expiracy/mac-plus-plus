import SwiftUI

/// Network Limiter's part of mac++'s onboarding: what it does and where to set it up. Nothing is
/// installed or limited from here.
final class NetworkLimiterOnboarding: OnboardingPart {
    var steps: [OnboardingStep] {
        [
            OnboardingStep(title: "Meet Network Limiter", subtitle: "A speed limit for the networks you choose.",
                           symbol: AppFeature.network.symbol) {
                AnyView(VStack(alignment: .leading, spacing: 16) {
                    FeatureRow("wifi", "Give a network a limit",
                               "Join it, then click + Add on Network's page of the menu, and type the fastest it may download and upload.")
                    FeatureRow("arrow.triangle.2.circlepath", "It goes on and off by itself",
                               "The limit goes on when you join that network and comes off when you leave it.")
                    FeatureRow("globe", "Or limit every network",
                               "One limit for them all. Networks you've listed keep their own.")
                    FeatureRow("gearshape.2", "It needs a helper, installed once",
                               "The first time you switch it on, macOS asks for your password. The limits then hold even while mac++ is closed.")
                }
                .onboardingCard())
            },
        ]
    }

    func didShow(step: Int?) {}
    func finish() {}
    func close() {}
}

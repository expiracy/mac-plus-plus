import SwiftUI

/// Help: mac++'s, or a tool's.
struct HelpSettings: View {
    @State private var tool: AppFeature?

    var body: some View {
        SettingsPageLayout("Help") {
            Picker("Help for", selection: $tool) {
                Text(AppInfo.name).tag(AppFeature?.none)
                ForEach(AppFeature.allCases) { Text($0.title).tag(AppFeature?.some($0)) }
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            HelpPane(content: content, replayTitle: replayTitle) { appDelegate()?.showOnboarding(at: tool) }
        }
    }

    private var content: HelpContent {
        switch tool {
        case nil: AppHelp.content
        case .windows: MacsPaneHelp.content { MacsPaneService.shared.revealConfigFile() }
        case .actions: MacsBoredHelp.content { MacsBoredService.shared.revealConfigFile() }
        case .network: NetworkLimiterHelp.content
        }
    }

    private var replayTitle: String {
        tool.map { "Play the \($0.title) lessons again" } ?? "Play the onboarding again"
    }
}

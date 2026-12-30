#if canImport(AppKit)
import AppKit
import SwiftUI
import MacsBoredCore
import MacsShared

/// MacsBored's settings, a page of the Settings window: Caps Lock as Hyper, the keys that pause
/// passthrough, and the settings file. MacsBored's own switch stays on its page of the menu, beside
/// its name.
struct MacsBoredSettingsView: View {
    @ObservedObject var model: MacsBoredModel

    var body: some View {
        SettingsPageLayout("Actions") {
            SettingsCard(title: "Keyboard") {
                SettingsRow(symbol: "capslock", title: "Caps Lock as Hyper", caption: hyperNote) {
                    Toggle("Caps Lock as Hyper", isOn: Binding(get: { model.config.hyperKeyEnabled },
                                                               set: { model.setHyperKey($0) }))
                        .toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(symbol: "pause.circle", title: "Pause passthrough",
                            caption: "Gives macOS its shortcuts back in the passthrough app in front, until you switch apps. To change the keys, edit pauseKeys in the settings file.") {
                    Text(model.config.pauseKeys?.displayName ?? "None").foregroundStyle(.secondary)
                }
            }
            SettingsCard(title: "Settings file") {
                SettingsRow(symbol: "doc.text", title: "config.json",
                            caption: "Passthrough apps and triggers are kept here. MacsBored picks up a change as soon as it's saved.") {
                    Button("Show in Finder") { model.revealConfigFile() }
                    Button("Open") { model.openConfigFile() }
                }
            }
        }
    }

    private var hyperNote: String {
        model.config.hyperKeyEnabled && model.hyperBlocked
            ? "Another tool already remaps keys, so Caps Lock stays as it is."
            : "Caps Lock holds ⌃⌥⇧⌘, a combination no app uses, for triggers of your own."
    }
}

extension MacsBoredModel {
    /// MacsBored's page of the Settings window.
    var settingsPage: ToolSettings {
        ToolSettings(keywords: ["Caps Lock as Hyper", "Pause passthrough", "Settings file"],
                     content: AnyView(MacsBoredSettingsView(model: self)))
    }
}
#endif

#if canImport(AppKit)
import AppKit
import SwiftUI
import MacsPaneCore
import MacsShared

/// MacsPane's settings, a page of the Settings window: how long a dragged window rests on the notch
/// before the picker opens, and the settings file. Snapping's own switch stays on MacsPane's page of
/// the menu, beside its name.
struct MacsPaneSettingsView: View {
    @ObservedObject var model: MacsPaneModel

    var body: some View {
        SettingsPageLayout("Windows") {
            SettingsCard(title: "Dragging to the notch") {
                SettingsChoiceRow(symbol: "timer", title: "Hold for",
                                  caption: "How long a window dragged by its title bar rests on the notch before your layouts open.",
                                  selection: Binding(get: { model.config.dwellChoiceIndex },
                                                     set: { model.setDwell(MacsPaneConfig.dwellChoices[$0]) })) {
                    ForEach(MacsPaneConfig.dwellChoices.indices, id: \.self) {
                        Text(MacsPaneMenu.seconds(MacsPaneConfig.dwellChoices[$0])).tag($0)
                    }
                }
            }
            SettingsCard(title: "Settings file") {
                SettingsRow(symbol: "doc.text", title: "config.json",
                            caption: "Presets, layouts and shortcuts are kept here. MacsPane picks up a change as soon as it's saved.") {
                    Button("Show in Finder") { model.revealConfigFile() }
                    Button("Open") { model.openConfigFile() }
                }
            }
        }
    }
}

extension MacsPaneModel {
    /// MacsPane's page of the Settings window.
    var settingsPage: ToolSettings {
        ToolSettings(keywords: ["Hold for", "Settings file"], content: AnyView(MacsPaneSettingsView(model: self)))
    }
}
#endif

import SwiftUI

/// Network Limiter's page of the Settings window: its helper. The limits themselves are on its page of
/// the menu.
struct NetworkLimiterSettingsView: View {
    @ObservedObject var model: NetworkLimiterService
    @State private var wifiAccess = WiFiNames.shared.access

    var body: some View {
        SettingsPageLayout(AppFeature.network.title) {
            SettingsCard(title: "Helper", note: model.failure) {
                SettingsRow(symbol: "gearshape.2", title: state,
                            caption: "Sets the speed limits, which macOS leaves to administrators. It keeps them while mac++ is closed and from the moment your Mac starts. Remove it before deleting mac++.") {
                    if model.isChangingHelper { ProgressView().controlSize(.small) }
                    if model.helper != .missing {
                        Button("Remove") { model.removeHelper() }.disabled(model.isChangingHelper)
                    }
                    if let install {
                        Button(install) { model.installHelper() }.disabled(model.isChangingHelper)
                    }
                }
            }
            SettingsCard(title: "Limits") {
                SettingsRow(symbol: "network", title: "Rules",
                            caption: "Which networks are limited, and how fast each may go, are on Network's page of the menu.") {
                    Button("Show") { appDelegate()?.openPanel(on: .network) }
                }
                SettingsRow(symbol: "wifi", title: "Wi-Fi names",
                            caption: "Lists each network under its Wi-Fi name, which macOS gives only to apps allowed to use Location. mac++ never reads where you are.") {
                    switch wifiAccess {
                    case .notAsked: Button("Allow") { WiFiNames.shared.allow() }
                    case .refused: Button("Open System Settings") { WiFiNames.shared.allow() }
                    case .allowed: Text("Allowed").foregroundStyle(.secondary)
                    }
                }
            }
        }
        .onAppear { model.refresh() }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            model.refresh()
            wifiAccess = WiFiNames.shared.access
        }
    }

    private var state: String {
        switch model.helper {
        case .missing: "Not installed"
        case .stopped: "Not running"
        case .outdated: "From another version of mac++"
        case .running: "Installed and running"
        }
    }

    private var install: String? {
        switch model.helper {
        case .missing: "Install"
        case .stopped: "Reinstall"
        case .outdated: "Update"
        case .running: nil
        }
    }
}

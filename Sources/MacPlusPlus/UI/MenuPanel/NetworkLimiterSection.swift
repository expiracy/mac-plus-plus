import SwiftUI

/// Network Limiter's page of mac++'s dropdown. The switch at the top is all of it; beside it,
/// what is limited now. Then whether listed networks or every network are limited, and the list of
/// networks, each with its limit, a pencil, a bin and its switch; + Add takes the network the Mac is on.
@MainActor
enum NetworkLimiterMenu {
    static let brand = MenuPageBrand(name: AppFeature.network.tool, logo: HelpContent.symbolMark(AppFeature.network.symbol),
                                     symbol: AppFeature.network.symbol, feature: AppFeature.network.title)

    /// The name of the page it opens over itself: a limit's editor.
    static let editorPage = "network-limit"

    static func makeTab() -> MenuPageTab {
        let service = NetworkLimiterService.shared
        let page = MenuPageModel(brand: brand) { [weak service] in
            MainActor.assumeIsolated {
                service?.refresh()
                return service.map(content) ?? MenuPageContent()
            }
        }
        return MenuPageTab(feature: .network, model: page, help: NetworkLimiterHelp.content) { [weak service] name in
            MainActor.assumeIsolated {
                guard let service, name == editorPage else { return nil }
                return editor(NetworkLimitDraft(adding: service.currentRouter), service)
            }
        }
    }

    static func editor(_ draft: NetworkLimitDraft, _ model: NetworkLimiterService) -> MenuPanelSubpage {
        MenuPanelSubpage(title: draft.title, content: AnyView(NetworkLimitEditor(draft: draft)),
                         bar: AnyView(NetworkLimitEditorBar(draft: draft) { $0.save(to: model) }))
    }

    private static func edit(_ draft: NetworkLimitDraft, _ model: NetworkLimiterService) {
        MenuPanelFocus.shared.open(editorPage, editor(draft, model))
    }

    static func content(_ model: NetworkLimiterService) -> MenuPageContent {
        var content = MenuPageContent()
        content.primary = .toggle("Limit network speed", symbol: AppFeature.network.symbol, isOn: model.config.isEnabled,
                                  primary: true) { [weak model] in
            guard let model else { return }
            model.setEnabled(!model.config.isEnabled)
        }
        content.liveFact = statusLine(model)
        content.warnings = warnings(model)
        content.groups = [networks(model)]
        content.toggles = scope(model)
        return content
    }

    /// The network in use and its limit: "Home · ↓ 5  ↑ 5 Mbps".
    static func statusLine(_ model: NetworkLimiterService) -> String {
        guard model.config.isEnabled else { return "Every network runs at full speed" }
        guard case .running = model.helper else { return "Not limiting yet" }
        guard !model.networks.isEmpty else { return "Not connected to a network" }
        let name = model.config.network(behind: model.currentRouter)?.name ?? "This network"
        return "\(name) · \(model.appliedNow?.label ?? "no limit")"
    }

    // MARK: - Warnings

    private static func warnings(_ model: NetworkLimiterService) -> [MenuEntry] {
        var warnings: [MenuEntry] = []
        if let failure = model.failure { warnings.append(.warning(failure)) }
        guard model.config.isEnabled, !model.isChangingHelper else { return warnings }
        let install: () -> Void = { [weak model] in model?.installHelper() }
        switch model.helper {
        case .missing: warnings.append(.warning("Limits need a helper, installed once", actionTitle: "Install", action: install))
        case .outdated: warnings.append(.warning("The helper is from another version of mac++", actionTitle: "Update", action: install))
        case .stopped: warnings.append(.warning("The helper isn't running", actionTitle: "Reinstall", action: install))
        case let .running(status): if let problem = status.problem { warnings.append(.warning(problem)) }
        }
        return warnings
    }

    // MARK: - Lists

    private static func scope(_ model: NetworkLimiterService) -> [MenuEntry] {
        let scopes = NetworkLimiterConfig.Scope.allCases
        var rows = [MenuEntry.choice("Limit", symbol: "network", options: ["Networks listed", "All networks"],
                                     selected: scopes.firstIndex(of: model.config.scope) ?? 0) { [weak model] in
            model?.setScope(scopes[$0])
        }]
        if model.config.scope == .all {
            let edit: () -> Void = { [weak model] in
                guard let model else { return }
                MainActor.assumeIsolated { Self.edit(NetworkLimitDraft(allNetworks: model.config.allNetworks), model) }
            }
            var row = MenuEntry.command("Every other network", symbol: "globe", keepsOpen: true,
                                        secondary: ("pencil", "Edit", edit), action: edit)
            row.trailing = model.config.allNetworks.label
            row.trailingLabel = "Limit"
            rows.append(row)
        }
        return rows
    }

    private static func networks(_ model: NetworkLimiterService) -> MenuGroup {
        let rows = model.config.networks.map { network in
            var row = MenuEntry.toggle(network.name, symbol: "wifi",
                                       isOn: network.isEnabled, key: "network-\(network.id)",
                                       secondary: ("pencil", "Edit", { [weak model] in
                                           guard let model else { return }
                                           MainActor.assumeIsolated { edit(NetworkLimitDraft(editing: network), model) }
                                       }),
                                       trash: ("Delete \(network.name)", { [weak model] in model?.delete(network.id) })) {
                [weak model] in model?.toggle(network.id)
            }
            row.keepsOpen = true   // its pencil opens another page of the dropdown
            row.trailing = network.limit.label
            row.trailingLabel = "Limit"
            return row
        }
        // The network the Mac is on, or its limit to change if it's listed already.
        let add = MenuEntry.command("Add this network", symbol: "plus", key: "network-new", keepsOpen: true) { [weak model] in
            guard let model else { return }
            MainActor.assumeIsolated {
                let listed = model.config.network(behind: model.currentRouter)
                edit(listed.map(NetworkLimitDraft.init(editing:)) ?? NetworkLimitDraft(adding: model.currentRouter), model)
            }
        }
        return MenuGroup(title: "Networks", rows: rows, add: add,
                         empty: "None yet. Join a network, then click Add to give it a limit.")
    }
}

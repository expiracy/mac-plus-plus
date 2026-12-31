import SwiftUI

/// Network Limiter's page of mac++'s dropdown. The switch at the top is all of it; beside it, what is
/// limited now. Then the rules, each for one network or for every one, with its limit, a pencil, a bin
/// and its switch; the one in force is marked. The + makes one for the network the Mac is on, or for all.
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
                return editor(NetworkLimitDraft(adding: service.currentRouter, wifiName: service.wifiName), service)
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

    private static func draft(editing rule: LimitRule, _ model: NetworkLimiterService) -> NetworkLimitDraft {
        let isHere = rule.router != nil && rule.router == model.currentRouter
        return NetworkLimitDraft(editing: rule, wifiName: isHere ? model.wifiName : nil)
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
        content.groups = [rules(model)]
        return content
    }

    /// The network in use and its limit: "Home · ↓ 5  ↑ 5 Mbps".
    static func statusLine(_ model: NetworkLimiterService) -> String {
        guard model.config.isEnabled else { return "Every network runs at full speed" }
        guard case .running = model.helper else { return "Not limiting yet" }
        guard !model.networks.isEmpty else { return "Not connected to a network" }
        let named = model.config.rules.last { $0.router != nil && $0.router == model.currentRouter }
        let name = named?.name ?? model.wifiName ?? "This network"
        return "\(name) · \(model.appliedNow?.label ?? "no limit")"
    }

    // MARK: - Warnings

    private static func warnings(_ model: NetworkLimiterService) -> [MenuEntry] {
        var warnings: [MenuEntry] = []
        if let failure = model.failure { warnings.append(.warning(failure)) }
        if model.canAskForWiFiName {
            warnings.append(.warning("Wi-Fi names need Location", actionTitle: "Allow") { WiFiNames.shared.allow() })
        }
        guard model.config.isEnabled, !model.isChangingHelper else { return warnings }
        let install: () -> Void = { [weak model] in model?.installHelper() }
        switch model.helper {
        case .missing: warnings.append(.warning("Limits need a helper, installed once", actionTitle: "Install", action: install))
        case .outdated: warnings.append(.warning("The helper needs an update", actionTitle: "Update", action: install))
        case .stopped: warnings.append(.warning("The helper isn't running", actionTitle: "Reinstall", action: install))
        case let .running(status): if let problem = status.problem { warnings.append(.warning(problem)) }
        }
        return warnings
    }

    // MARK: - The rules

    private static func rules(_ model: NetworkLimiterService) -> MenuGroup {
        let active = model.activeRule?.id
        let rows = model.config.rules.map { rule in
            var row = MenuEntry.toggle(rule.name, symbol: rule.router == nil ? "globe" : "wifi",
                                       isOn: rule.isEnabled, key: "rule-\(rule.id)",
                                       secondary: ("pencil", "Edit", { [weak model] in
                                           guard let model else { return }
                                           MainActor.assumeIsolated { edit(draft(editing: rule, model), model) }
                                       }),
                                       trash: ("Delete \(rule.name)", { [weak model] in model?.delete(rule.id) })) {
                [weak model] in model?.toggle(rule.id)
            }
            row.keepsOpen = true   // its pencil opens another page of the dropdown
            row.trailing = rule.limit.label
            row.trailingLabel = "Limit"
            row.isActive = rule.id == active
            return row
        }
        let add = MenuEntry.submenu("Add a rule", symbol: "plus", key: "rule-new", items: [
            .command("This network", symbol: "wifi", key: "rule-new-network", keepsOpen: true) { [weak model] in
                guard let model else { return }
                MainActor.assumeIsolated {
                    edit(NetworkLimitDraft(adding: model.currentRouter, wifiName: model.wifiName), model)
                }
            },
            .command(LimitRule.allNetworks, symbol: "globe", key: "rule-new-all", keepsOpen: true) { [weak model] in
                guard let model else { return }
                MainActor.assumeIsolated { edit(NetworkLimitDraft(), model) }
            },
        ])
        return MenuGroup(title: "Rules", rows: rows, add: add,
                         empty: "None yet. Click Add to limit this network, or all of them.")
    }
}

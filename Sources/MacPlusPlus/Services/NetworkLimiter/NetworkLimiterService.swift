import Foundation

/// Network Limiter: caps how fast the Mac downloads and uploads, on the networks chosen or on every one.
/// This is the app's half: the settings, which network the Mac is on, and the helper's state. The helper
/// (`NetworkLimiterHelper`) does the limiting. Main thread only.
final class NetworkLimiterService: ObservableObject {
    static let shared = NetworkLimiterService(url: configURL)

    enum HelperState: Equatable {
        case missing, stopped, outdated
        case running(NetworkLimiterStatus)
    }

    static var configURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NetworkLimiter/config.json")
    }

    @Published private(set) var config: NetworkLimiterConfig
    /// The networks the Mac is on, the one in use first.
    @Published private(set) var networks: [ActiveNetwork] = []
    /// The Wi-Fi name of the network in use: nil on a cable, or without Location.
    @Published private(set) var wifiName: String?
    /// The network in use is Wi-Fi, and macOS hasn't been asked for its name yet.
    @Published private(set) var canAskForWiFiName = false
    @Published private(set) var helper = HelperState.missing
    /// The helper is being installed or removed: the password is asked for.
    @Published private(set) var isChangingHelper = false
    /// Why the last change didn't take.
    @Published private(set) var failure: String?

    private let url: URL

    init(url: URL) {
        self.url = url
        config = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(NetworkLimiterConfig.self, from: $0) }
            ?? NetworkLimiterConfig()
    }

    /// Reads what can change without the app: the network and the helper.
    func refresh() {
        let networks = NetworkReader.current()
        let interface = networks.first?.interface
        let wifiName = interface.flatMap(WiFiNames.shared.name(on:))
        // Only once both have been read twice alike: as the Mac changes network, one can change before the other.
        if networks == self.networks, wifiName == self.wifiName, let wifiName, let router = currentRouter {
            update { $0.rename(behind: router, to: wifiName) }
        }
        if networks != self.networks { self.networks = networks }
        if wifiName != self.wifiName { self.wifiName = wifiName }
        let canAsk = WiFiNames.shared.access == .notAsked && interface.map(WiFiNames.shared.isWiFi) == true
        if canAsk != canAskForWiFiName { canAskForWiFiName = canAsk }
        let helper = Self.readHelper()
        if helper != self.helper { self.helper = helper }
    }

    private static func readHelper() -> HelperState {
        guard FileManager.default.fileExists(atPath: NetworkLimiterInstaller.plistPath) else { return .missing }
        guard let data = try? Data(contentsOf: NetworkLimiterHelper.statusURL),
              let status = try? JSONDecoder().decode(NetworkLimiterStatus.self, from: data),
              // Another user's process answers EPERM; one that's gone, ESRCH.
              kill(status.pid, 0) == 0 || errno == EPERM else { return .stopped }
        return status.version == NetworkLimiterHelper.version ? .running(status) : .outdated
    }

    // MARK: - What the page shows

    /// The router of the network in use, once it is known.
    var currentRouter: NetworkRouter? { networks.first?.router }

    /// What is limited now, on the network in use.
    var appliedNow: RateLimit? {
        guard case let .running(status) = helper, let network = networks.first else { return nil }
        return status.applied.first { $0.interface == network.interface }?.limit
    }

    /// The rule in force now, on the network in use, once the helper holds its limit.
    var activeRule: LimitRule? {
        guard case .running = helper, !networks.isEmpty, let rule = config.rule(behind: currentRouter),
              rule.limit.checked == appliedNow ?? RateLimit() else { return nil }
        return rule
    }

    // MARK: - Settings

    /// The main switch. Going on, it installs the helper if there is none that works with this mac++.
    func setEnabled(_ on: Bool) {
        update { $0.isEnabled = on }
        if on, helper == .missing || helper == .outdated { installHelper() }
    }

    /// Adds the rule, or replaces it if it is listed.
    func save(_ rule: LimitRule) {
        update { config in
            if let index = config.rules.firstIndex(where: { $0.id == rule.id }) {
                config.rules[index] = rule
            } else {
                config.rules.append(rule)
            }
        }
    }

    func toggle(_ id: UUID) {
        update { config in
            guard let index = config.rules.firstIndex(where: { $0.id == id }) else { return }
            config.rules[index].isEnabled.toggle()
        }
    }

    func delete(_ id: UUID) { update { $0.rules.removeAll { $0.id == id } } }

    /// Saves a change, which the helper picks up from the file.
    private func update(_ change: (inout NetworkLimiterConfig) -> Void) {
        var changed = config
        change(&changed)
        guard changed != config else { return }
        do {
            try write(changed)
            config = changed
            failure = nil
        } catch {
            failure = "The change couldn't be saved: \(error.localizedDescription)"
        }
    }

    private func write(_ config: NetworkLimiterConfig) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(config).write(to: url, options: .atomic)
    }

    // MARK: - The helper

    func installHelper() {
        guard let program = Bundle.main.executableURL else { return }
        try? write(config)   // the helper watches the file's folder, so it has to be there
        changeHelper { [url] in NetworkLimiterInstaller.install(program: program, settings: url) }
    }

    func removeHelper() {
        changeHelper { NetworkLimiterInstaller.remove() }
    }

    private func changeHelper(_ change: @escaping () -> NetworkLimiterInstaller.Outcome) {
        guard !isChangingHelper else { return }
        isChangingHelper = true
        failure = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = change()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isChangingHelper = false
                if case let .failed(reason) = outcome { self.failure = "The helper couldn't be changed: \(reason)" }
                self.refresh()
            }
        }
    }
}

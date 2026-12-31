import Foundation

/// How fast a network may go, each way, in megabits a second; nil is no limit that way.
struct RateLimit: Codable, Equatable, Sendable {
    var downloadMbps: Double?
    var uploadMbps: Double?

    /// What can be asked for: macOS's shaper counts whole bits in 32 bits, and slower than this nothing loads.
    static let range = 0.1...1000.0

    var isEmpty: Bool { downloadMbps == nil && uploadMbps == nil }

    /// "↓ 5  ↑ 2 Mbps", leaving out a way with no limit.
    var label: String {
        let parts = [downloadMbps.map { "↓ \($0.formatted())" }, uploadMbps.map { "↑ \($0.formatted())" }].compactMap { $0 }
        return parts.isEmpty ? "No limit" : parts.joined(separator: "  ") + " Mbps"
    }

    /// The limit with anything outside `range` left out: the helper runs as root and takes nothing on trust.
    var checked: RateLimit {
        RateLimit(downloadMbps: downloadMbps.flatMap { Self.range.contains($0) ? $0 : nil },
                  uploadMbps: uploadMbps.flatMap { Self.range.contains($0) ? $0 : nil })
    }

    /// A speed as typed: nil inside for an empty field (no limit), nil altogether for what isn't one.
    static func parse(_ typed: String) -> Double?? {
        let text = typed.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if text.isEmpty { return .some(nil) }
        guard let value = Double(text), range.contains(value) else { return nil }
        return .some(value)
    }
}

/// A network's router, which is how one is told from another: it is the same on Wi-Fi and on a cable, and
/// needs no permission to read, as a Wi-Fi name does. Both addresses count, as many routers share the
/// first and some large networks share the second.
struct NetworkRouter: Codable, Hashable, Sendable {
    let address: String
    let hardwareAddress: String

    init(address: String, hardwareAddress: String) {
        self.address = address
        self.hardwareAddress = hardwareAddress.lowercased()
    }
}

/// A limit, and where it applies: on one network, or on every one.
struct LimitRule: Codable, Equatable, Identifiable, Sendable {
    static let allNetworks = "All networks"

    var id = UUID()
    var name: String
    /// The network's router; nil is every network.
    var router: NetworkRouter?
    var limit: RateLimit
    var isEnabled = true
    /// The name was typed, so it stays; otherwise it is the network's Wi-Fi name once that is known.
    var isNamedByHand: Bool?
}

/// What Network Limiter is set to do, kept as JSON where both the app (which writes it) and its helper
/// (which acts on it, whether or not the app is open) read it.
struct NetworkLimiterConfig: Codable, Equatable, Sendable {
    var isEnabled = false
    /// In the order they were added.
    var rules: [LimitRule] = []

    /// The one rule in force on the network behind `router`: of those switched on that fit it, one for
    /// that network before one for every network, and then the one added last.
    func rule(behind router: NetworkRouter?) -> LimitRule? {
        guard isEnabled else { return nil }
        let on = rules.filter(\.isEnabled)
        return on.last { $0.router != nil && $0.router == router } ?? on.last { $0.router == nil }
    }

    /// The limit on the network behind `router`. Nil when nothing is to be limited.
    func limit(behind router: NetworkRouter?) -> RateLimit? {
        guard let limit = rule(behind: router)?.limit.checked, !limit.isEmpty else { return nil }
        return limit
    }

    /// Names the rules for the network behind `router` after its Wi-Fi, unless their names were typed.
    mutating func rename(behind router: NetworkRouter, to wifiName: String) {
        for index in rules.indices where rules[index].router == router && rules[index].isNamedByHand != true {
            rules[index].name = wifiName
        }
    }
}

extension NetworkLimiterConfig {
    /// How the file was before rules: networks with limits, and one limit for every network beside them.
    private enum EarlierKeys: String, CodingKey { case networks, scope, allNetworks }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try values.decode(Bool.self, forKey: .isEnabled)
        let earlier = try decoder.container(keyedBy: EarlierKeys.self)
        guard earlier.contains(.networks) else {
            rules = try values.decode([LimitRule].self, forKey: .rules)
            return
        }
        rules = try earlier.decode([LimitRule].self, forKey: .networks)
        if try earlier.decode(String.self, forKey: .scope) == "all" {
            rules.append(LimitRule(name: LimitRule.allNetworks, limit: try earlier.decode(RateLimit.self, forKey: .allNetworks)))
        }
    }
}

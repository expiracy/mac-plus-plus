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

/// A network's router, which is how one is told from another: macOS keeps a Wi-Fi network's name from
/// apps without Location, and the router is the same on Wi-Fi and on a cable. Both addresses count, as
/// many routers share the first and some large networks share the second.
struct NetworkRouter: Codable, Hashable, Sendable {
    let address: String
    let hardwareAddress: String

    init(address: String, hardwareAddress: String) {
        self.address = address
        self.hardwareAddress = hardwareAddress.lowercased()
    }
}

/// A network with a limit of its own.
struct LimitedNetwork: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var router: NetworkRouter
    var limit: RateLimit
    var isEnabled = true
}

/// What Network Limiter is set to do, kept as JSON where both the app (which writes it) and its helper
/// (which acts on it, whether or not the app is open) read it.
struct NetworkLimiterConfig: Codable, Equatable, Sendable {
    enum Scope: String, Codable, CaseIterable, Sendable { case chosen, all }

    var isEnabled = false
    /// Which networks are limited: those listed, or every one.
    var scope = Scope.chosen
    /// The limit for a network with none of its own, while `scope` is `.all`.
    var allNetworks = RateLimit(downloadMbps: 5, uploadMbps: 5)
    var networks: [LimitedNetwork] = []

    /// The listed network behind `router`.
    func network(behind router: NetworkRouter?) -> LimitedNetwork? {
        router.flatMap { router in networks.first { $0.router == router } }
    }

    /// The limit on the network behind `router`: its own if it is listed and on, else the one for every
    /// network. Nil when nothing is to be limited.
    func limit(behind router: NetworkRouter?) -> RateLimit? {
        guard isEnabled else { return nil }
        let limit: RateLimit
        if let network = network(behind: router), network.isEnabled {
            limit = network.limit.checked
        } else if scope == .all {
            limit = allNetworks.checked
        } else {
            return nil
        }
        return limit.isEmpty ? nil : limit
    }
}

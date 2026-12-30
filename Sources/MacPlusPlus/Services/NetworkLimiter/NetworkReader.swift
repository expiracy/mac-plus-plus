import Foundation
import SystemConfiguration

/// A network the Mac is on: the interface it is reached through, and its router once that has answered.
struct ActiveNetwork: Equatable, Sendable {
    let interface: String
    var router: NetworkRouter?
}

/// The networks the Mac is on now, from what macOS publishes about its connections. Needs no permission.
enum NetworkReader {
    static let watchedKeys = ["State:/Network/Service/[^/]+/IPv4", "State:/Network/Service/[^/]+/IPv6"]

    /// Wi-Fi, Ethernet and tethering, the one in use first. A VPN is left out: what it carries goes
    /// through one of these, and would count twice.
    static func current(_ store: SCDynamicStore? = SCDynamicStoreCreate(nil, "mac++" as CFString, nil, nil)) -> [ActiveNetwork] {
        guard let store,
              let services = SCDynamicStoreCopyMultiple(store, nil, watchedKeys as CFArray) as? [String: [String: Any]]
        else { return [] }
        let global = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any]
        return networks(services: Array(services.values), primary: global?["PrimaryInterface"] as? String)
    }

    static func networks(services: [[String: Any]], primary: String?) -> [ActiveNetwork] {
        var found: [String: ActiveNetwork] = [:]
        for service in services {
            guard let interface = service["InterfaceName"] as? String, isPhysical(interface) else { continue }
            var network = found[interface] ?? ActiveNetwork(interface: interface)
            if let address = service["ARPResolvedIPAddress"] as? String,
               let hardware = service["ARPResolvedHardwareAddress"] as? String {
                network.router = NetworkRouter(address: address, hardwareAddress: hardware)
            }
            found[interface] = network
        }
        return found.values.sorted { ($0.interface != primary ? 1 : 0, $0.interface) < ($1.interface != primary ? 1 : 0, $1.interface) }
    }

    /// "en0", "en7": also what keeps anything else out of a firewall rule.
    private static func isPhysical(_ interface: String) -> Bool {
        interface.hasPrefix("en") && interface.count > 2 && interface.dropFirst(2).allSatisfy { $0.isASCII && $0.isNumber }
    }
}

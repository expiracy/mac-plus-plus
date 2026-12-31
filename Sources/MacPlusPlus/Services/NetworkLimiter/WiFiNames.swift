import AppKit
import CoreLocation
import CoreWLAN

/// The name of the Wi-Fi network the Mac is on, which macOS gives only to apps allowed to use Location.
/// Where the Mac is is never read. Main thread only.
final class WiFiNames {
    static let shared = WiFiNames()

    enum Access { case notAsked, refused, allowed }

    private let location = CLLocationManager()

    var access: Access {
        switch location.authorizationStatus {
        case .notDetermined: .notAsked
        case .authorizedAlways, .authorizedWhenInUse: .allowed
        default: .refused
        }
    }

    /// Asks for Location, or once that has been refused, which macOS asks only once, opens its list in
    /// System Settings.
    func allow() {
        switch access {
        case .notAsked:
            NSApp.activate(ignoringOtherApps: true)   // macOS asks only for the app in front
            location.requestWhenInUseAuthorization()
        case .refused: NSWorkspace.shared.open(PrivacySettings.url(for: "Privacy_LocationServices"))
        case .allowed: break
        }
    }

    func isWiFi(_ interface: String) -> Bool {
        CWWiFiClient.shared().interfaceNames()?.contains(interface) == true
    }

    /// The network `interface` is on: nil on a cable, or without Location.
    func name(on interface: String) -> String? {
        guard access == .allowed, let name = CWWiFiClient.shared().interface(withName: interface)?.ssid(),
              !name.isEmpty else { return nil }
        return name
    }
}

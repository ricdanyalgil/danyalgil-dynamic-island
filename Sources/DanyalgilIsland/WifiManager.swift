import Foundation
import CoreWLAN

/// Wi-Fi state (on/off and network name, when available).
/// Note: on recent macOS versions, the network name (SSID) may come back
/// empty without location permission — in that case we only show the
/// on/connected state.
final class WifiManager {
    private let client = CWWiFiClient.shared()

    struct Status {
        var powerOn: Bool
        var ssid: String?
    }

    func status() -> Status {
        guard let interface = client.interface() else {
            return Status(powerOn: false, ssid: nil)
        }
        return Status(powerOn: interface.powerOn(), ssid: interface.ssid())
    }

    func setPower(_ on: Bool) {
        guard let interface = client.interface() else { return }
        try? interface.setPower(on)
    }
}

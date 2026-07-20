import Foundation
import CoreWLAN

/// Estado do Wi-Fi (ligado/desligado e nome da rede, quando disponível).
/// Observação: em versões recentes do macOS, o nome da rede (SSID) pode
/// vir vazio sem a permissão de localização — nesse caso mostramos só
/// o estado ligado/conectado.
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

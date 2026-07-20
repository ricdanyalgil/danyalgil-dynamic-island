import Foundation

/// Estado do Bluetooth (ligado/desligado) via IOBluetooth, carregado
/// dinamicamente para não depender de headers privados.
final class BluetoothManager {
    private typealias GetPowerFn = @convention(c) () -> Int32
    private typealias SetPowerFn = @convention(c) (Int32) -> Void

    private var getPowerFn: GetPowerFn?
    private var setPowerFn: SetPowerFn?

    init() {
        guard let handle = dlopen(
            "/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth",
            RTLD_NOW
        ) else { return }
        if let sym = dlsym(handle, "IOBluetoothPreferenceGetControllerPowerState") {
            getPowerFn = unsafeBitCast(sym, to: GetPowerFn.self)
        }
        if let sym = dlsym(handle, "IOBluetoothPreferenceSetControllerPowerState") {
            setPowerFn = unsafeBitCast(sym, to: SetPowerFn.self)
        }
    }

    var isAvailable: Bool { getPowerFn != nil }

    func isOn() -> Bool {
        (getPowerFn?() ?? 0) != 0
    }

    func setOn(_ on: Bool) {
        setPowerFn?(on ? 1 : 0)
    }
}

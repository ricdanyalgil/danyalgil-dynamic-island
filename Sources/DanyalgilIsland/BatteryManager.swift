import Foundation
import IOKit.ps

/// Monitors battery level and charger connection via IOKit.
final class BatteryManager {
    var onUpdate: ((_ level: Int, _ charging: Bool) -> Void)?
    var onPowerSourceChange: ((_ pluggedIn: Bool) -> Void)?

    private var lastPluggedIn: Bool?

    func startWatching() {
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let manager = Unmanaged<BatteryManager>.fromOpaque(context).takeUnretainedValue()
            DispatchQueue.main.async { manager.refresh() }
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
        refresh()
    }

    func refresh() {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else { return }

        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(snapshot, source)?
                .takeUnretainedValue() as? [String: Any] else { continue }

            let level = description[kIOPSCurrentCapacityKey] as? Int ?? 100
            let charging = description[kIOPSIsChargingKey] as? Bool ?? false
            let state = description[kIOPSPowerSourceStateKey] as? String
            let pluggedIn = (state == kIOPSACPowerValue)

            onUpdate?(level, charging)

            if let last = lastPluggedIn, last != pluggedIn {
                onPowerSourceChange?(pluggedIn)
            }
            lastPluggedIn = pluggedIn
            break // the first internal source is enough
        }
    }
}

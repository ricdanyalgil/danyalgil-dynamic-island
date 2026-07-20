import Foundation
import CoreGraphics

/// Observes the built-in display's brightness (private DisplayServices
/// framework, via polling — there is no public notification API).
final class BrightnessManager {
    var onChange: ((Float) -> Void)?

    private typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private var getBrightnessFn: GetBrightnessFn?
    private var setBrightnessFn: SetBrightnessFn?
    private var timer: Timer?
    private var lastValue: Float = -1

    func start() {
        guard let handle = dlopen(
            "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
            RTLD_NOW
        ), let sym = dlsym(handle, "DisplayServicesGetBrightness") else { return }

        getBrightnessFn = unsafeBitCast(sym, to: GetBrightnessFn.self)
        if let setSym = dlsym(handle, "DisplayServicesSetBrightness") {
            setBrightnessFn = unsafeBitCast(setSym, to: SetBrightnessFn.self)
        }
        lastValue = read() ?? -1

        timer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            guard let self, let value = self.read() else { return }
            // Higher threshold to ignore macOS's automatic brightness
            // adjustment (light sensor), which changes in tiny steps — only
            // user-made changes (keys) trigger the HUD.
            if self.lastValue >= 0, abs(value - self.lastValue) > 0.02 {
                self.onChange?(value)
            }
            self.lastValue = value
        }
    }

    /// Current brightness (0...1) of the built-in display.
    func brightness() -> Float? { read() }

    /// Sets the brightness (0...1) of the built-in display.
    func setBrightness(_ value: Float) {
        guard let fn = setBrightnessFn else { return }
        let clamped = min(max(value, 0), 1)
        _ = fn(CGMainDisplayID(), clamped)
        lastValue = clamped
    }

    private func read() -> Float? {
        guard let fn = getBrightnessFn else { return nil }
        var value: Float = 0
        let status = fn(CGMainDisplayID(), &value)
        guard status == 0 else { return nil }
        return value
    }
}

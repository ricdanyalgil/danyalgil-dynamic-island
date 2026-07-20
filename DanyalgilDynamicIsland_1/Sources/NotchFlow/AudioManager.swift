import Foundation
import CoreAudio
import AudioToolbox

/// Observa o volume do dispositivo de saída padrão e trocas de dispositivo
/// (ex.: AirPods conectados).
final class AudioManager {
    var onVolumeChange: ((Float) -> Void)?
    var onDeviceChange: ((String) -> Void)?

    private var deviceID: AudioDeviceID = kAudioObjectUnknown
    private var lastVolume: Float = -1
    private var started = false

    // 'vmvc' — kAudioHardwareServiceDeviceProperty_VirtualMainVolume
    private let virtualMainVolume = AudioObjectPropertySelector(0x766D_7663)

    private var volumeAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: virtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private var defaultDeviceAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    // Listener em C (removível de forma confiável — blocos re-bridged não são)
    private let volumeProc: AudioObjectPropertyListenerProc = { _, _, _, clientData in
        guard let clientData else { return noErr }
        let manager = Unmanaged<AudioManager>.fromOpaque(clientData).takeUnretainedValue()
        DispatchQueue.main.async { manager.volumeDidChange() }
        return noErr
    }

    private lazy var deviceListener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        DispatchQueue.main.async { self?.defaultDeviceDidChange(announce: true) }
    }

    func start() {
        guard !started else { return }
        started = true

        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultDeviceAddress,
            DispatchQueue.main,
            deviceListener
        )
        defaultDeviceDidChange(announce: false)
        lastVolume = currentVolume() ?? -1
    }

    private func defaultDeviceDidChange(announce: Bool) {
        let context = Unmanaged.passUnretained(self).toOpaque()

        // Remove listener antigo
        if deviceID != kAudioObjectUnknown {
            var addr = volumeAddress
            AudioObjectRemovePropertyListener(deviceID, &addr, volumeProc, context)
        }

        var newDevice = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = defaultDeviceAddress
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &newDevice
        )
        guard status == noErr, newDevice != kAudioObjectUnknown else { return }
        deviceID = newDevice

        var volAddr = volumeAddress
        AudioObjectAddPropertyListener(deviceID, &volAddr, volumeProc, context)

        if announce, let name = deviceName() {
            onDeviceChange?(name)
        }
    }

    fileprivate func volumeDidChange() {
        guard let volume = currentVolume() else { return }
        if abs(volume - lastVolume) > 0.001 {
            lastVolume = volume
            onVolumeChange?(volume)
        }
    }

    /// Volume atual (0...1) do dispositivo de saída padrão.
    func volume() -> Float? { currentVolume() }

    /// Define o volume (0...1) do dispositivo de saída padrão.
    func setVolume(_ value: Float) {
        guard deviceID != kAudioObjectUnknown else { return }
        var v = Float32(min(max(value, 0), 1))
        var addr = volumeAddress
        AudioObjectSetPropertyData(
            deviceID, &addr, 0, nil,
            UInt32(MemoryLayout<Float32>.size), &v
        )
    }

    private func currentVolume() -> Float? {
        guard deviceID != kAudioObjectUnknown else { return nil }
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        var addr = volumeAddress
        let status = AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &volume)
        guard status == noErr else { return nil }
        return volume
    }

    private func deviceName() -> String? {
        guard deviceID != kAudioObjectUnknown else { return nil }
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var name: CFString = "" as CFString
        var size = UInt32(MemoryLayout<CFString>.size)
        let status = withUnsafeMutablePointer(to: &name) { ptr -> OSStatus in
            AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, ptr)
        }
        guard status == noErr else { return nil }
        return name as String
    }
}

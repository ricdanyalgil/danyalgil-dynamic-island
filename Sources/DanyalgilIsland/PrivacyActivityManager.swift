import AVFoundation
import Foundation

/// Observes whether another app is currently using a camera or microphone.
/// It only reads device state; it never captures video or audio.
final class PrivacyActivityManager {
    var onUpdate: ((_ cameraInUse: Bool, _ microphoneInUse: Bool) -> Void)?

    private var timer: Timer?
    private var lastState: (camera: Bool, microphone: Bool)?

    func start() {
        guard timer == nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        lastState = nil
        onUpdate?(false, false)
    }

    private func refresh() {
        let cameraDevices = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera, .deskViewCamera],
            mediaType: .video,
            position: .unspecified
        ).devices
        let microphoneDevices = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone],
            mediaType: .audio,
            position: .unspecified
        ).devices

        let state = (
            camera: cameraDevices.contains(where: \.isInUseByAnotherApplication),
            microphone: microphoneDevices.contains(where: \.isInUseByAnotherApplication)
        )
        guard lastState?.camera != state.camera || lastState?.microphone != state.microphone else { return }
        lastState = state
        onUpdate?(state.camera, state.microphone)
    }
}

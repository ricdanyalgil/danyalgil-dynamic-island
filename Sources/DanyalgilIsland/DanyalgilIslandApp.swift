import AppKit

@main
struct DanyalgilIslandApp {
    // Strong reference — NSApplication.delegate is weak and ARC could
    // release the delegate in release builds.
    private static var delegate: AppDelegate?

    @MainActor
    static func main() {
        let app = NSApplication.shared
        let d = AppDelegate()
        Self.delegate = d
        app.delegate = d
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

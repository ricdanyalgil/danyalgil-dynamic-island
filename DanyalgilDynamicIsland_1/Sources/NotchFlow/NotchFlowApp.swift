import AppKit

@main
struct NotchFlowApp {
    // Referência forte — NSApplication.delegate é weak e o ARC poderia
    // liberar o delegate em builds release.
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

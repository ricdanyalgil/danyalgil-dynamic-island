import AppKit
import CoreGraphics
import SwiftUI

/// A non-activating panel that can still give keyboard focus to controls such
/// as the terminal prompt text field.
private final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Borderless, transparent panel anchored to the top/center of the notched screen.
@MainActor
final class NotchWindowController {
    private let panel: NSPanel
    private let viewModel: NotchViewModel
    private var localMouseMonitor: Any?
    private var globalMouseMonitor: Any?

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel

        panel = NotchPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.isMovable = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isReleasedWhenClosed = false
        panel.acceptsMouseMovedEvents = true

        let hosting = NSHostingView(
            rootView: NotchContentView().environmentObject(viewModel)
        )
        hosting.frame = .zero
        panel.contentView = hosting

        // SwiftUI can miss `onHover(false)` when the panel resizes underneath
        // the pointer during expansion. Observe pointer movement at AppKit
        // level as a fallback so an expanded island can never remain stuck.
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        ) { [weak self] event in
            Task { @MainActor in self?.updateHoverFromGlobalPointer() }
            return event
        }
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        ) { [weak self] _ in
            Task { @MainActor in self?.updateHoverFromGlobalPointer() }
        }
    }

    /// Always use the macOS primary display (the one that owns the menu bar).
    /// `NSScreen.main` follows the active app/window and can therefore jump to
    /// a secondary display while the desktop is extended.
    static func targetScreen() -> NSScreen? {
        let primaryDisplayID = CGMainDisplayID()
        return NSScreen.screens.first { screen in
            guard let number = screen.deviceDescription[
                NSDeviceDescriptionKey("NSScreenNumber")
            ] as? NSNumber else { return false }
            return CGDirectDisplayID(number.uint32Value) == primaryDisplayID
        } ?? NSScreen.screens.first
    }

    func show() {
        repositionOnScreen()
        resize(to: viewModel.desiredWindowSize(), animated: false)
        panel.orderFrontRegardless()
    }

    func repositionOnScreen() {
        guard let screen = Self.targetScreen() else { return }
        panel.setFrame(frame(for: panel.frame.size, on: screen), display: true)
    }

    private func updateHoverFromGlobalPointer() {
        guard viewModel.state == .expanded else { return }
        let isInsidePanel = panel.frame.insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation)
        if isInsidePanel {
            viewModel.cancelCollapse()
        } else {
            viewModel.cancelHoverExpansion()
            viewModel.collapse(after: 0.25)
        }
    }

    /// Resizes while keeping the top/center fixed.
    func resize(to size: CGSize, animated: Bool = true) {
        guard let screen = Self.targetScreen() else { return }
        let frame = frame(for: size, on: screen)
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.28
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(frame, display: true)
            }
        } else {
            panel.setFrame(frame, display: true)
        }
    }

    private func frame(for size: CGSize, on screen: NSScreen) -> NSRect {
        NSRect(
            x: screen.frame.midX - size.width / 2,
            y: screen.frame.maxY - viewModel.floatingTopGap - size.height,
            width: size.width,
            height: size.height
        )
    }
}

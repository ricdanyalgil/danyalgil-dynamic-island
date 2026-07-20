import AppKit
import SwiftUI

/// Borderless, transparent panel anchored to the top/center of the notched screen.
@MainActor
final class NotchWindowController {
    private let panel: NSPanel
    private let viewModel: NotchViewModel

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel

        panel = NSPanel(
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

        let hosting = NSHostingView(
            rootView: NotchContentView().environmentObject(viewModel)
        )
        hosting.frame = .zero
        panel.contentView = hosting
    }

    /// Preferred screen: the one with a notch; otherwise, the main one.
    static func targetScreen() -> NSScreen? {
        NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main
    }

    func show() {
        repositionOnScreen()
        resize(to: viewModel.desiredWindowSize(), animated: false)
        panel.orderFrontRegardless()
    }

    func repositionOnScreen() {
        guard let screen = Self.targetScreen() else { return }
        let size = panel.frame.size
        let x = screen.frame.midX - size.width / 2
        let y = screen.frame.maxY - viewModel.floatingTopGap - size.height
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    /// Resizes while keeping the top/center fixed.
    func resize(to size: CGSize, animated: Bool = true) {
        guard let screen = Self.targetScreen() else { return }
        let frame = NSRect(
            x: screen.frame.midX - size.width / 2,
            y: screen.frame.maxY - viewModel.floatingTopGap - size.height,
            width: size.width,
            height: size.height
        )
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
}

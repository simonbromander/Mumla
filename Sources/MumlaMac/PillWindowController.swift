import AppKit
import QuartzCore
import SwiftUI

@MainActor
final class PillWindowController {
    let window: NSPanel
    private let coordinator: AppCoordinator
    private var presentationID = UUID()
    private let presentation = PillPresentation()
    private var isHiding = false

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        let panel = DictationPanel(
            contentRect: NSRect(x: 0, y: 0, width: PillView.width, height: PillView.height(for: .hidden)),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        let contentView = PillHostingView(rootView: PillView(coordinator: coordinator, presentation: presentation))
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = NSColor.clear.cgColor
        contentView.layer?.cornerRadius = PillView.cornerRadius
        contentView.layer?.cornerCurve = .continuous
        contentView.layer?.masksToBounds = true
        panel.contentView = contentView
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        self.window = panel
    }

    func show() {
        presentationID = UUID()
        // The pointer picks the display when the pill appears. After that the pill stays where it is.
        let isShowing = window.isVisible && !isHiding
        let pointerScreen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
        guard let screen = (isShowing ? window.screen : nil) ?? pointerScreen else { return }
        let changesScreen = isHiding && window.screen != screen
        isHiding = false
        presentation.isOnScreen = true
        let size = PillView.size(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle,
                                 modes: coordinator.showsDictationModes)
        window.ignoresMouseEvents = PillView.usesMinimalLayout(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle)
        window.contentView?.layer?.cornerRadius = PillView.cornerRadius(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle)
        let frame = NSRect(x: screen.visibleFrame.midX - size.width / 2, y: screen.visibleFrame.minY + 20, width: size.width, height: size.height)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !window.isVisible || changesScreen {
            window.setFrame(frame.offsetBy(dx: 0, dy: reduceMotion ? 0 : -8), display: true)
            window.alphaValue = reduceMotion ? 1 : 0
            window.orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0 : 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().setFrame(frame, display: true)
            window.animator().alphaValue = 1
        }
    }

    func hide() {
        let id = UUID()
        presentationID = id
        isHiding = window.isVisible
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // Clicks go through to the app below as soon as the pill starts to leave. show() sets this again.
        window.ignoresMouseEvents = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0 : 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.presentationID == id else { return }
                self.window.orderOut(nil)
                self.isHiding = false
                self.presentation.isOnScreen = false
            }
        }
    }
}

private final class PillHostingView: NSHostingView<PillView> {
    override var isOpaque: Bool { false }
}

private final class DictationPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

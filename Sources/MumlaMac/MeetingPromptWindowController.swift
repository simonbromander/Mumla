import AppKit
import Combine
import MumlaUI
import QuartzCore
import SwiftUI

struct MeetingSuggestionView: View {
    @MumlaTheme private var palette
    let suggestion: MeetingSuggestion
    let start: () -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 12) {
                Label(mText("Transkribera?", "Transcribe?"), systemImage: "person.2.wave.2")
                    .mumlaFont(size: 17, weight: .semibold)
                Spacer(minLength: 0)
                Button(action: dismiss) { Image(systemName: "xmark").frame(width: 32, height: 32) }
                    .buttonStyle(MumlaKeyStyle(radius: 6)).help(mText("Inte nu", "Not now"))
                    .accessibilityLabel(mText("Inte nu", "Not now")).accessibilityIdentifier("meeting.suggestion.close")
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(suggestion.candidate.app.kind.name + " · " + mText("mikrofon aktiv", "microphone active"))
                    .mumlaFont(size: 12).foregroundStyle(palette.secondary)
                if let title = suggestion.title {
                    Text(title).mumlaFont(size: 14, weight: .medium)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(mText("Mikrofon + allt systemljud, även andra appar.", "Microphone + all system audio, including other apps."))
                    .mumlaFont(size: 12)
                    .foregroundStyle(palette.secondary).fixedSize(horizontal: false, vertical: true)
                Label(mText("Bara på den här Macen", "Only on this Mac"), systemImage: "lock.fill")
                    .mumlaFont(size: 11).foregroundStyle(palette.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 12) {
                Button(action: dismiss) {
                    Label(mText("Inte nu", "Not now"), systemImage: "xmark").frame(maxWidth: .infinity, minHeight: 44)
                }.accessibilityIdentifier("meeting.suggestion.dismiss")
                Button(action: start) {
                    Label(mText("Starta", "Start"), systemImage: "record.circle")
                        .foregroundStyle(palette.accent).frame(maxWidth: .infinity, minHeight: 44)
                }.accessibilityIdentifier("meeting.suggestion.start")
            }.buttonStyle(MumlaKeyStyle(radius: 8))
        }.padding(20).frame(width: 380).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(palette.ink).background { MumlaBackdrop() }.mumlaAppearance()
    }
}

@MainActor
final class MeetingPromptWindowController {
    private let detection: MeetingDetectionCoordinator
    private let window: NSPanel
    private var observation: AnyCancellable?
    private var presentationID = UUID()
    private var isHiding = false

    init(detection: MeetingDetectionCoordinator) {
        self.detection = detection
        window = MeetingSuggestionPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.title = "Mumla - Transcribe?"
        window.isFloatingPanel = true; window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.backgroundColor = .clear; window.isOpaque = false; window.hasShadow = true; window.hidesOnDeactivate = false
        observation = detection.$suggestion.sink { [weak self] suggestion in
            guard let self else { return }
            if let suggestion { self.show(suggestion) } else { self.hide() }
        }
    }

    func hide() {
        guard window.isVisible, !isHiding else { return }
        let id = UUID()
        presentationID = id; isHiding = true
        // Clicks go through as soon as the prompt starts to leave. show() sets this again.
        window.ignoresMouseEvents = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 0
        } completionHandler: {
            Task { @MainActor in
                guard self.presentationID == id else { return }
                self.isHiding = false
                self.window.orderOut(nil)
            }
        }
    }

    #if DEBUG
    func focusForUITesting() { window.makeKeyAndOrderFront(nil) }
    #endif

    private func show(_ suggestion: MeetingSuggestion) {
        let view = NSHostingView(rootView: MeetingSuggestionView(suggestion: suggestion, start: { [weak detection] in
            Task { await detection?.start(suggestion.id) }
        }, dismiss: { [weak detection] in detection?.dismiss(suggestion.id) }))
        view.wantsLayer = true; view.layer?.cornerRadius = 12; view.layer?.masksToBounds = true
        window.contentView = view
        let isShowing = window.isVisible && !isHiding
        let pointerScreen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
        guard let screen = (isShowing ? window.screen : nil) ?? pointerScreen else { return }
        presentationID = UUID(); isHiding = false
        window.ignoresMouseEvents = false
        let size = view.fittingSize
        let frame = NSRect(x: screen.visibleFrame.maxX - size.width - 20, y: screen.visibleFrame.minY + 20,
                           width: size.width, height: size.height)
        guard !isShowing else { window.setFrame(frame, display: true); return }
        // Mumla opens this unasked, so it rises into place instead of popping up. Reduce Motion keeps only the fade.
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !window.isVisible { window.alphaValue = 0 }
        window.setFrame(frame.offsetBy(dx: 0, dy: reduceMotion ? 0 : -8), display: true)
        window.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            window.animator().setFrame(frame, display: true)
            window.animator().alphaValue = 1
        }
    }
}

private final class MeetingSuggestionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

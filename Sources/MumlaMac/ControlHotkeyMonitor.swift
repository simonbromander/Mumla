import AppKit
import ApplicationServices
import Carbon
import MumlaCore

enum HotkeyMonitorStatus: Equatable {
    case stopped
    case active
    case inputMonitoringRequired
    case unavailable
}

enum HotkeyGestureStage: String {
    case waiting, pressed, holdStarted, released, handsFree, cancelled, secureInputBlocked
}

@MainActor
final class ControlHotkeyMonitor {
    /// The trigger went down alone: start recording now, before the hold is confirmed.
    var onPrepare: (() -> Void)?
    /// The early press was a tap or a shortcut: throw the early recording away.
    var onDiscard: (() -> Void)?
    var onHoldStarted: (() -> Void)?
    var onHoldEnded: (() -> Void)?
    var onTap: (() -> Void)?
    var onDoubleTap: (() -> Void)?
    var onCancel: (() -> Void)?
    /// Shift is held with the trigger key: the dictation edits the selected text (Command Mode).
    var onCommandModifier: (() -> Void)?
    /// The trigger key was pressed while Secure Input blocks the hotkey.
    var onSecureInputBlocked: (() -> Void)?
    var onStatusChanged: ((HotkeyMonitorStatus) -> Void)?
    var onGestureStageChanged: ((HotkeyGestureStage) -> Void)?
    private(set) var gestureStage: HotkeyGestureStage = .waiting
    private(set) var status: HotkeyMonitorStatus = .stopped
    private let source: any HotkeyEventSource
    private let now: () -> TimeInterval
    private var triggerKey: DictationTriggerKey = .control
    private var gesture = DictationHotkeyGesture()
    /// The middle mouse button runs its own gesture next to the trigger key.
    private var middleButtonEnabled = false
    private var mouseGesture = DictationHotkeyGesture()
    /// A middle press is in progress; its release either ends a hold or replays the click.
    private var middlePressed = false
    private var middlePressedAt: TimeInterval = 0
    private var holdTimer: Timer?
    private var healthTimer: Timer?

    init(source: any HotkeyEventSource = MacHotkeyEventSource(), now: @escaping () -> TimeInterval = { CACurrentMediaTime() }) {
        self.source = source
        self.now = now
    }

    func setTriggerKey(_ key: DictationTriggerKey) {
        guard triggerKey != key else { return }
        holdTimer?.invalidate()
        dispatch(gesture.reset())
        triggerKey = key
        start()
    }

    func setMiddleButtonEnabled(_ enabled: Bool) {
        guard middleButtonEnabled != enabled else { return }
        middleButtonEnabled = enabled
        holdTimer?.invalidate()
        dispatch(mouseGesture.reset())
        middlePressed = false
        applyMiddleButtonCapture()
    }

    private func applyMiddleButtonCapture() {
        _ = source.setCapturesMiddleButton(middleButtonEnabled && status != .stopped)
    }

    private func resetGestures() {
        dispatch(gesture.reset())
        dispatch(mouseGesture.reset())
    }

    func start(forceRestart: Bool = false) {
        scheduleHealthCheckIfNeeded()
        if !forceRestart, source.isRunning, source.hasPermission {
            setStatus(.active)
            if middleButtonEnabled, !source.isCapturingMiddleButton { applyMiddleButtonCapture() }
            return
        }
        if !forceRestart, !source.hasPermission, !source.isRunning, source.isLocalRunning {
            setStatus(.inputMonitoringRequired)
            return
        }
        holdTimer?.invalidate()
        resetGestures()
        source.stop()
        guard source.hasPermission else {
            _ = source.startLocal { [weak self] type, event in self?.handle(type: type, event: event) }
            setStatus(.inputMonitoringRequired)
            applyMiddleButtonCapture()
            return
        }
        let started = source.start { [weak self] type, event in self?.handle(type: type, event: event) }
        if !started { _ = source.startLocal { [weak self] type, event in self?.handle(type: type, event: event) } }
        setStatus(started ? .active : source.hasPermission ? .unavailable : .inputMonitoringRequired)
        applyMiddleButtonCapture()
    }

    func stop() {
        healthTimer?.invalidate()
        healthTimer = nil
        holdTimer?.invalidate()
        resetGestures()
        source.stop()
        setStatus(.stopped)
    }

    func requestPermission() {
        source.requestPermission()
        start(forceRestart: true)
    }

    private func handle(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            holdTimer?.invalidate()
            resetGestures()
            if source.resume() {
                setStatus(.active)
            } else {
                source.stop()
                _ = source.startLocal { [weak self] type, event in self?.handle(type: type, event: event) }
                setStatus(source.hasPermission ? .unavailable : .inputMonitoringRequired)
            }
            return
        }
        if type == .otherMouseDown || type == .otherMouseUp, isMiddleButton(event) {
            // Secure Input is checked at the hold threshold, so a plain click still reaches the app.
            handleMiddleButton(down: type == .otherMouseDown, event: event)
            return
        }
        if source.isSecureInput {
            // Modifier changes still arrive while Secure Input is on; only the trigger key warns.
            let state = type == .flagsChanged ? trigger(of: event) : nil
            let triggerPressed = state.map { $0.isEvent && $0.isDown } ?? false
            setGestureStage(.secureInputBlocked)
            holdTimer?.invalidate()
            resetGestures()
            if triggerPressed { onSecureInputBlocked?() }
            return
        }
        if type == .keyDown, event.getIntegerValueField(.keyboardEventKeycode) == 53 {
            holdTimer?.invalidate()
            dispatch(gesture.reset().filter { $0 == .discard })
            dispatch(mouseGesture.reset().filter { $0 == .discard })
            onCancel?()
            return
        }
        if type == .otherMouseUp { return }
        // Any other input means the mouse hold was not meant as dictation.
        dispatch(mouseGesture.interrupt())
        guard type == .flagsChanged else {
            dispatch(gesture.interrupt())
            rescheduleHoldTimer()
            return
        }
        let flags = event.flags
        let (isTriggerEvent, down, allowed) = trigger(of: event)
        let modifiers: CGEventFlags = [.maskControl, .maskCommand, .maskAlternate, .maskShift, .maskSecondaryFn]
        let extra = flags.rawValue & modifiers.rawValue & ~allowed.rawValue
        let alone = extra == 0
        // Shift with the trigger key starts Command Mode, in either order of pressing.
        let withShift = extra == CGEventFlags.maskShift.rawValue
        let now = now()
        if isTriggerEvent, down, !gesture.isPressed {
            setGestureStage(.pressed)
            dispatch(gesture.press(at: now, eligible: (alone || withShift) && !mouseGesture.isPressed))
            if withShift, gesture.isEligiblePress { onCommandModifier?() }
        } else if isTriggerEvent, !down {
            setGestureStage(.released)
            dispatch(gesture.release(at: now))
        } else if withShift, gesture.isEligiblePress {
            onCommandModifier?()
        } else if !alone {
            dispatch(gesture.interrupt())
        }
        rescheduleHoldTimer()
    }

    private func isMiddleButton(_ event: CGEvent) -> Bool {
        middleButtonEnabled && event.getIntegerValueField(.mouseEventButtonNumber) == middleMouseButtonNumber
    }

    private func handleMiddleButton(down: Bool, event: CGEvent) {
        let modifiers: CGEventFlags = [.maskControl, .maskCommand, .maskAlternate, .maskShift, .maskSecondaryFn]
        let now = now()
        if down, !middlePressed {
            middlePressed = true
            middlePressedAt = now
            setGestureStage(.pressed)
            // Only a hold dictates; clicks belong to the app, so there is no tap or double-click action.
            _ = mouseGesture.reset()
            dispatch(mouseGesture.press(at: now, eligible: event.flags.rawValue & modifiers.rawValue == 0 && !gesture.isPressed))
        } else if !down, middlePressed {
            middlePressed = false
            setGestureStage(.released)
            let actions = mouseGesture.release(at: now)
            if actions.contains(.endHold) {
                dispatch(actions)
            } else {
                dispatch(actions.filter { $0 == .discard })
                if now - middlePressedAt < DictationHotkeyGesture.holdThreshold { source.replayMiddleClick() }
            }
            _ = mouseGesture.reset()
        }
        rescheduleHoldTimer()
    }

    /// One timer serves both gestures; it fires for whichever hold threshold comes first.
    private func rescheduleHoldTimer(minimumDelay: TimeInterval = 0) {
        holdTimer?.invalidate()
        holdTimer = nil
        let time = now()
        let delays = [gesture.remainingHoldDelay(at: time), mouseGesture.remainingHoldDelay(at: time)].compactMap { $0 }
        if let delay = delays.min() { scheduleHoldTimer(delay: max(minimumDelay, delay)) }
    }

    func handleHoldThreshold() {
        holdTimer?.invalidate()
        holdTimer = nil
        guard source.isRunning || source.isLocalRunning, !source.isSecureInput else {
            if source.isSecureInput {
                setGestureStage(.secureInputBlocked)
                onSecureInputBlocked?()
            }
            resetGestures()
            return
        }
        let time = now()
        dispatch(gesture.tick(at: time))
        dispatch(mouseGesture.tick(at: time))
        // Timer wall-clock scheduling and the monotonic gesture clock can differ slightly.
        rescheduleHoldTimer(minimumDelay: 0.001)
    }

    private func trigger(of event: CGEvent) -> (isEvent: Bool, isDown: Bool, allowed: CGEventFlags) {
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags
        switch triggerKey {
        case .control:
            return (code == 59 || code == 62, flags.contains(.maskControl), .maskControl)
        case .rightOption:
            return (code == 61, flags.rawValue & UInt64(NX_DEVICERALTKEYMASK) != 0, .maskAlternate)
        case .function:
            return (code == 63, flags.contains(.maskSecondaryFn), .maskSecondaryFn)
        }
    }

    private func scheduleHoldTimer(delay: TimeInterval) {
        holdTimer?.invalidate()
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.handleHoldThreshold() }
        }
        holdTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func checkHealth() {
        guard status != .stopped else { return }
        let hasPermission = source.hasPermission
        if middleButtonEnabled, !source.isCapturingMiddleButton { applyMiddleButtonCapture() }
        if hasPermission, source.isRunning { return }
        // Don't interrupt a working in-app hold to retry a failed global listener.
        if hasPermission, status == .unavailable, gesture.isPressed || mouseGesture.isPressed,
           source.isLocalRunning, NSApplication.shared.isActive { return }
        start()
    }

    private func scheduleHealthCheckIfNeeded() {
        guard healthTimer == nil else { return }
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkHealth() }
        }
        timer.tolerance = 1
        healthTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func setGestureStage(_ stage: HotkeyGestureStage) {
        guard gestureStage != stage else { return }
        gestureStage = stage
        onGestureStageChanged?(stage)
    }

    private func setStatus(_ status: HotkeyMonitorStatus) {
        guard self.status != status else { return }
        self.status = status
        onStatusChanged?(status)
    }

    private func dispatch(_ actions: [DictationHotkeyGesture.Action]) {
        for action in actions {
            switch action {
            case .prepare: onPrepare?()
            case .discard: onDiscard?()
            case .startHold: setGestureStage(.holdStarted); onHoldStarted?()
            case .endHold: onHoldEnded?()
            case .tap: onTap?()
            case .doubleTap: setGestureStage(.handsFree); onDoubleTap?()
            case .cancel: setGestureStage(.cancelled); onCancel?()
            }
        }
    }
}

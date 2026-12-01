import AppKit
import ApplicationServices
import Carbon

@MainActor
protocol HotkeyEventSource: AnyObject {
    var hasPermission: Bool { get }
    var isRunning: Bool { get }
    var isLocalRunning: Bool { get }
    var isSecureInput: Bool { get }
    func start(handler: @escaping (CGEventType, CGEvent) -> Void) -> Bool
    func resume() -> Bool
    func startLocal(handler: @escaping (CGEventType, CGEvent) -> Void) -> Bool
    func stop()
    func requestPermission()
    /// True while middle-button clicks are delivered only to Mumla.
    var isCapturingMiddleButton: Bool { get }
    /// Keeps middle-button clicks away from other apps. Needs Accessibility; returns false without it.
    func setCapturesMiddleButton(_ enabled: Bool) -> Bool
    /// Sends the captured middle click on to the app, for a press that was not a hold.
    func replayMiddleClick()
}

extension HotkeyEventSource {
    var isLocalRunning: Bool { false }
    func startLocal(handler: @escaping (CGEventType, CGEvent) -> Void) -> Bool { false }
    var isCapturingMiddleButton: Bool { false }
    func setCapturesMiddleButton(_ enabled: Bool) -> Bool { false }
    func replayMiddleClick() {}
}

/// macOS numbers the middle mouse button 2 (left 0, right 1).
let middleMouseButtonNumber: Int64 = 2

enum MiddleClickRouting {
    /// Only a click made while something other than text has focus goes on to the app;
    /// when focus is unclear, Mumla keeps the click so dictation still works.
    static func passesThrough(focus: FocusedTextTarget) -> Bool { focus == .nonText }

    /// Marks clicks Mumla posts itself, so its own taps let them through.
    static let replayMarker: Int64 = 0x4D756D6C61 // "Mumla"

    static func isMiddleButtonPress(_ type: CGEventType, event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) != replayMarker
            && (type == .otherMouseDown || type == .otherMouseUp || type == .otherMouseDragged)
            && event.getIntegerValueField(.mouseEventButtonNumber) == middleMouseButtonNumber
    }
}

struct HotkeyEventDeduplicator {
    private struct Identity: Hashable {
        let type: UInt32
        let timestamp: CGEventTimestamp
        let keyCode: Int64
        let flags: UInt64
    }
    private var recent: [Identity] = []

    mutating func shouldDeliver(_ type: CGEventType, event: CGEvent) -> Bool {
        guard event.timestamp != 0 else { return true }
        let identity = Identity(type: type.rawValue, timestamp: event.timestamp,
                                keyCode: event.getIntegerValueField(.keyboardEventKeycode), flags: event.flags.rawValue)
        guard !recent.contains(where: {
            $0.type == identity.type && $0.keyCode == identity.keyCode && $0.flags == identity.flags
                && max($0.timestamp, identity.timestamp) - min($0.timestamp, identity.timestamp) <= 1_000
        }) else { return false }
        recent.append(identity)
        if recent.count > 64 { recent.removeFirst() }
        return true
    }
}

@MainActor
final class MacHotkeyEventSource: HotkeyEventSource {
    private var eventTap: CFMachPort?
    private var eventTapID: UInt32?
    private var runLoopSource: CFRunLoopSource?
    private var handler: ((CGEventType, CGEvent) -> Void)?
    private var localMonitor: Any?
    private var deduplicator = HotkeyEventDeduplicator()
    private var captureTap: CFMachPort?
    private var captureSource: CFRunLoopSource?
    /// The current middle click goes to the app under the pointer, from press to release.
    private var passingThroughMiddleClick = false
    private var capturedMiddleDown: CGEvent?
    private let middleClickFocus: () -> FocusedTextTarget

    init(middleClickFocus: @escaping () -> FocusedTextTarget = { FocusedTextTargetInspector.inspect(timeout: 0.1) }) {
        self.middleClickFocus = middleClickFocus
    }

    static let requiredEvents: [CGEventType] = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .otherMouseUp, .scrollWheel]
    static let captureEvents: [CGEventType] = [.otherMouseDown, .otherMouseUp, .otherMouseDragged]
    static var requiredEventMask: CGEventMask {
        requiredEvents.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
    }

    var hasPermission: Bool { CGPreflightListenEventAccess() }
    var isSecureInput: Bool { IsSecureEventInputEnabled() }
    var isLocalRunning: Bool { localMonitor != nil }
    var isRunning: Bool {
        guard let eventTap, let eventTapID, CFMachPortIsValid(eventTap), CGEvent.tapIsEnabled(tap: eventTap),
              let info = Self.eventTaps()?.first(where: { $0.eventTapID == eventTapID }) else { return false }
        return Self.isGlobalListener(info, processID: getpid())
    }

    func start(handler: @escaping (CGEventType, CGEvent) -> Void) -> Bool {
        stop()
        guard hasPermission, let previousTaps = Self.eventTaps() else { return false }
        let previousIDs = Set(previousTaps.map(\.eventTapID))
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            // The tap's source is attached only to the main run loop.
            MainActor.assumeIsolated {
                Unmanaged<MacHotkeyEventSource>.fromOpaque(userInfo).takeUnretainedValue().deliverObserved(type, event: event)
            }
            return Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: Self.requiredEventMask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            return false
        }
        self.handler = handler
        eventTap = tap
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        // A valid port can still have keyboard events removed by macOS.
        eventTapID = Self.eventTaps()?.first(where: {
            !previousIDs.contains($0.eventTapID) && $0.tappingProcess == getpid()
                && $0.tapPoint == .cgSessionEventTap && $0.processBeingTapped == 0
                && $0.options == .listenOnly
        })?.eventTapID
        guard isRunning else { stop(); return false }
        _ = startLocal(handler: handler)
        return true
    }

    func startLocal(handler: @escaping (CGEventType, CGEvent) -> Void) -> Bool {
        self.handler = handler
        guard localMonitor == nil else { return true }
        // Local AppKit events require no access to other apps and are never consumed.
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .otherMouseUp, .scrollWheel]) { [weak self] event in
            MainActor.assumeIsolated {
                if let cgEvent = event.cgEvent { self?.deliverObserved(cgEvent.type, event: cgEvent) }
            }
            return event
        }
        return isLocalRunning
    }

    /// While the capture tap runs, it alone decides about middle clicks.
    private func deliverObserved(_ type: CGEventType, event: CGEvent) {
        if isCapturingMiddleButton, MiddleClickRouting.isMiddleButtonPress(type, event: event) { return }
        deliver(type, event: event)
    }

    private func deliver(_ type: CGEventType, event: CGEvent) {
        guard deduplicator.shouldDeliver(type, event: event) else { return }
        handler?(type, event)
    }

    func resume() -> Bool {
        guard hasPermission, let eventTap, CFMachPortIsValid(eventTap) else { return false }
        CGEvent.tapEnable(tap: eventTap, enable: true)
        return isRunning
    }

    var isCapturingMiddleButton: Bool {
        guard let captureTap else { return false }
        return CFMachPortIsValid(captureTap) && CGEvent.tapIsEnabled(tap: captureTap)
    }

    func setCapturesMiddleButton(_ enabled: Bool) -> Bool {
        guard enabled else { stopCapture(); return false }
        if isCapturingMiddleButton { return true }
        stopCapture()
        // An active (filtering) tap needs Accessibility, which Mumla already uses for pasting.
        guard AccessibilityPermission.isTrusted else { return false }
        let mask = Self.captureEvents.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            // The tap's source is attached only to the main run loop.
            let swallow = MainActor.assumeIsolated {
                Unmanaged<MacHotkeyEventSource>.fromOpaque(userInfo).takeUnretainedValue().capture(type, event: event)
            }
            return swallow ? nil : Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            return false
        }
        captureTap = tap
        captureSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return isCapturingMiddleButton
    }

    /// Returns true when the event should be kept from other apps.
    private func capture(_ type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let captureTap { CGEvent.tapEnable(tap: captureTap, enable: true) }
            return false
        }
        guard MiddleClickRouting.isMiddleButtonPress(type, event: event) else { return false }
        if type == .otherMouseDown {
            passingThroughMiddleClick = MiddleClickRouting.passesThrough(focus: middleClickFocus())
            capturedMiddleDown = passingThroughMiddleClick ? nil : event.copy()
        }
        if passingThroughMiddleClick {
            if type == .otherMouseUp { passingThroughMiddleClick = false }
            return false
        }
        if type != .otherMouseDragged { deliver(type, event: event) }
        return true
    }

    func replayMiddleClick() {
        guard let down = capturedMiddleDown else { return }
        capturedMiddleDown = nil
        down.setIntegerValueField(.eventSourceUserData, value: MiddleClickRouting.replayMarker)
        guard let up = down.copy() else { return }
        up.type = .otherMouseUp
        down.post(tap: .cgSessionEventTap)
        up.post(tap: .cgSessionEventTap)
    }

    private func stopCapture() {
        if let captureTap { CGEvent.tapEnable(tap: captureTap, enable: false) }
        if let captureSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), captureSource, .commonModes) }
        if let captureTap { CFMachPortInvalidate(captureTap) }
        captureTap = nil
        captureSource = nil
        passingThroughMiddleClick = false
        capturedMiddleDown = nil
    }

    func stop() {
        stopCapture()
        handler = nil
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        localMonitor = nil
        deduplicator = HotkeyEventDeduplicator()
        if let eventTap { CGEvent.tapEnable(tap: eventTap, enable: false) }
        if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
        if let eventTap { CFMachPortInvalidate(eventTap) }
        runLoopSource = nil
        eventTap = nil
        eventTapID = nil
    }

    static func isGlobalListener(_ info: CGEventTapInformation, processID: pid_t) -> Bool {
        info.tappingProcess == processID && info.processBeingTapped == 0
            && info.tapPoint == .cgSessionEventTap && info.options == .listenOnly && info.enabled
            && (info.eventsOfInterest & requiredEventMask) == requiredEventMask
    }

    private static func eventTaps() -> [CGEventTapInformation]? {
        var count: UInt32 = 0
        guard CGGetEventTapList(0, nil, &count) == .success else { return nil }
        guard count > 0 else { return [] }
        var taps = Array(repeating: CGEventTapInformation(), count: Int(count))
        var returnedCount: UInt32 = 0
        let result = taps.withUnsafeMutableBufferPointer {
            CGGetEventTapList(count, $0.baseAddress, &returnedCount)
        }
        guard result == .success else { return nil }
        return Array(taps.prefix(Int(min(count, returnedCount))))
    }

    func requestPermission() {
        guard !hasPermission else { return }
        _ = CGRequestListenEventAccess()
        if !hasPermission,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }
}

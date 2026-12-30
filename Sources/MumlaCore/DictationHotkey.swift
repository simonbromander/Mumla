import Foundation

public enum DictationTriggerKey: String, Codable, CaseIterable, Sendable {
    case control
    case rightOption
    case function

    public var displayName: String {
        switch self {
        case .control: "Ctrl"
        case .rightOption: "Right Option"
        case .function: "Fn"
        }
    }
}

public struct DictationHotkeyGesture: Sendable {
    /// `prepare` fires on an eligible press, so recording can start before the hold is confirmed.
    /// `discard` fires when that press turns out to be a tap or a shortcut; the early audio is thrown away.
    public enum Action: Equatable, Sendable { case prepare, discard, startHold, endHold, tap, doubleTap, cancel }
    /// How long the key must be held before dictation starts.
    public static let holdThreshold: TimeInterval = 0.25
    public private(set) var isPressed = false
    /// The key is down, and the press can still become a dictation.
    public var isEligiblePress: Bool { isPressed && !cancelled }
    private var pressedAt: TimeInterval?
    private var lastTapAt: TimeInterval?
    private var holding = false
    private var prepared = false
    private var cancelled = false

    public init() {}

    public mutating func press(at time: TimeInterval, eligible: Bool) -> [Action] {
        guard !isPressed else { return [] }
        isPressed = true
        pressedAt = time
        holding = false
        prepared = false
        cancelled = !eligible
        guard eligible else { lastTapAt = nil; return [] }
        if let lastTapAt, time - lastTapAt <= 0.35 {
            self.lastTapAt = nil
            cancelled = true
            return [.doubleTap]
        }
        lastTapAt = nil
        prepared = true
        return [.prepare]
    }

    public mutating func tick(at time: TimeInterval) -> [Action] {
        guard isPressed, !cancelled, !holding, let pressedAt, time - pressedAt >= Self.holdThreshold else { return [] }
        holding = true
        prepared = false
        return [.startHold]
    }

    public func remainingHoldDelay(at time: TimeInterval) -> TimeInterval? {
        guard isPressed, !cancelled, !holding, let pressedAt else { return nil }
        return max(0, Self.holdThreshold - (time - pressedAt))
    }

    public mutating func release(at time: TimeInterval) -> [Action] {
        guard isPressed else { return [] }
        isPressed = false
        pressedAt = nil
        if holding { holding = false; return [.endHold] }
        guard !cancelled else { cancelled = false; return [] }
        lastTapAt = time
        return takeDiscard() + [.tap]
    }

    public mutating func interrupt() -> [Action] {
        let wasHolding = holding
        holding = false
        cancelled = true
        lastTapAt = nil
        return wasHolding ? [.cancel] : takeDiscard()
    }

    private mutating func takeDiscard() -> [Action] {
        guard prepared else { return [] }
        prepared = false
        return [.discard]
    }

    public mutating func reset() -> [Action] {
        let actions = interrupt()
        self = Self()
        return actions
    }
}

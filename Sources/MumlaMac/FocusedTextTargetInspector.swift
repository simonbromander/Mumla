import ApplicationServices
import AppKit
import Carbon
import Foundation
import os

enum FocusedTextTarget {
    case editableText
    case secureText
    case nonText
    case unknown
}

enum FocusedTextTargetInspector {
    /// Inspect once before recording; secure-field detection and the paste target must agree.
    static func captureForDictation() -> (focus: FocusedTextTarget, target: FocusedTextTargetSnapshot?) {
        guard !IsSecureEventInputEnabled() else { return (.secureText, nil) }
        guard AccessibilityPermission.isTrusted, let element = focusedElement() else { return (.unknown, nil) }
        let focus = inspect(element: element)
        guard focus == .editableText else { return (focus, nil) }
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return (focus, nil) }
        return (focus, FocusedTextTargetSnapshot(element: element, processID: pid))
    }

    static func captureEditableTarget(processID: pid_t? = nil) -> FocusedTextTargetSnapshot? {
        guard !IsSecureEventInputEnabled(), AccessibilityPermission.isTrusted,
              let element = focusedElement(processID: processID), inspect(element: element) == .editableText else { return nil }
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success, processID == nil || processID == pid else { return nil }
        return FocusedTextTargetSnapshot(element: element, processID: pid)
    }

    static func isFocused(_ target: FocusedTextTargetSnapshot) -> Bool {
        guard !IsSecureEventInputEnabled(), AccessibilityPermission.isTrusted,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processID,
              let current = focusedElement(), CFEqual(current, target.element) else { return false }
        return inspect(element: current) == .editableText
    }

    static func value(for target: FocusedTextTargetSnapshot) -> String? {
        guard isFocused(target) else { return nil }
        return textValue(from: target.element)
    }

    static func selectedRange(for target: FocusedTextTargetSnapshot) -> NSRange? {
        guard isFocused(target) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(target.element, kAXSelectedTextRangeAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        let axValue = unsafeDowncast(value, to: AXValue.self)
        var range = CFRange()
        guard AXValueGetValue(axValue, .cfRange, &range), range.location >= 0, range.length >= 0 else { return nil }
        return NSRange(location: range.location, length: range.length)
    }

    /// The selected text in the target field, for Command Mode. Nil when nothing is selected
    /// or when the app does not report its selection to Accessibility.
    static func selectedText(for target: FocusedTextTargetSnapshot) -> String? {
        guard isFocused(target) else { return nil }
        if let text = stringAttribute(kAXSelectedTextAttribute, from: target.element),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return text }
        guard let range = selectedRange(for: target), range.length > 0,
              let value = textValue(from: target.element) as NSString?,
              NSMaxRange(range) <= value.length else { return nil }
        let text = value.substring(with: range)
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }

    /// - Parameter timeout: Caps each Accessibility query so a hung app cannot stall the caller.
    static func inspect(timeout: Float? = nil) -> FocusedTextTarget {
        if IsSecureEventInputEnabled() {
            return .secureText
        }

        guard AccessibilityPermission.isTrusted else {
            return .unknown
        }

        guard let element = focusedElement(timeout: timeout) else { return .unknown }
        return inspect(element: element)
    }

    static func focusedEditableValue() -> String? {
        guard
            AccessibilityPermission.isTrusted,
            let element = focusedElement(),
            inspect(element: element) == .editableText
        else {
            return nil
        }

        return textValue(from: element)
    }

    private static func inspect(element: AXUIElement) -> FocusedTextTarget {
        let role = stringAttribute(kAXRoleAttribute, from: element)
        let subrole = stringAttribute(kAXSubroleAttribute, from: element)

        if subrole == "AXSecureTextField" || role == "AXSecureTextField" {
            return .secureText
        }

        if isEditableTextRole(role) || role == "AXGroup" || role == "AXWebArea" {
            var enabled: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXEnabledAttribute as CFString, &enabled) == .success,
               let enabled = enabled as? Bool, !enabled { return .nonText }
            var editable: CFTypeRef?
            _ = AXUIElementCopyAttributeValue(element, "AXEditable" as CFString, &editable)
            // Browser and Electron editors can accept paste without AX setters.
            return acceptsPaste(role: role, enabled: enabled as? Bool, editable: editable as? Bool) ? .editableText : .nonText
        }

        if role == nil {
            return .unknown
        }

        return .nonText
    }

    /// The focused element of the front app, or of `processID`.
    /// The app is asked directly first. The system-wide query is only a fallback, because it can fail
    /// for every app at once (kAXErrorCannotComplete) while each app still answers for itself.
    private static func focusedElement(processID: pid_t? = nil, timeout: Float? = nil) -> AXUIElement? {
        guard !IsSecureEventInputEnabled() else { return nil }
        let pid = processID ?? NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let pid, let element = focusedElement(of: AXUIElementCreateApplication(pid), timeout: timeout) {
            return element
        }
        guard processID == nil else { return nil }
        return focusedElement(of: AXUIElementCreateSystemWide(), timeout: timeout)
    }

    private static func focusedElement(of container: AXUIElement, timeout: Float?) -> AXUIElement? {
        if let timeout { AXUIElementSetMessagingTimeout(container, timeout) }
        var focusedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(container, kAXFocusedUIElementAttribute as CFString, &focusedValue) == .success,
              let focusedValue, CFGetTypeID(focusedValue) == AXUIElementGetTypeID() else { return nil }
        let element = unsafeDowncast(focusedValue, to: AXUIElement.self)
        if let timeout { AXUIElementSetMessagingTimeout(element, timeout) }
        return element
    }

    private static let preparedProcesses = OSAllocatedUnfairLock(initialState: Set<pid_t>())

    /// Electron apps (Slack, Claude, Teams, Notion, VS Code) build their Accessibility tree only after
    /// an assistive app asks for it, and the tree takes about a second to appear. Mumla asks when an
    /// app comes to the front, so its text fields can be found by the time the user dictates.
    /// Other apps ignore the attribute.
    static func prepareAccessibility(processID: pid_t) {
        guard AccessibilityPermission.isTrusted, processID != getpid(),
              preparedProcesses.withLock({ $0.insert(processID).inserted }) else { return }
        let app = AXUIElementCreateApplication(processID)
        AXUIElementSetMessagingTimeout(app, 0.25)
        _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    /// Prepares the front app now and every app that comes to the front later.
    static func prepareActivatedApps() -> NSObjectProtocol {
        if let front = NSWorkspace.shared.frontmostApplication { prepareAccessibility(processID: front.processIdentifier) }
        return NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            prepareAccessibility(processID: app.processIdentifier)
        }
    }

    static func acceptsPaste(role: String?, enabled: Bool?, editable: Bool?) -> Bool {
        guard enabled != false, editable != false else { return false }
        if isEditableTextRole(role) { return true }
        return editable == true && (role == "AXGroup" || role == "AXWebArea")
    }

    private static func isEditableTextRole(_ role: String?) -> Bool {
        switch role {
        case "AXTextField", "AXTextArea", "AXComboBox":
            return true
        default:
            return false
        }
    }

    private static func stringAttribute(_ attribute: String, from element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard result == .success else {
            return nil
        }
        return value as? String
    }

    private static func textValue(from element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value)
        if result == .success {
            if let text = value as? String { return text }
            if let attributedText = value as? NSAttributedString { return attributedText.string }
        }

        // Rich editors can expose text-range APIs without exposing AXValue.
        var countValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXNumberOfCharactersAttribute as CFString, &countValue) == .success,
              let countValue, CFGetTypeID(countValue) == CFNumberGetTypeID(),
              let count = countValue as? Int else { return nil }
        guard !IsSecureEventInputEnabled(), AccessibilityPermission.isTrusted,
              let current = focusedElement(), CFEqual(current, element),
              inspect(element: current) == .editableText else { return nil }
        return textValue(characterCount: count) { requestedRange in
            var range = requestedRange
            guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
            var textValue: CFTypeRef?
            guard AXUIElementCopyParameterizedAttributeValue(
                element, kAXStringForRangeParameterizedAttribute as CFString, parameter, &textValue
            ) == .success else { return nil }
            return textValue as? String
        }
    }

    static func textValue(characterCount: Int, readRange: (CFRange) -> String?) -> String? {
        guard characterCount >= 0, characterCount <= 1_000_000 else { return nil }
        // Empty rich editors can report zero characters but reject a zero-length range query.
        guard characterCount > 0 else { return "" }
        return readRange(CFRange(location: 0, length: characterCount))
    }
}

struct FocusedTextTargetSnapshot {
    let element: AXUIElement
    let processID: pid_t
}

import ApplicationServices

enum AccessibilityInjector {
    static func insertText(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let systemWide = AXUIElementCreateSystemWide()
        var focusedValue: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedValue)
        guard result == .success, let focused = focusedValue else { return false }
        let focusedElement = unsafeBitCast(focused, to: AXUIElement.self)
        let setResult = AXUIElementSetAttributeValue(focusedElement, kAXValueAttribute as CFString, text as CFTypeRef)
        return setResult == .success
    }
}

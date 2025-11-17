@preconcurrency import ApplicationServices
import AppKit

@MainActor
enum AccessibilityPermission {
    static func promptIfNeeded() {
        if AXIsProcessTrusted() {
            return
        }
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options: NSDictionary = [key: true]
        let trusted = AXIsProcessTrustedWithOptions(options)
        if !trusted {
            NSLog("Accessibility permission is required for OpenTranscribe to paste text automatically.")
        }
    }

    static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

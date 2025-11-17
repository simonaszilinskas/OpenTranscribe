import AppKit
import Darwin

@MainActor
final class PasteService {
    enum PasteError: LocalizedError {
        case emptyText
        case accessibilityFailure

        var errorDescription: String? {
            switch self {
            case .emptyText:
                return "No text was generated to paste."
            case .accessibilityFailure:
                return "Unable to simulate the paste keystroke."
            }
        }
    }

    func paste(text: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw PasteError.emptyText }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(trimmed, forType: .string)

        usleep(50_000)

        guard let source = CGEventSource(stateID: .hidSystemState) else {
            throw PasteError.accessibilityFailure
        }

        let keyCode: CGKeyCode = 9 // "v" key
        let flags: CGEventFlags = .maskCommand

        if let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true) {
            keyDown.flags = flags
            keyDown.post(tap: .cghidEventTap)
        }

        if let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) {
            keyUp.flags = flags
            keyUp.post(tap: .cghidEventTap)
        }
    }
}

import AppKit

enum DictationState: Equatable {
    case idle
    case recording
    case processing
    case error

    var tintColor: NSColor {
        switch self {
        case .idle:
            return NSColor.controlAccentColor
        case .recording:
            return NSColor.systemRed
        case .processing:
            return NSColor.systemOrange
        case .error:
            return NSColor.systemYellow
        }
    }

    var fallbackTitle: String {
        switch self {
        case .idle:
            return "OT"
        case .recording:
            return "OT*"
        case .processing:
            return "OT~"
        case .error:
            return "OT!"
        }
    }

    private var symbolName: String {
        switch self {
        case .idle:
            return "waveform"
        case .recording:
            return "record.circle"
        case .processing:
            return "hourglass"
        case .error:
            return "exclamationmark.triangle"
        }
    }

    var symbolImage: NSImage? {
        NSImage(systemSymbolName: symbolName, accessibilityDescription: "OpenTranscribe status")
    }
}

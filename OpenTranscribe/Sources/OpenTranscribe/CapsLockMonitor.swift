import AppKit

final class CapsLockMonitor {
    typealias Callback = (Bool) -> Void

    var onStateChange: Callback?

    private var monitor: Any?
    private var currentState: Bool = CapsLockMonitor.isCapsLockActive()

    func start() {
        guard monitor == nil else { return }
        currentState = Self.isCapsLockActive()
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handle(event)
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    private func handle(_ event: NSEvent) {
        let newState = event.modifierFlags.contains(.capsLock)
        guard newState != currentState else { return }
        currentState = newState
        onStateChange?(newState)
    }

    private static func isCapsLockActive() -> Bool {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        return flags.contains(.maskAlphaShift)
    }

    deinit {
        stop()
    }
}

import AppKit
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let audioRecorder = AudioRecorder()
    private let pasteService = PasteService()
    private let transcriptionService = TranscriptionService()
    private let capsLockMonitor = CapsLockMonitor()

    private var window: NSWindow?
    private var recordButton: NSButton?
    private var statusLabel: NSTextField?
    private var transcriptView: NSTextView?
    private var accessibilityButton: NSButton?
    private var intendedPastePID: pid_t?

    private var state: DictationState = .idle
    private var transcriptionTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupWindow()
        AccessibilityPermission.promptIfNeeded()
        NotificationService.requestAuthorization()
        setupCapsLockMonitor()
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.audioRecorder.ensurePermission()
            } catch {
                self.handle(error, detail: "Microphone permission is required.")
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        transcriptionTask?.cancel()
        capsLockMonitor.stop()
        audioRecorder.discardRecording()
    }

    private func setupWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 220),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "OpenTranscribe"

        let button = NSButton(title: "Start Dictation", target: self, action: #selector(toggleRecording))
        button.bezelStyle = .rounded
        button.font = .systemFont(ofSize: 18, weight: .semibold)
        button.translatesAutoresizingMaskIntoConstraints = false
        recordButton = button

        let label = NSTextField(labelWithString: "Click the button and start speaking. Caps Lock toggles dictation.")
        label.font = .systemFont(ofSize: 14)
        label.alignment = .center
        label.lineBreakMode = .byWordWrapping
        label.translatesAutoresizingMaskIntoConstraints = false
        statusLabel = label

        let accessibilityButton = NSButton(title: "Enable Accessibility Access", target: self, action: #selector(openAccessibilitySettings))
        accessibilityButton.bezelStyle = .rounded
        accessibilityButton.isHidden = AccessibilityPermission.isTrusted()
        accessibilityButton.translatesAutoresizingMaskIntoConstraints = false
        self.accessibilityButton = accessibilityButton

        let transcriptView = NSTextView()
        transcriptView.isEditable = false
        transcriptView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        transcriptView.backgroundColor = NSColor.textBackgroundColor
        transcriptView.string = "Transcribed text will appear here."
        self.transcriptView = transcriptView

        let scrollView = NSScrollView()
        scrollView.borderType = .bezelBorder
        scrollView.documentView = transcriptView
        scrollView.hasVerticalScroller = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView(views: [button, label, accessibilityButton, scrollView])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        let contentView = NSView(frame: window.contentView?.bounds ?? .zero)
        contentView.addSubview(stack)
        window.contentView = contentView

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 220),
            label.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.9),
            accessibilityButton.widthAnchor.constraint(equalToConstant: 240),
            scrollView.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.9),
            scrollView.heightAnchor.constraint(equalToConstant: 120)
        ])

        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    @objc private func toggleRecording() {
        if state == .recording {
            finishRecording()
        } else {
            beginRecording(triggeredByCapsLock: false)
        }
    }

    private func beginRecording(triggeredByCapsLock: Bool) {
        guard state == .idle else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.audioRecorder.ensurePermission()
                _ = try self.audioRecorder.startRecording()
                self.intendedPastePID = self.frontmostNonSelfPID()
                let detail = triggeredByCapsLock ?
                    "Caps Lock is ON — speak now and turn it off to stop." :
                    "Recording… click stop when you're done speaking."
                self.updateState(.recording, detail: detail)
            } catch {
                self.handle(error, detail: "Microphone unavailable.")
            }
        }
    }

    private func finishRecording() {
        guard state == .recording else { return }
        let fileURL = audioRecorder.stopRecording()
        updateState(.processing, detail: "Transcribing audio…")

        guard let fileURL else {
            updateState(.idle, detail: "Ready.")
            return
        }

        enqueueTranscription(for: fileURL)
    }

    private func enqueueTranscription(for url: URL) {
        transcriptionTask?.cancel()
        let service = transcriptionService
        transcriptionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let transcript = try await service.transcribeFile(at: url)
                await self.handleTranscriptionResult(transcript, sourceURL: url)
            } catch {
                self.audioRecorder.removeFile(at: url)
                self.handle(error, detail: "Transcription failed.")
            }
        }
    }

    private func handleTranscriptionResult(_ transcript: String, sourceURL: URL) async {
        audioRecorder.removeFile(at: sourceURL)
        guard !transcript.isEmpty else {
            transcriptView?.string = "No speech detected."
            updateState(.idle, detail: "Click the button and start speaking.")
            return
        }

        transcriptView?.string = transcript
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(transcript, forType: .string)
        var insertedAutomatically = false

        if AccessibilityPermission.isTrusted(), AccessibilityInjector.insertText(transcript) {
            insertedAutomatically = true
        } else {
            do {
                activateIntendedApplicationIfNeeded()
                try await Task.sleep(nanoseconds: 50_000_000)
                try pasteService.paste(text: transcript)
                insertedAutomatically = true
            } catch {
                NSLog("OpenTranscribe paste error: \(error.localizedDescription)")
            }
        }

        if insertedAutomatically {
            updateState(.idle, detail: "Transcription shown below and inserted automatically.")
            accessibilityButton?.isHidden = true
        } else {
            accessibilityButton?.isHidden = false
            updateState(.idle, detail: "Transcription shown below. Text copied to clipboard.")
        }

        NotificationService.showTranscriptReady(transcript)
    }

    private func updateState(_ newState: DictationState, detail: String) {
        state = newState
        recordButton?.title = newState == .recording ? "Stop Dictation" : "Start Dictation"
        recordButton?.isEnabled = newState != .processing
        statusLabel?.stringValue = detail
    }

    private func handle(_ error: Error, detail: String) {
        NSLog("OpenTranscribe error: \(error.localizedDescription)")
        updateState(.error, detail: detail)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await MainActor.run {
                guard let self else { return }
                self.updateState(.idle, detail: "Click the button and start speaking.")
            }
        }
    }

    @objc private func openAccessibilitySettings() {
        AccessibilityPermission.openSettings()
    }

    private func setupCapsLockMonitor() {
        capsLockMonitor.onStateChange = { [weak self] isOn in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if isOn {
                    self.beginRecording(triggeredByCapsLock: true)
                } else if self.state == .recording {
                    self.finishRecording()
                }
            }
        }
        capsLockMonitor.start()
    }

    private func frontmostNonSelfPID() -> pid_t? {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != currentPID else {
            return nil
        }
        return app.processIdentifier
    }

    private func activateIntendedApplicationIfNeeded() {
        guard let pid = intendedPastePID, pid != ProcessInfo.processInfo.processIdentifier else { return }
        guard let app = NSRunningApplication(processIdentifier: pid) else { return }
        app.activate(options: [.activateIgnoringOtherApps])
    }
}

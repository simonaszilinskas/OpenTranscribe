import AVFoundation

@MainActor
final class AudioRecorder: NSObject {
    enum RecorderError: LocalizedError {
        case permissionDenied
        case alreadyRecording
        case failedToStart

        var errorDescription: String? {
            switch self {
            case .permissionDenied:
                return "Microphone permission was denied."
            case .alreadyRecording:
                return "Recording already in progress."
            case .failedToStart:
                return "Unable to start recording."
            }
        }
    }

    private var recorder: AVAudioRecorder?
    private var activeFileURL: URL?
    private var hasPermission = false
    private lazy var recordingsFolder: URL = {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OpenTranscribeRecordings", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }()

    func ensurePermission() async throws {
        if hasPermission { return }

        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            hasPermission = true
        case .denied, .restricted:
            throw RecorderError.permissionDenied
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            guard granted else {
                throw RecorderError.permissionDenied
            }
            hasPermission = true
        @unknown default:
            throw RecorderError.permissionDenied
        }
    }

    func startRecording() throws -> URL {
        guard recorder == nil else { throw RecorderError.alreadyRecording }
        let fileURL = recordingsFolder.appendingPathComponent("clip-\(UUID().uuidString).wav")
        let recorder = try AVAudioRecorder(url: fileURL, settings: recordingSettings)
        recorder.prepareToRecord()
        guard recorder.record() else { throw RecorderError.failedToStart }
        activeFileURL = fileURL
        self.recorder = recorder
        return fileURL
    }

    func stopRecording() -> URL? {
        guard let recorder else { return nil }
        recorder.stop()
        self.recorder = nil
        let fileURL = activeFileURL
        activeFileURL = nil
        return fileURL
    }

    func discardRecording() {
        recorder?.stop()
        recorder = nil
        removeFile(at: activeFileURL)
        activeFileURL = nil
    }

    func removeFile(at url: URL?) {
        guard let url else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private var recordingSettings: [String: Any] {
        [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
    }
}

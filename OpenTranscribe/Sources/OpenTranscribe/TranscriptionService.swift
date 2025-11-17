import CoreML
import Foundation
@preconcurrency import WhisperKit

actor TranscriptionService {
    enum ServiceError: LocalizedError {
        case missingResult

        var errorDescription: String? {
            switch self {
            case .missingResult:
                return "No transcription result was returned."
            }
        }
    }

    private var whisperKit: WhisperKit?
    private let decodeOptions = DecodingOptions(
        verbose: false,
        task: .transcribe,
        language: "en",
        withoutTimestamps: true,
        wordTimestamps: false,
        suppressBlank: true,
        supressTokens: nil,
        compressionRatioThreshold: 2.0,
        logProbThreshold: -1.0,
        noSpeechThreshold: 0.8,
        concurrentWorkerCount: 1
    )

    func transcribeFile(at url: URL) async throws -> String {
        let engine = try await prepareEngine()
        let results = await engine.transcribe(audioPaths: [url.path], decodeOptions: decodeOptions)
        guard
            let maybeSegments = results.first,
            let transcriptSegments = maybeSegments
        else {
            throw ServiceError.missingResult
        }

        let text = transcriptSegments
            .map { $0.text }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return text
    }

    private func prepareEngine() async throws -> WhisperKit {
        if let whisperKit {
            return whisperKit
        }

        let computeOptions = ModelComputeOptions(
            melCompute: .cpuAndNeuralEngine,
            audioEncoderCompute: .cpuAndNeuralEngine,
            textDecoderCompute: .cpuAndNeuralEngine,
            prefillCompute: .cpuOnly
        )

        let config = WhisperKitConfig(
            model: ModelVariant.tiny.description,
            computeOptions: computeOptions,
            verbose: true,
            logLevel: .info,
            prewarm: false,
            load: true,
            download: true
        )

        let engine = try await WhisperKit(config)
        whisperKit = engine
        return engine
    }
}

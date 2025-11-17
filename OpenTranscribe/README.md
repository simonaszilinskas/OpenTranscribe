# OpenTranscribe (Minimal Preview)

OpenTranscribe is a privacy-first macOS desktop app. Click a single button or flip Caps Lock to record, let it transcribe locally with WhisperKit, and the resulting text is pasted at your cursor while also appearing in the app.

This is an intentionally minimalist implementation meant to emphasize readability and make debugging easy. The entire flow is synchronous and heavily logged so that each step can be verified in isolation.

## Features

- Minimal window with a big "Start Dictation" button
- Optional hands-free mode: turn Caps Lock on to record, turn it off to finish
- AVAudioRecorder captures 16 kHz mono WAV files in your temporary directory
- WhisperKit downloads and runs the **tiny** model (the smallest available) for lowest latency
- Clipboard is overwritten with the transcript and `Cmd+V` is simulated to paste it back at your cursor
- Temporary audio files are deleted immediately after transcription
- Status menu shows current state plus a Quit option

## Requirements

- macOS 13+
- Apple Silicon (WhisperKit leverages CoreML/ANE)
- Xcode command line tools with license accepted (`sudo xcodebuild -license accept`)
- Microphone permission and Accessibility permission (prompted on first run)

## Building

```bash
cd OpenTranscribe
swift build -c release
./scripts/package-app.sh release
open build/OpenTranscribe.app
```

The build script bundles `.build/release/OpenTranscribe` together with `Resources/AppBundle/Info.plist` so the resulting app has the required entitlement descriptions (microphone + accessibility) and runs as a background menu bar utility (via `LSUIElement`).

## Debugging Tips

- Logs from the app appear in Console under the "OpenTranscribe" process name. Most failures also surface through the status icon (it switches to the `OT!` badge along with a tooltip).
- Temporary recordings live under `~/Library/Caches/.../OpenTranscribeRecordings`. If something crashes mid-run you can inspect these files manually.
- To reset permissions, remove OpenTranscribe from `System Settings → Privacy & Security → Microphone` and `Accessibility`.
- WhisperKit models are cached under `~/Library/Application Support/com.apple.sdk/` by default. Delete them if you want to force a re-download of the tiny model.

## Code Layout

```
Sources/OpenTranscribe/
├── AppDelegate.swift          # Menu bar lifecycle + orchestration
├── ApplicationState.swift     # Dictation state display helpers
├── AudioRecorder.swift        # AVAudioRecorder wrapper (permission + temp files)
├── Main.swift                 # NSApplication entry point
├── PasteService.swift         # Clipboard write + Cmd+V simulation
├── Permissions.swift          # Accessibility permission helper
└── TranscriptionService.swift # WhisperKit tiny-model transcription actor
```

`Resources/AppBundle/Info.plist` describes permissions and window behavior. `scripts/package-app.sh` keeps the bundling repeatable and makes it obvious where outputs land.

## Next Steps

- Add proper permission onboarding (currently only console/log messaging).
- Optional toggle for auto-clipboard vs. auto-insert behavior.
- Surface WhisperKit download progress to the user and allow cancelling.
- Make the Caps Lock workflow optional/customizable for users who prefer different triggers.

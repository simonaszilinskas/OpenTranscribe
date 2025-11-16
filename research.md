# OpenTranscribe Research

## Problem Statement

Typing is slow. Speaking is 3x faster than typing, but switching to a dedicated dictation app breaks flow. Existing solutions are closed-source and expensive ($19-98), creating a barrier for users who want privacy-respecting, locally-run voice transcription.

Current pain points:
- macOS built-in dictation requires internet, sends audio to Apple servers
- Commercial tools (HoldSpeak, VoiceTypr) work well but are black boxes
- No free, open-source alternative that works universally across all apps
- Users want local processing for privacy but lack accessible options

## User Story

**As a developer writing documentation**, I want to press a hotkey and speak my thoughts, so that text appears at my cursor without switching apps or losing context.

**Workflow**:
1. User is typing in any app (Slack, VS Code, Chrome, Notes)
2. User presses and holds a hotkey (e.g., Option+Space)
3. User speaks while holding the key
4. User releases the key
5. Text appears at cursor position within 1-2 seconds
6. User continues typing or editing

**Success criteria**: Zero context switching, feels like native typing, works offline.

## Minimalist V1 Scope

**Core loop**:
```
Press hotkey → Record audio → Transcribe locally → Paste at cursor → Done
```

**What's included**:
- Global hotkey listener (single hardcoded key combo to start)
- Microphone audio capture to temp file
- Local Whisper transcription (base model, English only)
- Paste transcribed text via clipboard simulation
- Menu bar icon to show status (idle/recording/processing)

**What's excluded** (v1):
- Settings UI
- Multiple language support
- Model selection
- Custom vocabulary
- History/logging
- Formatting options
- File transcription
- Hotkey customization

**Technical stack**:
- Swift + AppKit
- NSEvent global monitor for hotkey
- AVAudioRecorder for audio
- WhisperKit with base model (CoreML optimized)
- CGEvent for paste simulation

**Acceptance criteria**:
- App runs in menu bar
- Hotkey triggers recording indicator
- Audio saves to temp file on key release
- Transcription completes within 2 seconds for 10-second audio
- Text pastes correctly in 5 tested apps (Safari, Chrome, VS Code, Notes, Slack)
- Audio file deleted after transcription
- Memory usage under 200MB during transcription

## V1 Architecture

**File structure**:
```
OpenTranscribe/
├── OpenTranscribe/
│   ├── AppDelegate.swift          # Menu bar setup, app lifecycle
│   ├── HotkeyManager.swift        # NSEvent monitor for Option+Space
│   ├── AudioRecorder.swift        # AVAudioRecorder wrapper
│   ├── TranscriptionService.swift # WhisperKit integration
│   ├── PasteService.swift         # Clipboard + CGEvent paste
│   └── Info.plist                 # Permissions (mic, accessibility)
├── OpenTranscribe.xcodeproj
└── README.md
```

**Key classes**:

1. **AppDelegate**:
   - Create NSStatusItem (menu bar icon)
   - Initialize services
   - Update icon state (idle/recording/processing)

2. **HotkeyManager**:
   - `addGlobalMonitorForEvents(matching: .flagsChanged | .keyDown)`
   - Detect Option+Space press/release
   - Notify delegates on state change

3. **AudioRecorder**:
   - Request mic permission
   - Start/stop recording to temp file
   - Return file URL on completion

4. **TranscriptionService**:
   - Load WhisperKit base model (lazy)
   - Transcribe audio file
   - Return text string

5. **PasteService**:
   - Set clipboard contents
   - Create CGEvent for Cmd+V
   - Post event to active application

**Dependencies** (Swift Package Manager):
- WhisperKit: `https://github.com/argmaxinc/WhisperKit`

## Product Analysis

### HoldSpeak

**Core Function**: Press-and-hold hotkey triggers audio recording, release transcribes and inserts text at cursor.

**Architecture**:
- macOS-only, Apple Silicon exclusive (no Intel support)
- Local Whisper processing (no cloud)
- 5 model sizes: tiny, base, small, medium, large
- 50MB memory footprint, <20MB app size
- 100+ languages with auto-detection

**Pricing**: $19-39 one-time (1-3 licenses), lifetime access, 1 year updates

**Differentiators**:
- Offline-first architecture
- Fast transcription (text appears immediately on key release)
- Custom vocabulary support for names/phrases
- Lightweight resource usage

### VoiceTypr

**Core Function**: Toggle or push-to-talk global hotkey for voice-to-text with formatting options.

**Architecture**:
- Cross-platform (macOS Ventura 13+, Windows 10+)
- Apple Silicon recommended but not required
- Local Whisper processing
- 99+ languages
- Multiple model options (speed vs accuracy tradeoff)
- 4GB RAM minimum

**Pricing**: $35-98 one-time (1-4 devices), lifetime access, 3-day free trial

**Differentiators**:
- 5 formatting modes (casual chat to formal documents)
- Audio/video file transcription (MP3, WAV, M4A, MP4, MOV)
- Transcription history with JSON export
- Productivity tracking (streaks, statistics)
- Cross-platform support

## Key Features Comparison

### What HoldSpeak/VoiceTypr Do Well
1. **Zero friction**: Single hotkey, no app switching
2. **Fast feedback**: Visual indicator during recording, quick transcription
3. **Universal**: Works in every macOS app
4. **Reliable paste**: Text always appears at cursor
5. **Offline-first**: Privacy via local processing

### What OpenTranscribe V1 Replicates
1. Global hotkey listener (Option+Space)
2. Audio capture from microphone
3. Local Whisper transcription (WhisperKit base)
4. Universal text insertion via clipboard paste
5. Offline capability
6. Menu bar presence with status indicators

### What We're NOT Doing (V1)
- Multiple language support (English only)
- Model selection UI (base model hardcoded)
- Custom vocabulary
- Formatting modes
- Transcription history
- File transcription
- Hotkey customization
- Settings window

## Technical Implementation Strategies

### 1. Global Hotkey Implementation

**Primary Approach: CGEventTap**
- Apple-recommended method for macOS 10.15+
- Compatible with App Sandbox
- Check permissions: `CGPreflightListenEventAccess()`
- Request permissions: `CGRequestListenEventAccess()`
- Requires "Input Monitoring" privilege

**Alternative: NSEvent Global Monitor**
- `NSEvent.addGlobalMonitorForEvents(matching: .keyDown)`
- Simpler API but requires accessibility permissions
- Cannot intercept events, only observe

**Required Permissions**:
- Add `NSMicrophoneUsageDescription` to Info.plist
- Request accessibility permissions via `AXIsProcessTrustedWithOptions()`
- For development: Use build script with `tccutil reset Accessibility $PRODUCT_BUNDLE_IDENTIFIER`

**Code Pattern**:
```swift
let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as NSString: true]
let isAppTrusted = AXIsProcessTrustedWithOptions(options as CFDictionary?)
```

### 2. Audio Capture

**AVAudioRecorder Approach** (Simpler):
- Direct microphone recording to file
- No AVAudioSession needed on macOS (iOS-only concept)
- Works on macOS via AVFoundation (available since Lion)
- Minimal code, reliable

**AVAudioEngine + AVAudioFile Approach** (More Flexible):
- Real-time audio processing capabilities
- Can tap audio before writing to disk
- Better for advanced features (noise reduction, VAD)

**Permissions**:
- macOS 10.15+ requires `Privacy - Microphone Usage Description` in Info.plist
- System prompts user automatically on first microphone access

### 3. Whisper Integration

**Option A: WhisperKit (Recommended for Production)**
- Swift package by Argmax: https://github.com/argmaxinc/WhisperKit
- CoreML-optimized for Apple Neural Engine
- 3x faster than CPU-only execution on Apple Silicon
- Built-in model management and HuggingFace integration
- Local OpenAI Audio API server included
- Swift Package Manager integration

**Option B: SwiftWhisper (whisper.cpp wrapper)**
- Wraps ggerganov's whisper.cpp in Swift
- 50% faster than PyTorch CPU on macOS
- Optional CoreML encoder acceleration (additional 3x speedup)
- Requires Release build configuration for full optimization
- Can use precompiled XCFramework
- GitHub: https://github.com/exPHAT/SwiftWhisper

**Option C: OpenAI Whisper API**
- REST API calls to OpenAI
- No local processing overhead
- Requires internet connection
- Usage-based pricing
- Sub-second latency typically
- No model management needed

**Performance Considerations**:
- CoreML conversion takes ~20 minutes first time
- First run on device: ~15 minutes (M1 Mac Mini 16GB)
- Subsequent runs: Real-time or faster
- Debug builds are slow; use Release configuration

**Model Size vs Speed**:
- Tiny: Fastest, lowest accuracy
- Base: Good balance for most use cases
- Small: Better accuracy, still fast
- Medium: High accuracy, slower
- Large: Best accuracy, slowest

### 4. Universal Text Insertion

**CGEvent Simulation Approach** (Most Reliable):
1. Copy transcribed text to pasteboard: `NSPasteboard.general.setString(text, forType: .string)`
2. Simulate Cmd+V keypress using CGEvent
3. Post to `CGEventTapLocation.cghidEventTap`

**Code Pattern**:
```swift
// Set clipboard
NSPasteboard.general.clearContents()
NSPasteboard.general.setString(transcribedText, forType: .string)

// Create Cmd+V event
let keyCode: CGKeyCode = 0x09 // V key
let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true)
event?.flags = .maskCommand
event?.post(tap: .cghidEventTap)
```

**Requirements**:
- Accessibility permissions
- Works in sandbox
- Compatible with all applications (universal)
- Simulates physical keyboard input

**Alternative: Typing Simulation**:
- Character-by-character CGEvent creation
- More complex (requires keycode mapping)
- Handles special characters better
- Slower for long text

### 5. macOS App Architecture Options

**Option A: Native AppKit (Swift)**
- Full macOS integration
- Menu bar app (NSStatusItem)
- Best performance
- Most control over system APIs

**Option B: SwiftUI**
- Modern declarative UI
- Can use AppKit for system integration
- Good for settings/preferences UI
- Menu bar support via AppKit bridge

**Option C: Electron (if cross-platform later)**
- JavaScript/TypeScript
- Cross-platform code sharing
- Larger app size
- More complexity for system permissions

**Recommended Stack**:
- Swift + AppKit for core functionality
- SwiftUI for preferences/settings window
- Menu bar app (no dock icon)
- Launch at login option

## Implementation Strategy

### V1: Absolute Minimum (Ship Fast)

**Single file app structure**:
- `main.swift`: Entry point, menu bar setup
- `AudioRecorder.swift`: AVAudioRecorder wrapper
- `TranscriptionService.swift`: WhisperKit integration
- `HotkeyListener.swift`: NSEvent monitor
- `PasteService.swift`: Clipboard + CGEvent paste

**Hardcoded defaults**:
- Hotkey: Option+Space (no customization)
- Model: WhisperKit base (English only)
- Audio: 16kHz mono WAV
- No settings, no preferences

**Flow**:
```swift
1. App starts → Load WhisperKit base model → Show menu bar icon
2. User presses Option+Space → Icon changes to red dot → Start recording
3. User releases → Icon changes to spinner → Stop recording
4. Transcribe audio → Copy to clipboard → Simulate Cmd+V → Delete audio file
5. Icon returns to idle → Repeat
```

**Estimated build time**: 3-5 days for experienced Swift dev

**Deferred features** (v2+):
- Settings UI
- Model selection
- Language support beyond English
- Hotkey customization
- History
- Error UI (just log to console for v1)

## Critical Technical Decisions (V1)

### 1. Whisper Model
- **Decision**: WhisperKit base model only
- Hardcoded, no selection UI
- English-only to start
- Models lazy-load on first use

### 2. CoreML Optimization
- **Decision**: Always use CoreML on Apple Silicon
- No CPU fallback for v1 (require Apple Silicon)
- Accept 20-minute first-time conversion
- Document this requirement clearly

### 3. Hotkey
- **Decision**: Option+Space, hardcoded
- No conflicts with Spotlight (Cmd+Space) or other system shortcuts
- v2 can add customization

### 4. Audio Format
- **Decision**: 16kHz, mono, WAV to temp file
- `FileManager.default.temporaryDirectory`
- Delete immediately after transcription
- No in-memory buffer for simplicity

### 5. Text Insertion
- **Decision**: Clipboard + Cmd+V simulation
- Do NOT preserve previous clipboard (v1 simplification)
- 50ms delay before paste event
- User accepts clipboard will be overwritten

## Security & Privacy Considerations

1. **Permissions**: Clearly explain why each permission is needed (mic, accessibility)
2. **Data Retention**: Delete audio files immediately after transcription
3. **Transcript Storage**: Make history opt-in, stored locally only
4. **API Keys**: Use macOS Keychain for storage if supporting OpenAI API
5. **Code Signing**: Required for distribution outside App Store
6. **Notarization**: Required for macOS 10.15+ distribution

## Distribution Considerations

**Direct Download** (like HoldSpeak/VoiceTypr):
- No App Store restrictions
- Can request accessibility permissions freely
- Requires code signing + notarization
- Handle licensing manually
- Update mechanism needed (Sparkle framework)

**Mac App Store**:
- Sandbox restrictions more limiting
- Entitlements required for accessibility
- Apple handles updates/licensing
- 30% commission
- Stricter review process

**Recommendation**: Start with direct download, consider App Store later.

## Why Open Source Matters

1. **Free as in freedom**: Users can audit code, verify privacy claims
2. **Free as in beer**: No $19-98 purchase barrier
3. **No license limits**: Install on unlimited devices
4. **Community-driven**: Features driven by real user needs, not monetization
5. **Learning resource**: Others can study the implementation
6. **Fork-friendly**: Developers can customize for specific workflows
7. **Longevity**: Won't disappear if maintainer stops working on it

**V1 positioning**: "The open-source HoldSpeak alternative. Press a key, speak, get text. That's it."

## V1 Development Roadmap

### Week 1: Core Functionality
1. **Day 1**: Xcode project setup, menu bar boilerplate
2. **Day 2**: NSEvent global monitor for Option+Space, visual feedback (icon changes)
3. **Day 3**: AVAudioRecorder integration, save to temp file on key release
4. **Day 4**: WhisperKit integration, transcribe temp file, log output
5. **Day 5**: Clipboard paste simulation, test in 5 apps

### Week 2: Polish & Testing
6. **Day 1**: Error handling (mic permission, transcription failures)
7. **Day 2**: Icon states (idle/recording/processing)
8. **Day 3**: Memory profiling, optimize if needed
9. **Day 4**: Test on clean Mac (permissions flow)
10. **Day 5**: README, build instructions, open source release

### Post-V1
- Gather user feedback
- Monitor GitHub issues for bug reports
- Plan v2 features based on actual usage patterns
- Consider: hotkey customization, multi-language, settings UI

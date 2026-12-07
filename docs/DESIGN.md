# Design notes

Implementation notes for Oatmeal: how the pieces fit together and the platform details that shaped
them. The README has the overview; this file has the detail.

## Product principles

- **Local by default.** On-device transcription and titling. The only cloud backend (Deepgram) is
  opt-in and bring-your-own-key.
- **Audio retention is the user's choice.** Keep audio never / 30 days / forever (default: forever,
  chosen at first-run onboarding). With "never", audio goes to the transcribers and is discarded; only
  text is saved. A first-run notice covers participant consent, and the menu bar shows a recording
  indicator while capturing.
- **Plain files.** Each meeting is a folder of human-readable files. No database.
- **Pluggable engines.** Transcription and title generation sit behind protocols, so engines can be
  swapped and faked in tests.

## Data flow

```
Mic (AVAudioEngine, voice processing)  ──► transcriber "me"   ──┐
              └──────────────────────► Recorder (me.m4a)        │
System audio (Core Audio process tap)  ──► transcriber "them" ──┤
              └──────────────────────► Recorder (them.m4a)      │
                                                                ▼
                         TranscriptStore (ordered segments, volatile + final)
                                         │                      │
                        TranscriptPersistence             MeetingTitler
                        (transcript.jsonl)                (meta.json title)
```

## Modules (`Sources/Oatmeal/`)

- `Audio/` - `MicCapture` (voice-processed `AVAudioEngine` input) and `SystemAudioCapture` (Core Audio
  process tap inside a private aggregate device, read through an IOProc) both implement
  `AudioCaptureSource` and publish `AudioChunk`s on an `AsyncStream`, stamped with host time. Real-time
  callbacks only copy into a lock-free `AudioRingBuffer`; `AudioRingDrainer` moves data off-thread.
  `Recorder` writes one AAC file per stream. `CaptureController` wires sources to levels, recorder and
  transcription.
- `Transcription/` - `TranscriptionEngine` protocol (`start(locale:)`, `feed`, `finish`) with
  `AppleSpeechEngine` (`SpeechAnalyzer` + `SpeechTranscriber`) and `DeepgramEngine` (streaming
  websocket). `AudioFormatConverter` converts to whatever format the engine wants. `Retranscriber` replays
  saved audio through any engine.
- `Transcript/` - `TranscriptSegment`, `TranscriptStore` (`@Observable`; merges both streams, replaces
  volatile text with final text), `TranscriptionSession` (one transcriber per stream), `MeetingClock`.
- `Storage/` - `MeetingRepository` (folder layout, trash, listing), `MeetingLibrary` (observable list for
  the UI), `TranscriptLog` / `TranscriptPersistence` (append-only JSONL), `RetentionSweeper`.
- `Playback/` - `MeetingPlayer`: `AVPlayer` over an `AVMutableComposition` of both tracks aligned by
  their start offsets; per-track mute/solo, 1x / 1.5x / 2x; transcript lines seek and highlight.
- `CallDetection/` - polls which processes are using the microphone via Core Audio, matches them to a
  catalog of call apps, and offers to start (or stop) recording.
- `Calendar/`, `Suggestions/` - EventKit lookups to name meetings and suggest starting, plus the small
  floating popup panel.
- `Titles/` - `MeetingTitler` and `AppleFoundationTitleGenerator` (Foundation Models, on device).
- `UI/`, `Settings/`, `Permissions/`, `App/` - SwiftUI views, settings stores (UserDefaults, Keychain for
  the Deepgram key), permission state, app entry point.

## On-disk layout

`~/Documents/Oatmeal/<yyyy-MM-dd HHmm> <title>/`

| File | Contents |
| --- | --- |
| `meta.json` | title, start/end, locale, engines used, attendees, per-stream start offsets |
| `transcript.jsonl` | one finalized segment per line, appended as segments finalize |
| `scratch.md` | what the user typed during the meeting |
| `me.m4a`, `them.m4a` | only when audio retention is on; removed by the sweeper on expiry |

## macOS details that matter

- **Permissions.** `NSMicrophoneUsageDescription` and `NSAudioCaptureUsageDescription` are required;
  process taps need macOS 14.2+, and `SpeechAnalyzer` needs macOS 26.
- **Echo.** Without voice processing on the mic, speaker output is transcribed twice (as "them" and
  again as "me"). Voice processing stays on, and ducking of other apps' audio is turned down.
- **Formats.** Every buffer is converted with `AVAudioConverter` to the engine's preferred format;
  nothing assumes a sample rate or channel count.
- **Locales.** Locales come from `SpeechTranscriber.supportedLocales` (`SpeechLocaleCatalog`) rather than
  constructing `Locale(identifier:)`, which causes equality mismatches.
- **Model assets.** Speech assets are installed through `AssetInventory` before a meeting starts, with
  progress shown in the UI on first run.
- **Real-time threads.** IOProc and tap callbacks must not allocate, lock or use Swift concurrency.
- **One clock.** Mic and system streams start at slightly different moments, so every timestamp
  (buffers, segments, recording starts) is converted to seconds since meeting start from the same host
  clock. Otherwise playback and transcript drift apart.
- **Code signing.** macOS ties mic and system-audio permissions to the code signature. Sign with a stable
  Apple Development identity (`Config/Local.xcconfig`); ad-hoc signing re-prompts after every rebuild.
- `SpeechTranscriber` is not available in the Simulator; it needs a real Mac.

## Conventions

- Swift 6, strict concurrency. Engines are actors; UI state is `@Observable` on the main actor.
- Small files, one type per file. No force-unwraps outside tests.
- Every engine gets a protocol plus a fake for tests.
- Logging through `os.Logger` (subsystem = bundle id, category = module). Transcript text is never
  logged at `.default` level or above.
- Secrets live in the Keychain only.

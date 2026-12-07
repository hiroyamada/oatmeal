# Oatmeal

A macOS menu-bar meeting recorder and transcriber. It captures your microphone and the system audio of
a call (no bot joins), transcribes both sides live on your Mac with Apple's speech framework, and keeps
the transcript next to your own scratch notes. Past meetings are plain folders you can play back and re-transcribe. Written in Swift 6 with SwiftUI.

<!-- Screenshot placeholder: add a capture of the meeting window to docs/ and link it here. -->

## Features

- **Two-stream capture.** Microphone ("Me", voice processing on to cancel echo) and system audio
  ("Them", via a Core Audio process tap that excludes the app itself), with live level meters.
- **Live on-device transcription** using `SpeechAnalyzer` / `SpeechTranscriber`: grey volatile text that
  turns final, labeled Me / Them, with a locale picker and first-run model download.
- **Optional cloud engine.** Deepgram Nova-3 over a streaming websocket, bring-your-own-key (stored in the
  Keychain). Off by default; audio only leaves the Mac if you choose it.
- **Plain-file storage.** One folder per meeting with `meta.json`, `transcript.jsonl` (appended as
  segments finalize, so a crash loses at most the in-flight sentence) and `scratch.md`.
- **Audio retention and playback.** Optionally keep per-stream AAC audio (never / 30 days / forever, with a
  sweeper that runs on launch). Play both tracks in sync with mute/solo and 1x/1.5x/2x speed; click a
  transcript line to seek and follow along as it plays.
- **Re-transcribe** a past meeting from its saved audio with the currently selected engine.
- **Meeting detection.** Offers to start when a known call app (Zoom, Teams, FaceTime, Slack, Discord,
  Webex, or a browser) begins using the microphone, and can stop when the call ends. Also suggests
  starting when a calendar event begins, via EventKit.
- **Auto-titling.** Names meetings from the calendar event, or after you stop, from the transcript and
  your notes using Apple's on-device Foundation Models.

## Architecture

```mermaid
flowchart LR
    Mic[Mic capture<br/>AVAudioEngine + voice processing] --> TMe[Transcriber: me]
    Sys[System audio capture<br/>Core Audio process tap] --> TThem[Transcriber: them]
    Mic --> Rec[Recorder]
    Sys --> Rec
    TMe --> Store[TranscriptStore]
    TThem --> Store
    Store --> Log[transcript.jsonl]
    Rec --> Audio[me.m4a / them.m4a]
    Store --> Titler[MeetingTitler<br/>on-device model]
    Titler --> Meta[meta.json]
    Det[Call detection +<br/>calendar suggestions] -->|start / stop| App[AppState]
    App --> Mic
    App --> Sys
    Audio --> Player[MeetingPlayer]
    Log --> Player
```

`AppState` owns the recording lifecycle. `CaptureController` starts the two capture sources, each of
which publishes timestamped `AudioChunk`s on an `AsyncStream`. Every chunk is fanned out to a
`TranscriptionEngine` (one per stream) and, if retention is on, to the `Recorder`. Engines emit
volatile and final `TranscriptEvent`s that `TranscriptStore` merges into one ordered transcript; final
segments are appended to disk. Everything is stamped on one shared meeting clock, which is what lets
playback, transcript and saved audio line up. More detail is in [docs/DESIGN.md](docs/DESIGN.md).

## Key technical decisions

- **Process tap instead of a virtual audio driver.** System audio comes from a Core Audio process tap
  inside a private aggregate device, so there is no driver to install and no meeting bot. The tradeoff is a
  macOS 14.2+ requirement and a system-audio permission prompt.
- **Voice processing on the mic.** Without echo cancellation, speaker output is transcribed twice, once
  as Them and once as Me. The cost is a different input format and some audio-ducking behavior to manage.
- **Real-time-safe audio path.** IOProc and tap callbacks only copy into a preallocated lock-free
  single-producer/single-consumer ring buffer (`AudioRingBuffer`, built on `Synchronization.Atomic`); a
  drainer hops off the real-time thread. On overflow it drops the newest samples and counts them, which keeps
  the producer wait-free.
- **One clock.** Mic and system streams start at different moments, so every timestamp is converted to
  seconds since meeting start from the same host time. Per-stream offsets are saved in `meta.json` and
  reused for playback alignment and re-transcription.
- **Engines behind protocols.** `TranscriptionEngine`, `AudioCaptureSource`, `CalendarService`,
  `MeetingTitleGenerating` and the model preparer all have fakes, so the capture, transcription, detection
  and titling logic is tested without a microphone, a call or a network. Call and call-end detection are
  pure state machines fed one snapshot per poll.
- **Plain files over a database.** Human-readable folders are easy to inspect, back up and delete, and an
  append-only JSONL log gives cheap crash safety. The tradeoff is no indexing or full-text search.
- **Privacy defaults.** On-device speech and titling, secrets only in the Keychain, no transcript text in
  logs, and the cloud engine is explicit opt-in. Retention is the user's choice and is asked at onboarding
  along with a participant-consent notice.
- **Swift 6 strict concurrency.** Engines are actors, UI state is `@Observable` on the main actor, and the
  one `@unchecked Sendable` type (the ring buffer) documents its single-producer/single-consumer invariant.
- **XcodeGen as the source of truth.** `project.yml` defines the project; `Oatmeal.xcodeproj`, `Info.plist`
  and the entitlements file are generated and git-ignored, which avoids `.pbxproj` merge noise.

## Requirements

- macOS 26 (Tahoe) on Apple Silicon (required for `SpeechAnalyzer`)
- Xcode 26
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- An Apple Development signing identity (recommended: macOS ties mic and system-audio permissions to the
  code signature, so ad-hoc builds re-prompt after every rebuild)

## Build, run, test

```bash
cp Config/Local.xcconfig.example Config/Local.xcconfig   # set DEVELOPMENT_TEAM to your Team ID
xcodegen generate

xcodebuild -scheme Oatmeal -configuration Debug -destination 'platform=macOS' -derivedDataPath build build
xcodebuild -scheme Oatmeal -destination 'platform=macOS' -derivedDataPath build test
open build/Build/Products/Debug/Oatmeal.app
```

If you just want to compile and run the tests without a signing identity, append
`CODE_SIGNING_ALLOWED=NO` to the `xcodebuild` commands. The app is a menu-bar item (no Dock icon); use it
to Start / Stop and open the meeting window. Permission prompts for the microphone, system audio and
calendar appear on first use; reset them with `tccutil reset Microphone dev.oatmeal.Oatmeal` and
`tccutil reset AudioCapture dev.oatmeal.Oatmeal`.

While capturing, a debug option writes each stream to `me.wav` / `them.wav` under `$TMPDIR` so you can
check what each side sounds like.

The test suite (Swift Testing) covers the ring buffer, level meter, format conversion, transcript merging,
the transcription session, storage and retention, playback composition, call and call-end detection,
calendar suggestions, title generation and the Deepgram protocol, all against fakes.

## Project layout

```
project.yml            XcodeGen definition (source of truth for the Xcode project)
Config/                shared xcconfig; Local.xcconfig (git-ignored) holds your Team ID
Sources/Oatmeal/
  App/                 entry point, AppState (lifecycle), app delegate
  Audio/               mic + system capture, ring buffer, recorder, level meters
  Transcription/       engine protocol, Apple Speech and Deepgram engines, re-transcription
  Transcript/          segments, store, per-meeting session, meeting clock
  Storage/             meeting folders, JSONL log, retention sweeper
  Playback/            synced two-track player
  CallDetection/       call-app detection and call-end detection
  Calendar/ Suggestions/   EventKit lookups and the start-suggestion popup
  Titles/              on-device meeting titles
  UI/ Settings/ Permissions/ Logging/
Tests/OatmealTests/    unit tests and fakes
docs/DESIGN.md         implementation notes
```

## Status and limitations

A working personal project, not a released product.

- Requires macOS 26 and Apple Silicon; not sandboxed, not signed or notarized for distribution.
- Speaker labels are only Me / Them; there is no diarization within the remote side.
- Apple Speech and Deepgram are the only engines. The live-audio paths (capture, real speech models) are not
  covered by automated tests; they need a real Mac and a real call.
- No full-text search across meetings and no generated meeting notes or summaries.
- Auto-titling needs Apple Intelligence to be available on the Mac.
- Recording calls may require the consent of other participants where you live; that is your
  responsibility.

## License

MIT. See [LICENSE](LICENSE).

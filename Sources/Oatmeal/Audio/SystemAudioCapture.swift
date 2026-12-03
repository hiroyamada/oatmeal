import AudioToolbox
import AVFAudio
import CoreAudio
import Foundation
import os

/// Captures all system audio except our own process with a Core Audio process tap, read through
/// a private tap-only aggregate device and an IOProc. See `SystemAudioIOBlock` for the real-time part.
actor SystemAudioCapture: AudioCaptureSource {
    private let logger = Logger(category: "Audio")
    private let ioQueue = DispatchQueue(label: "\(AppInfo.bundleID).audio.ioproc", qos: .userInteractive)

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var deviceStarted = false
    private var drainer: AudioRingDrainer?
    private var continuation: AsyncStream<AudioChunk>.Continuation?
    private var running = false

    func start() async throws -> AsyncStream<AudioChunk> {
        guard !running else { throw AudioCaptureError.alreadyRunning }
        do {
            let stream = try startTap()
            running = true
            logger.info("System audio capture started")
            return stream
        } catch {
            teardown()
            throw error
        }
    }

    func stop() async {
        guard running else { return }
        teardown()
        running = false
        logger.info("System audio capture stopped")
    }

    // MARK: - Setup

    private func startTap() throws -> AsyncStream<AudioChunk> {
        let ownProcessObject = try Self.ownProcessObjectID()
        if ownProcessObject == AudioObjectID(kAudioObjectUnknown) {
            // Our process has not touched audio yet, so it has no process object; nothing to exclude.
            logger.warning("Own process object unknown; not excluding it from the tap")
        }
        let excluded: [AudioObjectID] =
            ownProcessObject == AudioObjectID(kAudioObjectUnknown) ? [] : [ownProcessObject]

        let tapDescription = CATapDescription(stereoGlobalTapButExcludeProcesses: excluded)
        tapDescription.uuid = UUID()
        tapDescription.muteBehavior = CATapMuteBehavior.unmuted
        tapDescription.isPrivate = true

        var newTapID = AudioObjectID(kAudioObjectUnknown)
        try Self.check(AudioHardwareCreateProcessTap(tapDescription, &newTapID), "AudioHardwareCreateProcessTap")
        tapID = newTapID

        let format = try Self.tapFormat(of: tapID)
        guard format.mFormatID == kAudioFormatLinearPCM,
            format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
            format.mBitsPerChannel == 32,
            format.mSampleRate > 0
        else {
            throw AudioCaptureError.unsupportedFormat("tap format is not 32-bit float PCM")
        }

        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "\(AppInfo.name) System Audio Tap",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: tapDescription.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey: true,
                ]
            ],
        ]
        var newAggregateID = AudioObjectID(kAudioObjectUnknown)
        try Self.check(
            AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &newAggregateID),
            "AudioHardwareCreateAggregateDevice")
        aggregateID = newAggregateID

        let ring = AudioRingBuffer(capacity: max(4096, Int(format.mSampleRate * 2)))
        let hostTime = AtomicHostTime()
        let (stream, continuation) = AsyncStream.makeStream(of: AudioChunk.self, bufferingPolicy: .bufferingNewest(64))
        self.continuation = continuation
        guard let drainer = AudioRingDrainer(
            sampleRate: format.mSampleRate, ring: ring, hostTime: hostTime, continuation: continuation)
        else {
            throw AudioCaptureError.unsupportedFormat("cannot create mono format at \(format.mSampleRate) Hz")
        }
        self.drainer = drainer

        var newProcID: AudioDeviceIOProcID?
        try Self.check(
            AudioDeviceCreateIOProcIDWithBlock(
                &newProcID, aggregateID, ioQueue, SystemAudioIOBlock.make(ring: ring, hostTime: hostTime)),
            "AudioDeviceCreateIOProcIDWithBlock")
        procID = newProcID

        drainer.start()
        try Self.check(AudioDeviceStart(aggregateID, procID), "AudioDeviceStart")
        deviceStarted = true
        return stream
    }

    // MARK: - Teardown (reverse order, best effort)

    private func teardown() {
        let unknown = AudioObjectID(kAudioObjectUnknown)
        if deviceStarted {
            let status = AudioDeviceStop(aggregateID, procID)
            if status != noErr { logger.error("AudioDeviceStop failed: \(status)") }
            deviceStarted = false
        }
        if let procID, aggregateID != unknown {
            let status = AudioDeviceDestroyIOProcID(aggregateID, procID)
            if status != noErr { logger.error("AudioDeviceDestroyIOProcID failed: \(status)") }
        }
        procID = nil
        drainer?.stop()
        drainer = nil
        if aggregateID != unknown {
            let status = AudioHardwareDestroyAggregateDevice(aggregateID)
            if status != noErr { logger.error("AudioHardwareDestroyAggregateDevice failed: \(status)") }
            aggregateID = unknown
        }
        if tapID != unknown {
            let status = AudioHardwareDestroyProcessTap(tapID)
            if status != noErr { logger.error("AudioHardwareDestroyProcessTap failed: \(status)") }
            tapID = unknown
        }
        continuation?.finish()
        continuation = nil
    }

    // MARK: - Core Audio helpers

    private static func check(_ status: OSStatus, _ operation: String) throws {
        guard status == noErr else { throw AudioCaptureError.coreAudio(operation: operation, status: status) }
    }

    private static func ownProcessObjectID() throws -> AudioObjectID {
        var pid = getpid()
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var processObject = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address,
            UInt32(MemoryLayout<pid_t>.size), &pid, &size, &processObject)
        try check(status, "Translate PID to process object")
        return processObject
    }

    private static func tapFormat(of tapID: AudioObjectID) throws -> AudioStreamBasicDescription {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        try check(AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &format), "Read tap format")
        return format
    }
}

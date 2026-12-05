import AudioToolbox
import CoreAudio
import Foundation

/// Reads Core Audio process objects (macOS 14.2+): `kAudioHardwarePropertyProcessObjectList`, then
/// `kAudioProcessPropertyIsRunningInput`, `kAudioProcessPropertyBundleID` and `kAudioProcessPropertyPID`.
struct CoreAudioProcessReader: AudioProcessReading {
    func processesUsingInput() -> [AudioProcessSnapshot] {
        Self.processObjects().compactMap { object in
            guard Self.readUInt32(object, kAudioProcessPropertyIsRunningInput) == 1,
                let bundleID = Self.readBundleID(object), !bundleID.isEmpty
            else { return nil }
            let pid = Self.readUInt32(object, kAudioProcessPropertyPID) ?? 0
            return AudioProcessSnapshot(bundleID: bundleID, pid: Int32(truncatingIfNeeded: pid))
        }
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    private static func processObjects() -> [AudioObjectID] {
        var address = address(kAudioHardwarePropertyProcessObjectList)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var objects = [AudioObjectID](repeating: AudioObjectID(kAudioObjectUnknown), count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &objects) == noErr else { return [] }
        return objects.filter { $0 != AudioObjectID(kAudioObjectUnknown) }
    }

    private static func readUInt32(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
        var address = address(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func readBundleID(_ object: AudioObjectID) -> String? {
        var address = address(kAudioProcessPropertyBundleID)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
}

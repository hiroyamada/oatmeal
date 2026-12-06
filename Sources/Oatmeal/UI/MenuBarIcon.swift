import AppKit
import SwiftUI

/// The menu bar icon: a plain waveform when idle, a red filled record dot while capturing.
struct MenuBarIcon: View {
    let isRecording: Bool

    var body: some View {
        if isRecording {
            Image(nsImage: Self.recordingImage).accessibilityLabel("Recording")
        } else {
            Image(systemName: "waveform")
        }
    }

    /// Not a template image, so the menu bar keeps the red.
    private static let recordingImage: NSImage = {
        let configuration = NSImage.SymbolConfiguration(paletteColors: [.systemRed])
        let symbol = NSImage(systemSymbolName: "record.circle.fill", accessibilityDescription: "Recording")
        let image = symbol?.withSymbolConfiguration(configuration) ?? NSImage()
        image.isTemplate = false
        return image
    }()
}

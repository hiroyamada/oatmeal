import SwiftUI

/// A horizontal bar mapping `-60...0` dB to its width.
struct LevelMeterView: View {
    let levelDB: Float

    private static let minDB: Float = -60

    private var fraction: CGFloat {
        let clamped = min(0, max(Self.minDB, levelDB))
        return CGFloat((clamped - Self.minDB) / -Self.minDB)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3).fill(.quaternary)
                RoundedRectangle(cornerRadius: 3)
                    .fill(levelDB > -6 ? Color.red : Color.green)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: 10)
    }
}

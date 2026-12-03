/// RMS and peak level of a buffer, in dBFS.
struct AudioLevel: Sendable, Equatable {
    var rmsDB: Float
    var peakDB: Float

    static let silence = AudioLevel(rmsDB: LevelMeter.floorDB, peakDB: LevelMeter.floorDB)
}

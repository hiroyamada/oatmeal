import Testing

@testable import Oatmeal

struct LevelMeterTests {
    @Test func silenceIsFloor() {
        let level = LevelMeter.measure(TestSignals.sine(amplitude: 0))
        #expect(level.rmsDB == LevelMeter.floorDB)
        #expect(level.peakDB == LevelMeter.floorDB)
    }

    @Test func fullScaleSineIsAboutMinus3dBRMS() {
        let level = LevelMeter.measure(TestSignals.sine(amplitude: 1))
        #expect(abs(level.rmsDB - -3.01) < 0.2)
        #expect(level.peakDB > -0.5)
    }

    @Test func halfAmplitudeSineIsAboutMinus9dBRMS() {
        let level = LevelMeter.measure(TestSignals.sine(amplitude: 0.5))
        #expect(abs(level.rmsDB - -9.03) < 0.2)
    }

    @Test func multiChannelIsMeasured() {
        let level = LevelMeter.measure(TestSignals.sine(channels: 2, amplitude: 0.5))
        #expect(abs(level.rmsDB - -9.03) < 0.2)
    }

    @Test func smoothingRisesInstantlyAndDecaysGradually() {
        #expect(LevelMeter.smooth(previous: -50, measured: -10) == -10)
        let decayed = LevelMeter.smooth(previous: -10, measured: -80)
        #expect(decayed < -10 && decayed > -80)
    }
}

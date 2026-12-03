import Foundation
import Testing
@testable import MeetRecCore

private let t0 = Date(timeIntervalSince1970: 0)

private func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }

private func tick(_ detector: inout CallDetector, _ s: Double, active: Bool = true, names: [String] = ["Zoom"],
                  recording: Bool = false, enabled: Bool = true) -> CallDetector.Action? {
    detector.update(now: at(s), active: active, names: names, recording: recording, enabled: enabled)
}

extension AllTests {
    @Suite struct CallDetectorTests {
        @Test func showsAfterPromptDelay() {
            var d = CallDetector()
            #expect(tick(&d, 0) == nil)
            #expect(tick(&d, 2) == nil)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            #expect(tick(&d, 7) == nil)
        }

        @Test func brokenHoldRestartsDelay() {
            var d = CallDetector()
            #expect(tick(&d, 0) == nil)
            #expect(tick(&d, 2, active: false) == nil)
            #expect(tick(&d, 4) == nil)
            #expect(tick(&d, 8) == nil)
            #expect(tick(&d, 9) == .show(["Zoom"]))
        }

        @Test func hidesAfterMicFree() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            #expect(tick(&d, 7, active: false) == nil)
            #expect(tick(&d, 9, active: false) == nil)
            #expect(tick(&d, 10, active: false) == .hide)
            #expect(tick(&d, 12) == nil)
            #expect(tick(&d, 16) == nil)
            #expect(tick(&d, 17) == .show(["Zoom"]))
        }

        @Test func hidesAfterLongGap() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            #expect(tick(&d, 400, active: false) == .hide)
            #expect(!d.isShowing)
            #expect(tick(&d, 402, active: false) == nil)
            #expect(tick(&d, 402) == nil)
            #expect(tick(&d, 407) == .show(["Zoom"]))
        }

        @Test func dismissHoldsThroughLongCall() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            d.dismiss()
            for s in stride(from: 7.0, through: 121.0, by: 2.0) {
                #expect(tick(&d, s) == nil)
            }
        }

        @Test func pollGapKeepsDismiss() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            d.dismiss()
            #expect(tick(&d, 50) == nil)
            #expect(tick(&d, 55) == nil)
        }

        @Test func recordingDuringShortReleaseHandlesCall() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 2, active: false, recording: true) == nil)
            #expect(tick(&d, 4) == nil)
            #expect(tick(&d, 10) == nil)
        }

        @Test func inCallTracksCallLifetime() {
            var d = CallDetector()
            #expect(!d.inCall)
            _ = tick(&d, 0)
            #expect(d.inCall)
            _ = tick(&d, 29, active: false)
            #expect(d.inCall)
            _ = tick(&d, 30, active: false)
            #expect(!d.inCall)
        }

        @Test func dismissLastsUntilCallEnds() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            d.dismiss()
            #expect(!d.isShowing)
            #expect(tick(&d, 7) == nil)
            for s in stride(from: 10.0, through: 25.0, by: 5.0) {
                #expect(tick(&d, s, active: false) == nil)
            }
            #expect(tick(&d, 28) == nil)
            #expect(tick(&d, 34) == nil)
            #expect(tick(&d, 35, active: false) == nil)
            #expect(tick(&d, 65, active: false) == nil)
            #expect(tick(&d, 70) == nil)
            #expect(tick(&d, 75) == .show(["Zoom"]))
        }

        @Test func recordingHidesAndHandlesCall() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            #expect(tick(&d, 7, recording: true) == .hide)
            #expect(tick(&d, 9) == nil)
            #expect(tick(&d, 20) == nil)
        }

        @Test func recordingBeforeCallHandlesIt() {
            var d = CallDetector()
            #expect(tick(&d, 0, recording: true) == nil)
            #expect(tick(&d, 5, recording: true) == nil)
            #expect(tick(&d, 7) == nil)
            #expect(tick(&d, 20) == nil)
        }

        @Test func disabledHidesAndReenableShows() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            #expect(tick(&d, 7, enabled: false) == .hide)
            #expect(tick(&d, 9) == .show(["Zoom"]))
        }

        @Test func namesChangeUpdatesPrompt() {
            var d = CallDetector()
            _ = tick(&d, 0)
            #expect(tick(&d, 5) == .show(["Zoom"]))
            #expect(tick(&d, 7, names: ["Zoom", "Google Chrome"]) == .show(["Zoom", "Google Chrome"]))
            #expect(tick(&d, 9, names: ["Zoom", "Google Chrome"]) == nil)
        }

        @Test func neverShowsWhenDisabled() {
            var d = CallDetector()
            for s in stride(from: 0.0, through: 20.0, by: 1.0) {
                #expect(tick(&d, s, enabled: false) == nil)
            }
        }
    }
}

import Foundation
import Testing
@testable import MeetRecCore

private let chromeHelper = MicUser(
    pid: 1, bundleID: "com.google.Chrome.helper",
    path: "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Versions/158.0.8127.38/Helpers/Google Chrome Helper (Aperitif).app/Contents/MacOS/Google Chrome Helper (Aperitif)")
private let telegram = MicUser(pid: 2, bundleID: "ru.keepcoder.Telegram", path: "/Applications/Telegram.app/Contents/MacOS/Telegram")

extension AllTests {
    @Suite struct MicUsageTests {
        @Test func appNameFromHelperPath() {
            #expect(MicUsage.appName(chromeHelper) == "Google Chrome")
            #expect(MicUsage.appName(telegram) == "Telegram")
        }

        @Test func appNameFallbacks() {
            let webKit = MicUser(pid: 3, bundleID: "com.apple.WebKit.GPU",
                                 path: "/System/Volumes/Preboot/Cryptexes/OS/System/Library/Frameworks/WebKit.framework/Versions/A/XPCServices/com.apple.WebKit.GPU.xpc/Contents/MacOS/com.apple.WebKit.GPU")
            #expect(MicUsage.appName(webKit) == "Safari")
            #expect(MicUsage.appName(MicUser(pid: 4, bundleID: "com.apple.avconferenced", path: "/usr/libexec/avconferenced")) == "FaceTime")
            #expect(MicUsage.appName(MicUser(pid: 5, bundleID: "", path: "/usr/local/bin/x")) == nil)
        }

        @Test func namesDeduplicated() {
            let second = MicUser(pid: 6, bundleID: chromeHelper.bundleID, path: chromeHelper.path)
            #expect(MicUsage.names([chromeHelper, second, telegram]) == ["Google Chrome", "Telegram"])
        }

        @Test func ignoresOwnAndSystem() {
            let bundle = "/Users/u/Applications/MeetRec.app"
            func ignored(_ user: MicUser) -> Bool { MicUsage.isIgnored(user, ownPID: 100, bundlePath: bundle) }
            #expect(ignored(MicUser(pid: 100, bundleID: "", path: "")))
            #expect(ignored(MicUser(pid: 7, bundleID: "", path: "/Users/u/Applications/MeetRec.app/Contents/MacOS/meetrec")))
            #expect(ignored(MicUser(pid: 8, bundleID: "com.apple.CoreSpeech", path: "/usr/libexec/corespeechd")))
            #expect(!ignored(telegram))
            #expect(!ignored(MicUser(pid: 9, bundleID: "", path: "/Users/u/Applications/MeetRec.app2/x")))
        }
    }
}

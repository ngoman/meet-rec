import CoreAudio
import Darwin
import Foundation

public struct MicUser: Equatable, Sendable {
    public let pid: pid_t
    public let bundleID: String
    public let path: String

    public init(pid: pid_t, bundleID: String, path: String) {
        self.pid = pid
        self.bundleID = bundleID
        self.path = path
    }
}

public enum MicUsage {
    public static let ignoredBundleIDs: Set<String> = [
        "com.apple.CoreSpeech", "com.apple.corespeechd_system", "com.apple.assistantd",
        "com.apple.SiriNCService", "com.apple.accessibility.heard", "com.apple.universalaccessd",
    ]

    public static func current() -> [MicUser]? {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyProcessObjectList,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == noErr else { return nil }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        if size > 0 {
            guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &objects) == noErr else { return nil }
        }
        let ownPID = getpid()
        let bundlePath = Bundle.main.bundlePath
        return objects.compactMap { object -> MicUser? in
            guard let running = try? audioProperty(object, kAudioProcessPropertyIsRunningInput, UInt32(0)), running != 0,
                  let pid = try? audioProperty(object, kAudioProcessPropertyPID, pid_t(0)) else { return nil }
            let bundle = (try? audioProperty(object, kAudioProcessPropertyBundleID, "" as CFString)) as String? ?? ""
            let user = MicUser(pid: pid, bundleID: bundle, path: path(of: pid))
            return isIgnored(user, ownPID: ownPID, bundlePath: bundlePath) ? nil : user
        }
    }

    public static func isIgnored(_ user: MicUser, ownPID: pid_t, bundlePath: String) -> Bool {
        user.pid == ownPID || user.path.hasPrefix(bundlePath + "/") || ignoredBundleIDs.contains(user.bundleID)
    }

    public static func appName(_ user: MicUser) -> String? {
        if let part = user.path.split(separator: "/").first(where: { $0.hasSuffix(".app") }) {
            return String(part.dropLast(4))
        }
        if user.bundleID.hasPrefix("com.apple.WebKit.") { return "Safari" }
        if user.bundleID == "com.apple.avconferenced" { return "FaceTime" }
        return nil
    }

    public static func names(_ users: [MicUser]) -> [String] {
        var result: [String] = []
        for name in users.compactMap(appName) where !result.contains(name) { result.append(name) }
        return result
    }

    private static func path(of pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return "" }
        return String(cString: buffer)
    }
}

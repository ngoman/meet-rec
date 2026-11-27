import Foundation

public struct CallDetector {
    public enum Action: Equatable { case show([String]), hide }

    private let promptDelay: TimeInterval
    private let hideDelay: TimeInterval
    private let callEnd: TimeInterval
    private var holdStart: Date?
    private var lastActive: Date?
    private var handled = false
    private var shownNames: [String] = []
    public private(set) var isShowing = false
    public var inCall: Bool { lastActive != nil }

    public init(promptDelay: TimeInterval = 5, hideDelay: TimeInterval = 5, callEnd: TimeInterval = 30) {
        self.promptDelay = promptDelay
        self.hideDelay = hideDelay
        self.callEnd = callEnd
    }

    public mutating func update(now: Date, active: Bool, names: [String], recording: Bool, enabled: Bool) -> Action? {
        if active {
            if let last = lastActive, now.timeIntervalSince(last) >= callEnd {
                handled = false
                holdStart = now
            }
            if holdStart == nil { holdStart = now }
            lastActive = now
        } else {
            holdStart = nil
            if let last = lastActive, now.timeIntervalSince(last) >= callEnd {
                lastActive = nil
                handled = false
            }
        }
        if recording && (active || lastActive != nil) { handled = true }

        if isShowing {
            let micFree = !active && (lastActive.map { now.timeIntervalSince($0) >= hideDelay } ?? true)
            if !enabled || recording || handled || micFree {
                isShowing = false
                return .hide
            }
            if active, names != shownNames {
                shownNames = names
                return .show(names)
            }
            return nil
        }
        guard enabled, !recording, !handled, active, let start = holdStart,
              now.timeIntervalSince(start) >= promptDelay else { return nil }
        isShowing = true
        shownNames = names
        return .show(names)
    }

    public mutating func dismiss() {
        handled = true
        isShowing = false
    }
}

import AppKit
import MeetRecCore

@MainActor
final class CallWatcher {
    private let isRecording: () -> Bool
    private let onStart: () -> Void
    private var panel: CallPromptPanel!
    private var detector = CallDetector()
    private var enabled = false
    private var timer: DispatchSourceTimer?
    private var lastActive = false
    private var lastNames: [String] = []
    private var lastCLIRecording = false
    private var wakeObserver: NSObjectProtocol?
    private let queue = DispatchQueue(label: "local.meetrec.callwatcher", qos: .utility)

    var isPromptVisible: Bool { panel.isVisible }
    var isInCall: Bool { enabled && detector.inCall }

    init(isRecording: @escaping () -> Bool, onStart: @escaping () -> Void) {
        self.isRecording = isRecording
        self.onStart = onStart
        panel = CallPromptPanel(
            onStart: { [weak self] in
                guard let self else { return }
                panel.hide()
                detector.dismiss()
                self.onStart()
            },
            onDismiss: { [weak self] in
                guard let self else { return }
                detector.dismiss()
                panel.hide()
            })
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.enabled else { return }
                self.panel.hide()
                self.resetState()
            }
        }
    }

    func setEnabled(_ value: Bool) {
        guard value != enabled else { return }
        enabled = value
        if value {
            resetState()
            startTimer()
        } else {
            timer?.cancel()
            timer = nil
            panel.hide()
        }
    }

    private func resetState() {
        detector = CallDetector()
        lastActive = false
        lastNames = []
        lastCLIRecording = false
    }

    func recordingChanged() {
        guard enabled else { return }
        evaluate()
    }

    private func startTimer() {
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        timer.schedule(deadline: .now(), repeating: 2, leeway: .milliseconds(500))
        timer.setEventHandler { [weak self] in
            guard let users = MicUsage.current() else { return }
            let names = MicUsage.names(users)
            let active = !users.isEmpty
            let cli = active && SessionStore.list().contains { $0.state == .recording && $0.isBusy }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.sample(active: active, names: names, cli: cli) }
            }
        }
        timer.resume()
        self.timer = timer
    }

    private func sample(active: Bool, names: [String], cli: Bool) {
        guard enabled else { return }
        lastActive = active
        lastNames = names
        lastCLIRecording = cli
        evaluate()
    }

    private func evaluate() {
        let recording = isRecording() || lastCLIRecording
        let action = detector.update(now: Date(), active: lastActive, names: lastNames, recording: recording, enabled: enabled)
        switch action {
        case .show(let names): panel.show(names: names)
        case .hide: panel.hide()
        case nil: break
        }
    }
}

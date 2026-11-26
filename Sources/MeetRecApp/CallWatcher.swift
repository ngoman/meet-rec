import Foundation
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
    private let queue = DispatchQueue(label: "local.meetrec.callwatcher", qos: .utility)

    var isPromptVisible: Bool { panel.isVisible }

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
    }

    func setEnabled(_ value: Bool) {
        guard value != enabled else { return }
        enabled = value
        if value {
            detector = CallDetector()
            lastActive = false
            lastNames = []
            startTimer()
        } else {
            timer?.cancel()
            timer = nil
            panel.hide()
        }
    }

    func recordingChanged() {
        guard enabled else { return }
        evaluate()
    }

    private func startTimer() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 2, leeway: .milliseconds(500))
        timer.setEventHandler { [weak self] in
            guard let users = MicUsage.current() else { return }
            let names = MicUsage.names(users)
            let active = !users.isEmpty
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.sample(active: active, names: names) }
            }
        }
        timer.resume()
        self.timer = timer
    }

    private func sample(active: Bool, names: [String]) {
        guard enabled else { return }
        lastActive = active
        lastNames = names
        evaluate()
    }

    private func evaluate() {
        let recording = isRecording() || (lastActive && cliRecording())
        let action = detector.update(now: Date(), active: lastActive, names: lastNames, recording: recording, enabled: enabled)
        switch action {
        case .show(let names): panel.show(names: names)
        case .hide: panel.hide()
        case nil: break
        }
    }

    private func cliRecording() -> Bool {
        SessionStore.list().contains { $0.state == .recording && $0.isBusy }
    }
}

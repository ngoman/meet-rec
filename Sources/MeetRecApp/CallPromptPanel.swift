import AppKit
import SwiftUI

final class PromptWindow: NSPanel {}

private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct AccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 10)
            .frame(minHeight: 22)
            .background(Color(nsColor: .controlAccentColor), in: RoundedRectangle(cornerRadius: 6))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

private final class PromptState: ObservableObject {
    @Published var names: [String] = []
}

private struct CallPromptView: View {
    @ObservedObject var state: PromptState
    let onStart: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Похоже, идет звонок").font(.headline)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            HStack {
                Button("Начать запись", action: onStart).buttonStyle(AccentButtonStyle())
                Button("Отклонить", action: onDismiss)
            }
        }
        .padding(14)
        .frame(width: 320, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var subtitle: String {
        state.names.isEmpty ? "Микрофон используется" : "Микрофон использует \(state.names.joined(separator: ", "))"
    }
}

@MainActor
final class CallPromptPanel {
    private let window: PromptWindow
    private let hosting: FirstMouseHostingView<CallPromptView>
    private let state = PromptState()

    var isVisible: Bool { window.isVisible }

    init(onStart: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        hosting = FirstMouseHostingView(rootView: CallPromptView(state: state, onStart: onStart, onDismiss: onDismiss))
        window = PromptWindow(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        window.contentView = hosting
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.hidesOnDeactivate = false
        window.canHide = false
        window.sharingType = .none
        window.isReleasedWhenClosed = false
        window.becomesKeyOnlyIfNeeded = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
    }

    func show(names: [String]) {
        state.names = names
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize
        window.setContentSize(size)
        let screen = window.isVisible ? window.screen : nil
        if let frame = (screen ?? NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame {
            window.setFrameTopLeftPoint(NSPoint(x: frame.maxX - size.width - 12, y: frame.maxY - 12))
        }
        window.orderFrontRegardless()
    }

    func hide() {
        window.orderOut(nil)
    }
}

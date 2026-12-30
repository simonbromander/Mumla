#if DEBUG
import MumlaCore
import MumlaUI
import SwiftUI

struct KeyboardPreviewHarness: View {
    @MumlaTheme private var palette
    @State private var snapshot: KeyboardSessionSnapshot = {
        var state = KeyboardSessionSnapshot()
        state.sessionID = UUID(); state.phase = .ready; state.heartbeat = Date()
        state.expiresAt = Date().addingTimeInterval(900); state.appearance = "light"
        return state
    }()
    @State private var fullAccess = true
    @State private var typingMode = false
    @State private var output = ""
    @State private var preview: String?
    @State private var samples = Array(repeating: 0.0, count: 43)
    private let dictationOnly = CommandLine.arguments.contains("--keyboard-dictation-only")
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 16) {
                Text("Mumla keyboard / UI test").mumlaFont(.headline)
                HStack {
                    Button("Light") { snapshot.appearance = "light" }
                    Button("Dark") { snapshot.appearance = "dark" }
                    Button("Access") { fullAccess.toggle() }
                    Button("Clear") { output = "" }
                }.buttonStyle(.bordered).mumlaFont(.caption)
                Text(output.isEmpty ? " " : output).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("keyboard.output").padding(20)
                Spacer(minLength: 0)
                MumlaKeyboardView(snapshot: snapshot, fullAccess: fullAccess, preview: preview, samples: samples,
                    nextKeyboard: AnyView(Button {} label: { Image(systemName: "globe") }.accessibilityLabel("Next keyboard")),
                    onRecord: {
                        if snapshot.phase == .recording { snapshot.phase = .result; preview = "Vi ses klockan nio." }
                        else {
                            snapshot.heartbeat = Date(); snapshot.phase = .recording; snapshot.recordingStartedAt = Date()
                            samples = (0..<43).map { 0.15 + abs(sin(Double($0) * 0.77)) * 0.65 }
                        }
                    }, onCancel: { snapshot.phase = .ready; snapshot.recordingStartedAt = nil; preview = nil },
                    onInsert: { output += KeyboardDictationSpacing.insertion(before: output, text: preview ?? ""); preview = nil; snapshot.phase = .ready },
                    onEnd: { snapshot = .init() }, onKey: { output += $0 },
                    onDelete: { if !output.isEmpty { output.removeLast() } }, onReturn: { output += "\n" }, dictationOnly: dictationOnly,
                    // Mirrors a Face ID iPhone, where iOS shows the globe below the keyboard.
                    showsNextKeyboard: !dictationOnly, typingMode: typingMode,
                    onTypingMode: { typingMode.toggle() })
                    .frame(height: keyboardHeight(landscape: geometry.size.width > geometry.size.height))
            }
            .padding(.top, 16).background(palette.background)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .preferredColorScheme(MumlaAppearance(rawValue: snapshot.appearance)?.colorScheme)
        .task {
            while !Task.isCancelled {
                snapshot.heartbeat = Date()
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
    }
}

private extension KeyboardPreviewHarness {
    // Mirrors KeyboardViewController.updateHeight() for both surfaces.
    func keyboardHeight(landscape: Bool) -> CGFloat {
        if dictationOnly && fullAccess && !typingMode { return landscape ? (preview == nil ? 180 : 224) : (preview == nil ? 226 : 270) }
        return landscape ? (preview == nil ? 266 : 306) : (preview == nil ? 344 : 384)
    }
}

struct KeyboardHostHarness: View {
    @State private var text = ""
    @State private var openedURL = "none"
    @FocusState private var focused: Bool
    private var literal: Bool { CommandLine.arguments.contains("--keyboard-literal-field") }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Mumla / keyboard host").mumlaFont(.headline)
            TextEditor(text: $text).focused($focused)
                .textInputAutocapitalization(literal ? .never : .sentences)
                .autocorrectionDisabled(literal)
                .keyboardType(literal ? .URL : .default)
                .accessibilityIdentifier("keyboard.hostField")
            // Detect unexpected app launches while exercising the extension's setup help.
            Text(openedURL).mumlaFont(.caption).accessibilityIdentifier("keyboard.openedURL")
        }.padding(20).onAppear { focused = true }
            .onOpenURL { openedURL = $0.absoluteString }
            .task {
                guard (CommandLine.arguments.contains("--keyboard-session-fixture") || CommandLine.arguments.contains("--keyboard-stale-session-fixture")),
                      let store = KeyboardSessionStore.shared() else { return }
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent("MumlaUITests", isDirectory: true)
                let history = DictationHistoryStore(directory: directory)
                var state = KeyboardSessionSnapshot()
                state.sessionID = UUID(); state.phase = .ready; state.expiresAt = Date().addingTimeInterval(300)
                state.appearance = "light"
                if CommandLine.arguments.contains("--keyboard-stale-session-fixture") {
                    state.heartbeat = Date().addingTimeInterval(-10)
                    try? store.write(state)
                    return
                }
                var documentID: UUID?
                var delayedCommandID: UUID?
                var commandArrivedAt = Date.distantPast
                defer { try? store.write(KeyboardSessionSnapshot()); try? store.clearResult() }
                do {
                    try store.clearResult()
                    while !Task.isCancelled {
                        state.heartbeat = Date()
                        if let command = try store.command(), state.accepts(command) {
                            if CommandLine.arguments.contains("--keyboard-delayed-command-fixture"), command.action == .start {
                                if delayedCommandID != command.id { delayedCommandID = command.id; commandArrivedAt = Date() }
                                if Date().timeIntervalSince(commandArrivedAt) < 3 {
                                    try store.write(state, notify: false)
                                    try await Task.sleep(for: .milliseconds(100))
                                    continue
                                }
                            }
                            state.acknowledgedCommandID = command.id
                            switch command.action {
                            case .start:
                                state.phase = .recording; state.recordingStartedAt = Date(); state.requestID = command.id
                                documentID = command.documentID
                            case .stop:
                                guard let sessionID = state.sessionID, let requestID = state.requestID else { return }
                                let record = DictationRecord(text: "Hej från Mumla.", language: .swedish)
                                _ = try history.append(record)
                                try store.publish(KeyboardSessionResult(id: record.id, sessionID: sessionID,
                                    requestID: requestID, documentID: documentID, text: record.text))
                                state.phase = .result; state.resultID = record.id
                            case .cancel, .consume:
                                try store.clearResult(); state.phase = .ready; state.resultID = nil
                                state.requestID = nil; state.recordingStartedAt = nil
                            case .end: return
                            case .retry: break
                            }
                        }
                        try store.write(state)
                        try await Task.sleep(for: .milliseconds(150))
                    }
                } catch { return }
            }
    }
}
#endif

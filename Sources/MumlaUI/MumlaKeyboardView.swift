import MumlaCore
import SwiftUI

public struct MumlaKeyboardView: View {
    private var palette: MumlaPalette { MumlaPalette(skin: MumlaSkin(rawValue: snapshot.interfaceStyle ?? "") ?? .classic) }
    public var snapshot: KeyboardSessionSnapshot
    public var fullAccess: Bool
    public var pending: Bool
    public var pendingAction: KeyboardSessionCommand.Action?
    public var preview: String?
    public var notice: String?
    public var samples: [Double]
    public var nextKeyboard: AnyView
    public var onRecord: () -> Void
    public var onCancel: () -> Void
    public var onInsert: () -> Void
    public var onEnd: () -> Void
    public var onKey: (String) -> Void
    public var onDelete: () -> Void
    public var onReturn: () -> Void
    public var returnTitle: String
    public var suggestions: [KeyboardTypingSuggestion]
    public var automaticUppercase: Bool
    public var typingRevision: Int
    public var typingLanguage: String
    public var correctionEnabled: Bool
    public var correctionAvailable: Bool
    public var onSuggestion: (KeyboardTypingSuggestion) -> Void
    public var onTypingLanguage: () -> Void
    public var onCorrection: () -> Void
    public var onCursorMove: (Int) -> Void
    /// Prefer the recorder surface. Typing remains available through ABC and without Full Access.
    public var dictationOnly: Bool
    /// False when iOS already shows a globe below the keyboard. Only the dictation row reads it.
    public var showsNextKeyboard: Bool
    public var typingMode: Bool
    public var onTypingMode: () -> Void
    @State private var layout = MumlaKeyboardLayout.letters
    @State private var shift = MumlaKeyboardShift()
    @State private var deleteTask: Task<Void, Never>?
    @State private var showActivationRequirement = false
    @State private var accentKey: String?
    @State private var cursorDrag = KeyboardCursorDrag()
    @State private var movingCursor = false
    @State private var suppressSpace = false
    private var active: Bool { snapshot.isAlive() }
    private var recording: Bool { active && snapshot.phase == .recording }
    private var usesTypingKeys: Bool { !dictationOnly || !fullAccess || typingMode }

    public init(snapshot: KeyboardSessionSnapshot, fullAccess: Bool, pending: Bool = false, preview: String? = nil,
                notice: String? = nil, samples: [Double] = [], nextKeyboard: AnyView,
                returnTitle: String = "↵", onRecord: @escaping () -> Void, onCancel: @escaping () -> Void,
                onInsert: @escaping () -> Void, onEnd: @escaping () -> Void,
                onKey: @escaping (String) -> Void, onDelete: @escaping () -> Void, onReturn: @escaping () -> Void,
                suggestions: [KeyboardTypingSuggestion] = [], automaticUppercase: Bool = false,
                typingRevision: Int = 0, typingLanguage: String = "sv", correctionEnabled: Bool = true, correctionAvailable: Bool = true,
                onSuggestion: @escaping (KeyboardTypingSuggestion) -> Void = { _ in },
                onTypingLanguage: @escaping () -> Void = {}, onCorrection: @escaping () -> Void = {},
                onCursorMove: @escaping (Int) -> Void = { _ in },
                pendingAction: KeyboardSessionCommand.Action? = nil, dictationOnly: Bool = false,
                showsNextKeyboard: Bool = true, typingMode: Bool = false,
                onTypingMode: @escaping () -> Void = {}) {
        self.snapshot = snapshot; self.fullAccess = fullAccess; self.pending = pending
        self.pendingAction = pendingAction
        self.preview = preview; self.notice = notice; self.samples = samples; self.nextKeyboard = nextKeyboard
        self.returnTitle = returnTitle; self.onRecord = onRecord; self.onCancel = onCancel
        self.onInsert = onInsert; self.onEnd = onEnd; self.onKey = onKey; self.onDelete = onDelete; self.onReturn = onReturn
        self.suggestions = suggestions; self.automaticUppercase = automaticUppercase; self.typingRevision = typingRevision
        self.typingLanguage = typingLanguage; self.correctionEnabled = correctionEnabled
        self.correctionAvailable = correctionAvailable
        self.onSuggestion = onSuggestion; self.onTypingLanguage = onTypingLanguage; self.onCorrection = onCorrection
        self.onCursorMove = onCursorMove; self.dictationOnly = dictationOnly
        self.showsNextKeyboard = showsNextKeyboard; self.typingMode = typingMode; self.onTypingMode = onTypingMode
    }

    public var body: some View {
        GeometryReader { geometry in
            // A landscape result is taller than idle but still needs compact controls.
            let compact = geometry.size.height < (usesTypingKeys ? 320 : (preview?.isEmpty == false ? 250 : 200))
            let gap: CGFloat = geometry.size.width < 350 ? 3 : 5
            if !usesTypingKeys {
                dictationSurface(compact: compact, gap: gap)
                    .padding(.horizontal, 6).padding(.vertical, compact ? 6 : 9)
                    .frame(maxWidth: 680).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                VStack(spacing: compact ? 5 : 8) {
                    HStack(spacing: 8) {
                        lcd(compact: compact)
                        Button(action: recordTapped) {
                            Group {
                                if pending { Image(systemName: "ellipsis") }
                                else if recording { Image(systemName: "stop.fill") }
                                else if snapshot.phase == .failed && snapshot.canRetry { Image(systemName: "arrow.clockwise") }
                                else { Image(systemName: "mic.fill") }
                            }.font(.system(size: compact ? 17 : 21, weight: .medium))
                                .padding(.top, compact ? 8 : 6)
                                .foregroundStyle(recording ? palette.recording : palette.accent)
                                .transaction { $0.animation = nil }
                        }
                        .buttonStyle(MumlaStereoKeyStyle(isLatched: recording, height: compact ? 48 : 60) { pressed in
                            if pressed { MumlaFeedback.press() }
                        })
                        .frame(width: compact ? 48 : 54)
                        .disabled(fullAccess && active && (pending || ![.ready, .recording, .failed].contains(snapshot.phase)))
                        .accessibilityLabel(!fullAccess || !active ? mText("Aktivera diktering", "Enable dictation") : recording ? mText("Stoppa diktering", "Stop dictation") : snapshot.phase == .failed && snapshot.canRetry ? mText("Försök igen", "Retry dictation") : mText("Spela in diktering", "Record dictation"))
                        .accessibilityIdentifier("keyboard.record")
                        if dictationOnly && fullAccess {
                            tool("waveform", label: mText("Visa dikteringsläge", "Show dictation mode"), action: onTypingMode)
                                .accessibilityIdentifier("keyboard.dictationMode")
                        }
                        if recording {
                            tool("xmark", label: mText("Avbryt diktering", "Cancel dictation"), action: onCancel)
                                .disabled(pending).accessibilityIdentifier("keyboard.cancel")
                        } else if active {
                            tool("power", label: mText("Avsluta session", "End session"), action: onEnd)
                                .disabled(pending).accessibilityIdentifier("keyboard.end")
                        }
                    }
                    if showActivationRequirement {
                        activationRequirement(compact: compact)
                    } else {
                        suggestionStrip(compact: compact)
                        if let preview, !preview.isEmpty {
                            HStack(spacing: 8) {
                                Text(preview).mumlaFont(size: 12).lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                tool("arrow.down.to.line", label: mText("Infoga transkript", "Insert transcript"), action: onInsert)
                                    .disabled(pending)
                                    .accessibilityIdentifier("keyboard.insert")
                                tool("xmark", label: mText("Behåll i historiken", "Keep in history"), action: onCancel)
                                    .disabled(pending).accessibilityIdentifier("keyboard.keep")
                            }.frame(height: 36)
                        }
                        typingKeys(width: geometry.size.width, compact: compact, gap: gap)
                    }
                }
                .padding(.horizontal, 6).padding(.vertical, compact ? 6 : 9)
                .frame(maxWidth: 680).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .background(palette.panel).foregroundStyle(palette.ink)
        .environment(\.mumlaSkin, palette.skin)
        .preferredColorScheme(MumlaAppearance(rawValue: snapshot.appearance)?.colorScheme)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onAppear { shift.updateAutomatic(automaticUppercase) }
        .onChange(of: typingRevision) { _, _ in shift.updateAutomatic(automaticUppercase) }
        .onChange(of: automaticUppercase) { _, uppercase in shift.updateAutomatic(uppercase) }
        .onChange(of: typingMode) { _, _ in showActivationRequirement = false; accentKey = nil }
        .onChange(of: fullAccess) { _, _ in showActivationRequirement = false }
        .onChange(of: active) { _, ready in if ready { showActivationRequirement = false } }
        .onChange(of: recording) { _, active in if active { MumlaFeedback.recordStart() } else { MumlaFeedback.recordStop() } }
        .onDisappear {
            deleteTask?.cancel(); deleteTask = nil; showActivationRequirement = false
            accentKey = nil; movingCursor = false; suppressSpace = false; cursorDrag.reset()
        }
    }

    @ViewBuilder private func typingKeys(width: CGFloat, compact: Bool, gap: CGFloat) -> some View {
        ForEach(Array(layout.rows.enumerated()), id: \.offset) { index, row in
            HStack(spacing: gap) {
                if index == 2 {
                    Button {
                        accentKey = nil
                        if layout == .letters { shift.tap(at: Date().timeIntervalSinceReferenceDate) }
                        else { layout = layout == .numbers ? .symbols : .numbers }
                    } label: {
                        Group {
                            if layout == .letters { Image(systemName: shift.locked ? "capslock.fill" : shift.uppercase ? "shift.fill" : "shift") }
                            else { Text(layout == .numbers ? "#+=" : "123") }
                        }.mumlaFont(size: 16, weight: .medium)
                            .frame(width: width < 350 ? 38 : 44, height: compact ? 34 : 42)
                    }.buttonStyle(MumlaKeyStyle(radius: 5))
                        .accessibilityLabel(layout == .letters ? mText("Skift", "Shift") : mText("Fler symboler", "More symbols"))
                        .accessibilityValue(shift.locked ? mText("Skiftlås", "Caps lock") : shift.uppercase ? mText("På", "On") : mText("Av", "Off"))
                        .accessibilityIdentifier("keyboard.shift")
                }
                ForEach(row, id: \.self) { key in
                    let output = layout == .letters && shift.uppercase ? key.uppercased() : key
                    Button {
                        if accentKey == output { return }
                        accentKey = nil
                        shift.didType(); onKey(output)
                    } label: {
                        Text(output).mumlaFont(size: 17, weight: .medium)
                            .frame(maxWidth: .infinity).frame(height: compact ? 34 : 42)
                    }.buttonStyle(MumlaKeyStyle(radius: 5))
                        .simultaneousGesture(LongPressGesture(minimumDuration: 0.35).onEnded { _ in
                            guard !KeyboardAccents.alternatives(for: output).isEmpty else { return }
                            accentKey = output; MumlaFeedback.press()
                        })
                        .accessibilityAction(named: mText("Accenter", "Accents")) {
                            if !KeyboardAccents.alternatives(for: output).isEmpty { accentKey = output }
                        }
                        .accessibilityIdentifier("keyboard.key.\(key)")
                }
                if index == 2 { deleteKey(compact: compact, width: width < 350 ? 38 : 44) }
            }
        }
        HStack(spacing: gap) {
            Button {
                layout = layout == .letters ? .numbers : .letters
                accentKey = nil; shift.reset(); shift.updateAutomatic(automaticUppercase)
            } label: {
                Text(layout == .letters ? "123" : "ABC").mumlaFont(size: 13, weight: .medium)
                    .frame(width: 42, height: compact ? 34 : 42)
            }.buttonStyle(MumlaKeyStyle(radius: 5)).accessibilityIdentifier("keyboard.layout")
            nextKeyboard.frame(width: 38, height: compact ? 34 : 42).mumlaSurface(radius: 5)
            spaceKey(compact: compact)
            Button { accentKey = nil; onKey(".") } label: {
                Text(".").mumlaFont(size: 18).frame(width: 30, height: compact ? 34 : 42)
            }.buttonStyle(MumlaKeyStyle(radius: 5)).accessibilityLabel(mText("Punkt", "Period"))
            returnKey(compact: compact)
        }
    }

    /// Dictation-only surface: status display, one large record key with a plain-language label,
    /// the result preview and a bottom input row. The input row stays visible in every state,
    /// so the globe is never hidden behind help text.
    private func dictationSurface(compact: Bool, gap: CGFloat) -> some View {
        let keyHeight: CGFloat = compact ? 52 : 76
        return VStack(spacing: compact ? 5 : 8) {
            lcd(compact: compact)
            if showActivationRequirement {
                activationRequirement(compact: compact)
            } else {
                HStack(spacing: 8) {
                    Button(action: recordTapped) {
                        HStack(spacing: 10) {
                            Image(systemName: recordSymbol)
                                .font(.system(size: compact ? 19 : 24, weight: .semibold))
                                .foregroundStyle(recording ? palette.recording : palette.accent)
                            Text(recordTitle).mumlaFont(size: compact ? 14 : 16, weight: .semibold)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .padding(.top, compact ? 8 : 10).padding(.horizontal, 10)
                        .transaction { $0.animation = nil }
                    }
                    .buttonStyle(MumlaStereoKeyStyle(isLatched: recording, height: keyHeight) { pressed in
                        if pressed { MumlaFeedback.press() }
                    })
                    .disabled(recordDisabled)
                    .accessibilityLabel(recordAccessibilityLabel)
                    .accessibilityIdentifier("keyboard.record")
                    if recording {
                        sideTool("xmark", label: mText("Avbryt diktering", "Cancel dictation"), height: keyHeight, action: onCancel)
                            .disabled(pending).accessibilityIdentifier("keyboard.cancel")
                    } else if active {
                        sideTool("power", label: mText("Avsluta session", "End session"), height: keyHeight, action: onEnd)
                            .disabled(pending).accessibilityIdentifier("keyboard.end")
                    }
                }
                if let preview, !preview.isEmpty {
                    HStack(spacing: 8) {
                        Text(preview).mumlaFont(size: 12).lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        tool("arrow.down.to.line", label: mText("Infoga transkript", "Insert transcript"), action: onInsert)
                            .disabled(pending)
                            .accessibilityIdentifier("keyboard.insert")
                        tool("xmark", label: mText("Behåll i historiken", "Keep in history"), action: onCancel)
                            .disabled(pending).accessibilityIdentifier("keyboard.keep")
                    }.frame(height: 36)
                }
            }
            Spacer(minLength: 0)
            dictationRow(compact: compact, gap: gap)
        }
    }

    private func recordTapped() {
        if !fullAccess || !active { showActivationRequirement = true }
        else { onRecord() }
    }
    private var recordDisabled: Bool {
        fullAccess && active && (pending || ![.ready, .recording, .failed].contains(snapshot.phase))
    }
    private var recordSymbol: String {
        if !fullAccess { return "lock.fill" }
        if !active { return "mic.slash.fill" }
        if pending || snapshot.phase == .transcribing || snapshot.phase == .preparing { return "ellipsis" }
        if recording { return "stop.fill" }
        if snapshot.phase == .failed && snapshot.canRetry { return "arrow.clockwise" }
        if snapshot.phase == .result { return "checkmark" }
        return "mic.fill"
    }
    private var recordTitle: String {
        if !fullAccess { return mText("Slå på Full åtkomst", "Turn on Full Access") }
        if !active { return mText("Så startar du diktering", "How to start dictation") }
        if pending, pendingAction == .start { return mText("Startar mikrofonen …", "Starting microphone …") }
        if pending { return mText("Väntar på Mumla …", "Waiting for Mumla …") }
        if recording { return mText("Tryck för att sluta", "Tap to stop") }
        switch snapshot.phase {
        case .transcribing: return mText("Skriver …", "Transcribing …")
        case .preparing: return mText("Förbereder …", "Preparing …")
        case .result: return mText("Texten är klar", "Text ready")
        case .failed: return snapshot.canRetry ? mText("Försök igen", "Try again") : mText("Tryck och prata", "Tap to talk")
        case .ready, .inactive, .recording: return mText("Tryck och prata", "Tap to talk")
        }
    }
    private var recordAccessibilityLabel: String {
        if !fullAccess { return mText("Aktivera diktering", "Enable dictation") }
        if !active { return mText("Aktivera diktering", "Enable dictation") }
        if recording { return mText("Stoppa diktering", "Stop dictation") }
        if snapshot.phase == .failed && snapshot.canRetry { return mText("Försök igen", "Retry dictation") }
        return mText("Spela in diktering", "Record dictation")
    }
    private func sideTool(_ symbol: String, label: String, height: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium)).frame(width: 52, height: height - 6)
        }.buttonStyle(MumlaKeyStyle(radius: 7)).accessibilityLabel(label)
    }

    /// Keep the recorder uncluttered; ABC opens the local typing fallback.
    /// The system supplies its own globe on some devices.
    private func dictationRow(compact: Bool, gap: CGFloat) -> some View {
        HStack(spacing: gap) {
            if showsNextKeyboard {
                nextKeyboard.frame(width: 56, height: compact ? 34 : 42).mumlaSurface(radius: 5)
            }
            Button(action: onTypingMode) {
                Text("ABC").mumlaFont(size: 13, weight: .medium)
                    .frame(width: 48, height: compact ? 34 : 42)
            }.buttonStyle(MumlaKeyStyle(radius: 5))
                .accessibilityLabel(mText("Visa skrivläge", "Show typing mode"))
                .accessibilityIdentifier("keyboard.typingMode")
            Text("mumla").mumlaFont(size: 13, weight: .medium).foregroundStyle(palette.secondary)
                .frame(maxWidth: .infinity).accessibilityHidden(true)
            returnKey(compact: compact, width: 88)
        }
    }

    private func spaceKey(compact: Bool) -> some View {
        Button {
            guard !suppressSpace else { return }
            accentKey = nil; onKey(" ")
        } label: {
            Group {
                if movingCursor { Image(systemName: "arrow.left.and.right") }
                else { Text("mumla") }
            }.mumlaFont(size: 13, weight: .medium)
                .foregroundStyle(palette.secondary).frame(maxWidth: .infinity).frame(height: compact ? 34 : 42)
        }.buttonStyle(MumlaKeyStyle(radius: 5))
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.3).sequenced(before: DragGesture(minimumDistance: 0))
                .onChanged { value in
                    if case .second(true, let drag) = value {
                        if !movingCursor { movingCursor = true; suppressSpace = true; cursorDrag.reset(); MumlaFeedback.press() }
                        if let drag {
                            let offset = cursorDrag.move(translation: drag.translation.width)
                            if offset != 0 { onCursorMove(offset) }
                        }
                    }
                }.onEnded { _ in
                    movingCursor = false; cursorDrag.reset()
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(100))
                        suppressSpace = false
                    }
                })
            .accessibilityLabel(mText("Mellanslag", "Space"))
            .accessibilityAction(named: mText("Flytta markören åt vänster", "Move cursor left")) { onCursorMove(-1) }
            .accessibilityAction(named: mText("Flytta markören åt höger", "Move cursor right")) { onCursorMove(1) }
            .accessibilityIdentifier("keyboard.space")
    }

    private func returnKey(compact: Bool, width: CGFloat = 54) -> some View {
        Button { accentKey = nil; onReturn() } label: {
            Text(returnTitle).mumlaFont(size: 13, weight: .medium)
                .lineLimit(1).minimumScaleFactor(0.7).frame(width: width, height: compact ? 34 : 42)
        }.buttonStyle(MumlaKeyStyle(radius: 5)).accessibilityLabel(returnTitle == "↵" ? mText("Retur", "Return") : returnTitle)
            .accessibilityIdentifier("keyboard.return")
    }

    private func suggestionStrip(compact: Bool) -> some View {
        HStack(spacing: 4) {
            if let accentKey {
                ForEach(KeyboardAccents.alternatives(for: accentKey), id: \.self) { accent in
                    Button {
                        self.accentKey = nil; shift.didType(); onKey(accent); MumlaFeedback.press()
                    } label: {
                        Text(accent).mumlaFont(size: 17, weight: .medium)
                            .frame(maxWidth: .infinity).frame(height: compact ? 26 : 30)
                    }.buttonStyle(MumlaKeyStyle(radius: 4)).accessibilityIdentifier("keyboard.accent.\(accent.lowercased())")
                }
                Button { self.accentKey = nil } label: {
                    Image(systemName: "xmark").frame(width: 30, height: compact ? 26 : 30)
                }.buttonStyle(MumlaKeyStyle(radius: 4)).accessibilityLabel(mText("Stäng accenter", "Close accents"))
                    .accessibilityIdentifier("keyboard.accentClose")
            } else {
                Button(action: onTypingLanguage) {
                    Text(typingLanguage.uppercased()).mumlaFont(size: 11, weight: .semibold)
                        .foregroundStyle(palette.accent).frame(width: 30, height: compact ? 26 : 30)
                }.buttonStyle(MumlaKeyStyle(radius: 4))
                    .accessibilityLabel(mText("Skrivspråk", "Typing language"))
                    .accessibilityValue(typingLanguage == "sv" ? "Svenska" : "English")
                    .accessibilityIdentifier("keyboard.language")
                ForEach(0..<3) { index in
                    if index < suggestions.count {
                        let suggestion = suggestions[index]
                        Button { shift.didType(); onSuggestion(suggestion) } label: {
                            Text(suggestion.text).mumlaFont(size: 12, weight: suggestion.original ? .regular : .medium)
                                .lineLimit(1).truncationMode(.tail)
                                .frame(maxWidth: .infinity).frame(height: compact ? 26 : 30)
                        }.buttonStyle(MumlaKeyStyle(radius: 4))
                            .accessibilityLabel(suggestion.original ? mText("Behåll \(suggestion.text)", "Keep \(suggestion.text)") : suggestion.text)
                            .accessibilityIdentifier("keyboard.suggestion.\(index)")
                    } else { Color.clear.frame(maxWidth: .infinity).frame(height: compact ? 26 : 30) }
                }
                Button(action: onCorrection) {
                    Image(systemName: correctionEnabled && correctionAvailable ? "text.badge.checkmark" : "text.badge.xmark")
                        .font(.system(size: 13)).foregroundStyle(correctionEnabled && correctionAvailable ? palette.accent : palette.secondary)
                        .frame(width: 30, height: compact ? 26 : 30)
                }.buttonStyle(MumlaKeyStyle(radius: 4)).disabled(!correctionAvailable)
                    .accessibilityLabel(mText("Autokorrigering", "Autocorrect"))
                    .accessibilityValue(correctionEnabled && correctionAvailable ? mText("På", "On") : mText("Av", "Off"))
                    .accessibilityIdentifier("keyboard.autocorrect")
            }
        }.padding(3).mumlaRecess(radius: 6).frame(height: compact ? 32 : 36)
    }

    @ViewBuilder private func activationRequirement(compact: Bool) -> some View {
        if !usesTypingKeys {
            // The globe stays in the bottom row, so the help only needs a close control.
            HStack(alignment: .top, spacing: 8) {
                Text(activationMessage)
                    .mumlaFont(size: compact ? 11 : 13)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("keyboard.activationMessage")
                tool("xmark", label: mText("Stäng", "Close")) { showActivationRequirement = false }
                    .accessibilityIdentifier("keyboard.activationClose")
            }.padding(compact ? 8 : 10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .mumlaRecess(radius: 7)
        } else {
            VStack(alignment: .leading, spacing: compact ? 8 : 12) {
                Text(activationMessage)
                    .mumlaFont(size: compact ? 11 : 13)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("keyboard.activationMessage")
                Spacer(minLength: 0)
                HStack {
                    nextKeyboard.frame(width: 38, height: 36).mumlaSurface(radius: 5)
                    Spacer()
                    tool("xmark", label: mText("Stäng", "Close")) { showActivationRequirement = false }
                        .accessibilityIdentifier("keyboard.activationClose")
                }
            }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .mumlaRecess(radius: 7)
        }
    }

    private var activationMessage: String {
        if !fullAccess {
            return mText("Du kan skriva utan Full åtkomst. För diktering: slå på Full åtkomst för Mumla under Inställningar → Allmänt → Tangentbord → Tangentbord. Den behövs för att prata med Mumla-appen på enheten. Starta sedan en session i Mumla och byt tillbaka hit.",
                         "You can type without Full Access. For dictation, turn on Full Access for Mumla in Settings → General → Keyboard → Keyboards. It lets the keyboard talk to the Mumla app on this device. Then start a session in Mumla and switch back here.")
        }
        let steps = mText("Öppna Mumla och välj Starta session, eller använd Mumlas widget eller genvägen Starta Mumla tangentbord. Byt tillbaka till din app och tryck på mikrofonen här.",
                          "Open Mumla and choose Start session, or use Mumla's widget or the Start Mumla keyboard shortcut. Switch back to your app and tap the microphone here.")
        return [notice ?? snapshot.error, steps].compactMap { $0 }.joined(separator: "\n\n")
    }

    private func lcd(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                MumlaRecordingLight(recording: recording)
                Text(status).mumlaFont(size: 11, weight: .semibold).lineLimit(1)
                Spacer(minLength: 0)
                if recording, let started = snapshot.recordingStartedAt {
                    Text(started, style: .timer).monospacedDigit().mumlaFont(size: 13)
                        .multilineTextAlignment(.trailing).frame(width: 50)
                } else { Text("SV / 01").mumlaFont(size: 9) }
            }
            if recording && !pending {
                // LCD ink keeps the bars visible: the accent green has almost no contrast on the dark-mode display.
                MumlaWaveform(samples: samples, active: true, ink: palette.lcdInk).frame(height: compact ? 12 : 20)
            }
            else {
                Text(notice ?? detail).mumlaFont(size: 10).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(palette.lcdInk).padding(.horizontal, 9).padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: compact ? 48 : 60, maxHeight: compact ? 48 : 60, alignment: .leading)
        .background(palette.lcd).clipShape(RoundedRectangle(cornerRadius: 5))
        .padding(3).mumlaRecess(radius: 7)
        // The keyboard has a fixed height, so its display does not grow.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status).accessibilityValue(notice ?? detail)
        .accessibilityIdentifier("keyboard.status")
    }
    private var status: String {
        if !fullAccess { return mText("SKRIVLÄGE", "TYPING MODE") }
        if !active && snapshot.sessionID != nil && snapshot.phase != .inactive {
            return snapshot.expiresAt <= Date() ? mText("SESSIONEN ÄR SLUT", "SESSION EXPIRED") : mText("ANSLUTNING BRUTEN", "CONNECTION LOST")
        }
        if !active { return mText("INGEN SESSION", "NO SESSION") }
        if pending, let pendingAction {
            switch pendingAction {
            case .start: return mText("STARTAR MIKROFON", "ARMING MICROPHONE")
            case .stop: return mText("AVSLUTAR KLIPP", "FINISHING CLIP")
            case .cancel: return mText("AVBRYTER", "CANCELLING")
            case .retry: return mText("BEARBETAR", "PROCESSING")
            case .consume: return mText("INFOGAR", "INSERTING")
            case .end: return mText("AVSLUTAR SESSION", "ENDING SESSION")
            }
        }
        switch snapshot.phase {
        case .recording: return "REC"
        case .transcribing: return mText("BEARBETAR", "PROCESSING")
        case .result: return mText("TEXTEN ÄR KLAR", "TEXT READY")
        case .failed: return mText("FÖRSÖK IGEN", "TRY AGAIN")
        case .preparing: return mText("FÖRBEREDER", "PREPARING")
        case .ready, .inactive: return "STANDBY"
        }
    }
    private var detail: String {
        if !fullAccess { return mText("Skriv utan Full åtkomst. Diktering kräver den.", "Type without Full Access. Dictation needs it.") }
        if !active { return mText("Starta tangentbordssessionen i Mumla.", "Start the keyboard session in Mumla.") }
        if pendingAction == .start { return mText("Börja prata när REC visas.", "Speak when REC appears.") }
        if pending { return mText("Väntar på Mumla.", "Waiting for Mumla.") }
        if snapshot.phase == .failed {
            return snapshot.canRetry ? mText("Klippet finns kvar i Mumla.", "Your clip is saved in Mumla.") : mText("Öppna Mumla eller spela in igen.", "Open Mumla or record again.")
        }
        if snapshot.phase == .transcribing { return mText("Skriver dina ord på enheten.", "Transcribing on this device.") }
        if snapshot.phase == .result { return mText("Sparat i historiken.", "Saved in history.") }
        return mText("Redo att lyssna.", "Ready to listen.")
    }
    private func tool(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 16)).frame(width: 36, height: 36) }
            .buttonStyle(MumlaKeyStyle(radius: 5)).accessibilityLabel(label)
    }
    private func deleteKey(compact: Bool, width: CGFloat) -> some View {
        Button { accentKey = nil; onDelete() } label: {
            Image(systemName: "delete.left").font(.system(size: 18)).frame(width: width, height: compact ? 34 : 42)
        }
        .buttonStyle(MumlaKeyStyle(radius: 5))
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in
            deleteTask?.cancel()
            deleteTask = Task { @MainActor in
                while !Task.isCancelled { onDelete(); do { try await Task.sleep(for: .milliseconds(85)) } catch { return } }
            }
        })
        .simultaneousGesture(DragGesture(minimumDistance: 0).onEnded { _ in deleteTask?.cancel(); deleteTask = nil })
        .accessibilityLabel(mText("Radera", "Delete")).accessibilityIdentifier("keyboard.delete")
    }
}

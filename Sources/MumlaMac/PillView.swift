import MumlaCore
import MumlaUI
import SwiftUI

struct PillView: View {
    @MumlaTheme private var palette
    @ObservedObject var coordinator: AppCoordinator
    static let width: CGFloat = 380
    static let cornerRadius: CGFloat = 14
    static func height(for state: PillState, modes: Bool = false) -> CGFloat {
        if case .transcript = state { return 208 }
        if case .suggestion = state { return 92 }
        return modes ? 152 : 92
    }
    static func size(for state: PillState, style: DictationOverlayStyle, modes: Bool = false) -> NSSize {
        guard usesMinimalLayout(for: state, style: style) else { return NSSize(width: width, height: height(for: state, modes: modes)) }
        switch state {
        case .message: return NSSize(width: 256, height: 56)
        case .preparing, .transcribing: return NSSize(width: 156, height: 30)
        default: return NSSize(width: 104, height: 30)
        }
    }
    static func usesMinimalLayout(for state: PillState, style: DictationOverlayStyle) -> Bool {
        guard style == .minimal else { return false }
        switch state {
        // Both states need clicks, and the minimal overlay ignores the mouse.
        case .transcript, .suggestion: return false
        default: return true
        }
    }
    static func cornerRadius(for state: PillState, style: DictationOverlayStyle) -> CGFloat {
        usesMinimalLayout(for: state, style: style) ? size(for: state, style: style).height / 2 : cornerRadius
    }

    var body: some View {
        Group {
            if case let .transcript(record, copied) = coordinator.pillState {
                transcript(record, copied: copied)
            } else if case let .suggestion(entry) = coordinator.pillState {
                suggestion(entry)
            } else if coordinator.settings.dictationOverlayStyle == .minimal {
                minimalRecorder
            } else if coordinator.showsDictationModes {
                VStack(spacing: 8) {
                    recorder
                    if coordinator.isCommandDictation { commandPanel } else { modePicker }
                }
            } else {
                recorder
            }
        }
        .padding(isMinimalOverlay ? 4 : 8)
        .frame(width: Self.size(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle,
                                modes: coordinator.showsDictationModes).width,
               height: Self.size(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle,
                                 modes: coordinator.showsDictationModes).height)
        .mumlaSurface(radius: Self.cornerRadius(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle), opacity: isMinimalOverlay ? 0.72 : 0.88)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle), style: .continuous))
        .mumlaAppearance()
        .mumlaFont(.body)
        .accessibilityElement(children: .contain)
    }

    /// Mode keys for the dictation in progress. A choice is remembered for the target app.
    private var modePicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(coordinator.dictationApp.map { mText("LÄGE FÖR \($0.name.uppercased())", "MODE FOR \($0.name.uppercased())") }
                 ?? mText("LÄGE", "MODE"))
                .mumlaFont(size: 9, weight: .semibold)
                .foregroundStyle(palette.secondary)
                .lineLimit(1)
                .accessibilityHidden(true)
            HStack(spacing: 4) {
                ForEach(DictationStyle.allCases, id: \.self) { style in
                    let selected = coordinator.activeDictationStyle == style
                    Button { coordinator.selectDictationStyle(style) } label: {
                        Text(style.title)
                            .mumlaFont(size: 10, weight: .semibold)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MumlaStereoKeyStyle(isLatched: selected, height: 28))
                    .help(style.explanation)
                    .accessibilityLabel(coordinator.dictationApp.map { mText("\(style.title), läge för \($0.name)", "\(style.title), mode for \($0.name)") } ?? style.title)
                    .accessibilityHint(style.explanation)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("dictation.mode.\(style.rawValue)")
                }
            }
        }
    }

    /// Command Mode: shows the selected text that the spoken instruction will change.
    private var commandPanel: some View {
        let selection = coordinator.commandSelection
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(mText("REDIGERA MARKERING", "EDIT SELECTION"))
                Spacer(minLength: 6)
                Text(selection.map { mText("\($0.count) TECKEN · SÄG ÄNDRINGEN", "\($0.count) CHARACTERS · SAY THE CHANGE") }
                     ?? mText("INGET MARKERAT", "NOTHING SELECTED"))
            }
            .mumlaFont(size: 9, weight: .semibold)
            .foregroundStyle(palette.secondary)
            .lineLimit(1)
            Text(selection.map { mText("”", "“") + $0.split(whereSeparator: \.isNewline).joined(separator: " ") + "”" }
                 ?? mText("Markera text i ett textfält först.", "Select text in a text field first."))
                .mumlaFont(size: 11)
                .lineLimit(1).truncationMode(.tail)
                .foregroundStyle(selection == nil ? palette.secondary : palette.lcdInk)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 7).fill(
                    LinearGradient(colors: [palette.lcd, palette.lcdEnd], startPoint: .topLeading, endPoint: .bottomTrailing)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(selection.map {
            mText("Redigera markering, \($0.count) tecken. Säg vad som ska ändras.", "Edit selection, \($0.count) characters. Say what to change.")
        } ?? mText("Redigera markering. Inget är markerat.", "Edit selection. Nothing is selected."))
        .accessibilityIdentifier("dictation.command")
    }

    private var minimalRecorder: some View {
        HStack(spacing: 6) {
            MumlaRecordingLight(recording: recording)
            if recording {
                Text(coordinator.isCommandDictation ? "EDIT" : "REC").mumlaFont(size: 9, weight: .semibold)
                Text(elapsed).mumlaFont(size: 12).monospacedDigit()
                    .fixedSize()
            } else {
                Text(title).mumlaFont(size: 10, weight: .medium)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(palette.ink)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(recording ? mText("Spelar in", "Recording") : title)
        .accessibilityValue(recording ? elapsed : "")
        .accessibilityIdentifier("dictation.minimal-overlay")
    }

    private var isMinimalOverlay: Bool {
        Self.usesMinimalLayout(for: coordinator.pillState, style: coordinator.settings.dictationOverlayStyle)
    }

    private var recorder: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    MumlaRecordingLight(recording: recording)
                    Text(title).mumlaFont(size: 12, weight: .semibold).lineLimit(2)
                    Spacer(minLength: 6)
                    if recording {
                        Text(elapsed).mumlaFont(size: 20, weight: .light).monospacedDigit()
                    }
                    Text(language).mumlaFont(size: 10, weight: .medium)
                }
                if recording {
                    MumlaWaveform(samples: coordinator.waveformSamples, active: true, ink: palette.lcdInk)
                        .frame(height: 18)
                } else if case let .preparing(progress) = coordinator.pillState {
                    MumlaDownloadGauge(fraction: progress)
                } else {
                    Text(coordinator.pillState == .transcribing ? mText("PÅ DEN HÄR MACEN", "ON THIS MAC") : "16 kHz / MONO")
                        .mumlaFont(size: 10)
                }
            }
            .foregroundStyle(palette.lcdInk)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 7).fill(
                LinearGradient(colors: [palette.lcd, palette.lcdEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .shadow(.inner(color: .black.opacity(palette.skin == .classic ? 0.45 : 0), radius: 4, y: 2))
            ))
            .mumlaDisplayLens()
            HStack(spacing: 6) {
                if coordinator.isMeetingActive {
                    MumlaIconButton(coordinator.meetings.isPaused ? "play.fill" : "pause.fill",
                        label: coordinator.meetings.isPaused ? mText("Fortsätt möte", "Resume meeting") : mText("Pausa möte", "Pause meeting")) { coordinator.meetings.togglePause() }
                    MumlaIconButton("stop.fill", label: mText("Stoppa och spara möte", "Stop and save meeting")) { coordinator.meetings.stop() }
                } else if recording {
                    MumlaIconButton("stop.fill", label: mText("Stoppa", "Stop")) { Task { await coordinator.finishDictation() } }
                    MumlaIconButton("xmark", label: mText("Avbryt", "Cancel")) { coordinator.cancelDictation() }
                } else if coordinator.isFormattingDictation {
                    MumlaIconButton("xmark", label: mText("Avbryt formatering", "Cancel formatting")) { coordinator.cancelDictation() }
                        .accessibilityIdentifier("dictation.cancel-formatting")
                } else if coordinator.pillState != .transcribing {
                    MumlaIconButton("xmark", label: mText("Stäng", "Close")) { coordinator.dismissPill() }
                }
            }
        }
    }

    private func transcript(_ record: DictationRecord, copied: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Label(mText("Texten är klar", "Transcript ready"), systemImage: "text.alignleft")
                    .mumlaFont(size: 12, weight: .medium).foregroundStyle(palette.accent)
                Spacer()
                MumlaIconButton("xmark", label: mText("Stäng", "Close")) { coordinator.dismissPill() }
            }
            ScrollView {
                Text(record.text).mumlaFont(size: 15).lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).mumlaRecess(radius: 7)
            HStack {
                Text(copied ? mText("Kopierat", "Copied") : mText("Sparat i historiken", "Saved in History"))
                    .mumlaFont(size: 11).foregroundStyle(palette.secondary)
                Spacer()
                Button { coordinator.copyPillTranscript() } label: {
                    Label(mText("Kopiera", "Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
                        .padding(.horizontal, 16).frame(height: 44)
                }.buttonStyle(MumlaKeyStyle()).accessibilityLabel(mText("Kopiera transkript", "Copy transcript"))
            }
        }
    }

    /// Asks before a correction that Mumla learned from your edits goes into the Dictionary.
    private func suggestion(_ entry: DictionaryEntry) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                Text(mText("LÄGG TILL I ORDLISTAN?", "ADD TO DICTIONARY?"))
                    .mumlaFont(size: 10, weight: .semibold)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(entry.original).strikethrough().opacity(0.6)
                    Image(systemName: "arrow.right").mumlaFont(size: 10, weight: .semibold)
                    Text(entry.replacement).mumlaFont(size: 15, weight: .semibold)
                }
                .mumlaFont(size: 15)
                .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(palette.lcdInk)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 7).fill(
                LinearGradient(colors: [palette.lcd, palette.lcdEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .shadow(.inner(color: .black.opacity(palette.skin == .classic ? 0.45 : 0), radius: 4, y: 2))
            ))
            .mumlaDisplayLens()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(mText("Lägg till i ordlistan: \(entry.original) blir \(entry.replacement)",
                                      "Add to Dictionary: \(entry.original) becomes \(entry.replacement)"))
            .accessibilityIdentifier("dictation.suggestion")
            Button { coordinator.declineCorrectionSuggestion() } label: {
                Text(mText("Inte nu", "Not now")).padding(.horizontal, 10).frame(height: 44)
            }
            .buttonStyle(MumlaKeyStyle())
            .help(mText("Mumla frågar inte om det här ordet igen förrän appen startar om.",
                        "Mumla won't ask about this word again until the app restarts."))
            .accessibilityIdentifier("dictation.suggestion.decline")
            Button { coordinator.acceptCorrectionSuggestion() } label: {
                Text(mText("Lägg till", "Add")).fontWeight(.semibold).padding(.horizontal, 12).frame(height: 44)
            }
            .buttonStyle(MumlaKeyStyle())
            .help(mText("Lägg till i ordlistan. Du kan ta bort ordet under Ordlista.",
                        "Add to the Dictionary. You can remove the word under Dictionary."))
            .accessibilityIdentifier("dictation.suggestion.accept")
        }
    }

    private var recording: Bool {
        switch coordinator.pillState { case .listening, .handsFree: true; default: false }
    }
    private var elapsed: String {
        let seconds: TimeInterval
        switch coordinator.pillState {
        case let .listening(value), let .handsFree(value): seconds = value
        default: seconds = 0
        }
        return String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }
    private var title: String {
        switch coordinator.pillState {
        case .preparing: mText("FÖRBEREDER", "PREPARING")
        case .listening, .handsFree: "REC"
        case .transcribing:
            coordinator.isEditingSelection ? mText("REDIGERAR", "EDITING")
                : coordinator.isFormattingDictation ? mText("FORMATERAR", "FORMATTING") : mText("TRANSKRIBERAR", "TRANSCRIBING")
        case let .message(message): message
        case .transcript: mText("TEXTEN ÄR KLAR", "TRANSCRIPT READY")
        case .suggestion: mText("NYTT ORD", "NEW WORD")
        case .hidden: "MUMla"
        }
    }
    private var language: String {
        if coordinator.isMeetingActive { return "SV" }
        return switch coordinator.languageMode { case .automatic: "AUTO"; case .swedish: "SV"; case .english: "EN" }
    }
}

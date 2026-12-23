import AppKit
import MumlaAirband
import MumlaAudio
import MumlaCore
import MumlaFormatting
import MumlaUI
import SwiftUI

struct MainView: View {
    @MumlaTheme private var palette
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var updater: MacUpdateController
    @State private var selection = MainSection.dictate
    @State private var pressedSection: MainSection?
    @State private var query = ""
    @State private var original = ""
    @State private var replacement = ""
    @State private var selectedRecord: DictationRecord?
    @State private var copiedID: UUID?
    @State private var showAbout = false
    @State private var textRequest: TranscriptTextRequest?
    @State private var showTextPreferences = false
    /// Bumped when Mumla becomes active, so permissions granted in System Settings show at once.
    @State private var permissionTick = 0
    private let airPods: AirPodsHighStereo?

    init(coordinator: AppCoordinator, updater: MacUpdateController = MacUpdateController(),
         airPods: AirPodsHighStereo? = nil, initialSection: String = "dictate") {
        self.coordinator = coordinator
        self.updater = updater
        self.airPods = airPods
        _selection = State(initialValue: MainSection(rawValue: initialSection) ?? .dictate)
    }

    var body: some View {
        ZStack {
            MumlaBackdrop()
            if palette.skin == .native {
                NavigationSplitView {
                    List(selection: Binding<MainSection?>(get: { selection }, set: { if let value = $0 { selection = value } })) {
                        ForEach(MainSection.allCases) { section in
                            Label(section.title, systemImage: section.symbol).tag(section)
                                .accessibilityIdentifier("navigation.\(section.rawValue)")
                        }
                    }
                    .listStyle(.sidebar).navigationTitle("Mumla")
                    .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 240)
                } detail: {
                    detail.navigationTitle(selection.title)
                        .toolbar { ToolbarItemGroup { headerActions } }
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                HStack(spacing: 0) {
                    sidebar.frame(width: 210)
                    detail
                }
            }
        }
        .frame(minWidth: 820, minHeight: 560)
        .tint(palette.accent)
        .mumlaAppearance()
        .mumlaFont(.body)
        .sheet(isPresented: $showAbout) { MumlaAboutView().frame(width: 580, height: 520) }
        .sheet(isPresented: $showTextPreferences) { LocalTextPreferencesView() }
        .onChange(of: coordinator.settingsOpenRequest) { _, _ in selection = .settings }
        .onChange(of: coordinator.meetingsOpenRequest) { _, _ in selection = .meetings }
        .onAppear { if coordinator.settingsOpenRequest != nil { selection = .settings } }
        .sheet(isPresented: $coordinator.isOnboardingVisible) { OnboardingView(coordinator: coordinator) }
        .sheet(item: $selectedRecord) { record in transcriptDetail(record) }
        .mumlaClearsCopied($copiedID)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in permissionTick += 1 }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: selection == .meetings ? 18 : 28) {
            if palette.skin == .classic {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(selection.title).mumlaFont(size: 28, weight: .semibold)
                        Text(subtitle).mumlaFont(.subheadline).foregroundStyle(palette.secondary)
                    }
                    Spacer()
                    headerActions
                }
            }
            switch selection {
            case .dictate: recorder
            case .meetings: MeetingsView(meetings: coordinator.meetings, app: coordinator)
            case .history: history
            case .dictionary: dictionary
            case .settings: settings
            }
        }
        .padding(.horizontal, palette.skin == .native ? 24 : 34).padding(.top, 24).padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var headerActions: some View {
        if selection == .history {
            Button {
                Task { await coordinator.toggleHandsFreeDictation() }
            } label: {
                Label(mText("Diktera", "Dictate"), systemImage: "mic")
                    .padding(.horizontal, 14).frame(height: 38)
            }
            .buttonStyle(MumlaKeyStyle())
            .disabled(coordinator.modelDirectory == nil)
        }
    }

    private func transcriptDetail(_ record: DictationRecord) -> some View {
        let current = coordinator.history.first(where: { $0.id == record.id }) ?? record
        let copied = copiedID == record.id
        return VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(record.createdAt.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(palette.secondary)
                Spacer()
                MumlaIconButton("xmark", label: mText("Stäng", "Close")) { selectedRecord = nil }
                    .keyboardShortcut(.cancelAction)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(current.text).mumlaFont(size: 18).lineSpacing(6).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    if let summary = current.summary { Divider(); SavedSummaryView(summary) }
                }.padding(18)
            }.mumlaRecess(radius: 8)
            HStack {
                if current.originalText != nil {
                    MumlaIconButton("arrow.uturn.backward", label: mText("Återställ original", "Restore original")) {
                        coordinator.restoreOriginal(current)
                        copiedID = nil
                    }
                }
                MumlaIconButton("text.badge.checkmark", label: mText("Formatera text", "Format text")) {
                    textRequest = TranscriptTextRequest(record: current, action: .format)
                }
                MumlaIconButton("text.alignleft", label: mText("Sammanfatta", "Summarize")) {
                    textRequest = TranscriptTextRequest(record: current, action: .summary)
                }
                Text(copied ? mText("Kopierat", "Copied") : "").mumlaFont(.caption).foregroundStyle(palette.accent)
                Spacer()
                ShareLink(item: current.text) { Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44) }
                    .accessibilityLabel(mText("Dela", "Share")).help(mText("Dela", "Share"))
                // Copy is the main action here, so it is the one labelled, accent key.
                Button {
                    NSPasteboard.general.clearContents()
                    copiedID = NSPasteboard.general.setString(current.text, forType: .string) ? current.id : nil
                } label: {
                    Label { Text(mText("Kopiera", "Copy")) } icon: { MumlaCopySymbol(copied: copied) }
                        .padding(.horizontal, 16).frame(height: 44)
                }
                .buttonStyle(MumlaKeyStyle(prominent: true))
                .accessibilityLabel(mText("Kopiera", "Copy")).help(mText("Kopiera", "Copy"))
            }.buttonStyle(MumlaKeyStyle())
        }.padding(28).frame(width: 540, height: 400).background { MumlaBackdrop() }
            .mumlaFont(.body)
            .sheet(item: $textRequest) { request in
                TranscriptFormattingView(record: request.record, action: request.action,
                                         formatter: coordinator.transcriptFormatter,
                                         summarizer: coordinator.transcriptSummarizer) { text in
                    if request.action == .format { try coordinator.applyFormatting(request.record, text: text) }
                    else { try coordinator.applySummary(request.record, text: text) }
                    copiedID = nil
                }
            }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 20) {
            MumlaWordmark().padding(.leading, 10)
            VStack(spacing: 6) {
                ForEach(MainSection.allCases) { section in
                    Button { selection = section } label: {
                        HStack(spacing: 12) {
                            Image(systemName: section.symbol).frame(width: 20)
                            Text(section.title.uppercased()).mumlaFont(size: 11, weight: .medium)
                            Spacer()
                        }
                        .padding(.horizontal, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(MumlaStereoKeyStyle(isLatched: (pressedSection ?? selection) == section, height: 48) { pressed in
                        if pressed { pressedSection = section }
                        else if pressedSection == section { pressedSection = nil }
                    })
                    .accessibilityLabel(section.title)
                    .accessibilityAddTraits(selection == section ? .isSelected : [])
                }
            }
            Spacer()
            VStack(alignment: .leading, spacing: 12) {
                Label(mText("På den här Macen", "On this Mac"), systemImage: "lock")
                    .mumlaFont(size: 12).foregroundStyle(palette.secondary)
                let ready = coordinator.isDictationSetupComplete && permissionTick >= 0
                HStack(spacing: 7) {
                    Image(systemName: coordinator.modelDirectory == nil ? "arrow.down.circle" : ready ? "checkmark.circle" : "exclamationmark.circle")
                    Text(coordinator.modelDirectory == nil ? mText("Modell saknas", "Model needed")
                         : ready ? mText("Redo att lyssna", "Ready to listen") : mText("Behörighet saknas", "Permission needed"))
                }.mumlaFont(size: 12).foregroundStyle(palette.secondary)
            }.padding(.horizontal, 10)
        }
        .padding(.horizontal, 16).padding(.top, 28).padding(.bottom, 20)
        .background { MumlaGlassPanel() }
        .overlay(alignment: .trailing) { Rectangle().fill(.primary.opacity(0.06)).frame(width: 1) }
    }

    private var recorder: some View {
        GeometryReader { geometry in
            let setupComplete = coordinator.isDictationSetupComplete && permissionTick >= 0
            // The setup card needs room, so the display and keys shrink until setup is done.
            let compact = geometry.size.height < 540 || (!setupComplete && !isRecording)
            VStack(spacing: compact ? 12 : 18) {
                MumlaRecorderDisplay(
                    status: isRecording ? "REC" : coordinator.pillState == .transcribing ? mText("BEARBETAR", "PROCESSING") : coordinator.isInstallingModel ? mText("HÄMTAR", "LOADING") : coordinator.modelDirectory == nil ? mText("EJ REDO", "NOT READY") : "STANDBY",
                    detail: recorderDetail, elapsed: elapsed,
                    language: coordinator.languageMode == .english ? "EN" : coordinator.languageMode == .automatic ? "AUTO" : "SV",
                    recording: isRecording, compact: compact
                )
                if isRecording {
                    MumlaWaveform(samples: coordinator.waveformSamples, active: true)
                        .frame(height: compact ? 18 : 36).padding(12).mumlaRecess(radius: 8)
                } else if setupComplete {
                    MumlaInputMeter(level: coordinator.inputLevel, active: false, compact: compact)
                }
                if !setupComplete && !isRecording {
                    DictationSetupCard(coordinator: coordinator, refresh: permissionTick)
                }
                Spacer(minLength: 0)
                HStack(alignment: .center, spacing: 16) {
                    MumlaTransportKey(coordinator.isMeetingActive ? (coordinator.meetings.isPaused ? "play.fill" : "pause.fill") : "xmark", title: coordinator.isMeetingActive ? (coordinator.meetings.isPaused ? mText("Fortsätt", "Resume") : mText("Pausa", "Pause")) : mText("Avbryt", "Cancel"), compact: compact) {
                        if coordinator.isMeetingActive { coordinator.meetings.togglePause() } else { coordinator.cancelDictation() }
                    }
                        .disabled(!isRecording && !coordinator.isMeetingActive)
                    MumlaTransportKey(isRecording || coordinator.isMeetingActive ? "stop.fill" : "circle.fill", title: isRecording || coordinator.isMeetingActive ? mText("Stoppa", "Stop") : mText("Spela in", "Record"), primary: true, active: isRecording, busy: coordinator.pillState == .transcribing, compact: compact) {
                        if coordinator.isMeetingActive { coordinator.meetings.stop() }
                        else { Task { await coordinator.toggleHandsFreeDictation() } }
                    }.disabled(!coordinator.isMeetingActive && (coordinator.modelDirectory == nil || coordinator.pillState == .transcribing))
                    MumlaTransportKey("text.alignleft", title: mText("Senaste", "Latest"), compact: compact) {
                        selectedRecord = coordinator.history.first
                    }.disabled(coordinator.history.isEmpty)
                }.padding(compact ? 12 : 18).mumlaSurface(radius: 14)
                if setupComplete || !coordinator.history.isEmpty {
                    MumlaTranscriptStrip(preview: coordinator.history.first?.compactPreview, text: coordinator.history.first?.text,
                                         copied: copiedID != nil && copiedID == coordinator.history.first?.id) {
                        guard let record = coordinator.history.first else { return }
                        NSPasteboard.general.clearContents()
                        copiedID = NSPasteboard.general.setString(record.text, forType: .string) ? record.id : nil
                    }
                }
                if !compact {
                    DictationGestureGuide(triggerKey: coordinator.settings.triggerKey).padding(.top, 4)
                }
            }
            .frame(maxWidth: 560, maxHeight: 680)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private var isRecording: Bool {
        switch coordinator.pillState {
        case .listening, .handsFree: true
        default: false
        }
    }

    private var elapsed: TimeInterval {
        if coordinator.isMeetingActive { return coordinator.meetings.elapsed }
        return switch coordinator.pillState {
        case let .listening(elapsed), let .handsFree(elapsed): elapsed
        default: 0
        }
    }

    private var recorderDetail: String {
        switch coordinator.pillState {
        case .listening, .handsFree: mText("Lyssnar", "Listening")
        case .transcribing: coordinator.isFormattingDictation ? mText("Formaterar texten", "Formatting text") : mText("Skriver dina ord", "Transcribing")
        case let .preparing(progress): mText("Förbereder svenska", "Preparing Swedish") + " \(Int(progress * 100)) %"
        case let .message(message): message
        case .transcript: mText("Texten är klar", "Transcript ready")
        case .hidden: coordinator.modelDirectory == nil ? mText("Hämta svenska för att börja", "Download Swedish to begin") : mText("Redo att lyssna", "Ready to listen")
        }
    }

    private var history: some View {
        VStack(spacing: 24) {
            if coordinator.modelDirectory == nil { modelDownload }
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(palette.secondary)
                TextField(mText("Sök dikteringar", "Search dictations"), text: $query).textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).accessibilityLabel(mText("Rensa", "Clear"))
                }
            }.padding(13).mumlaRecess(radius: 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if records.isEmpty {
                        if query.isEmpty {
                            MumlaEmptyState(mText("Inga dikteringar än", "No dictations yet"), symbol: "text.alignleft",
                                            detail: mText("Håll \(triggerKeyName) i valfri app och prata. De \(DictationHistoryStore.defaultLimit) senaste dikteringarna sparas här, bara på den här Macen.",
                                                          "Hold \(triggerKeyName) in any app and talk. Your latest \(DictationHistoryStore.defaultLimit) dictations are saved here, only on this Mac."))
                                .frame(minHeight: 220)
                        } else {
                            MumlaEmptyState(mText("Inga träffar för ”\(query)”", "No results for “\(query)”"), symbol: "magnifyingglass",
                                            detail: mText("Sök på ett annat ord ur texten.", "Try another word from the text."),
                                            actionTitle: mText("Rensa sökning", "Clear search"), actionSymbol: "xmark") { query = "" }
                                .frame(minHeight: 220)
                        }
                    }
                    ForEach(records) { record in
                        Button {
                            selectedRecord = record
                        } label: {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    Spacer()
                                    Text(record.language == .swedish ? "SV" : "EN")
                                    Image(systemName: "arrow.up.right").padding(.leading, 12)
                                }.mumlaFont(size: 11).foregroundStyle(palette.secondary)
                                Text(record.text).mumlaFont(size: 15).lineSpacing(4).lineLimit(3).multilineTextAlignment(.leading)
                            }
                            .padding(.vertical, 20).padding(.horizontal, 2)
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider().opacity(0.6)
                    }
                }
            }.scrollIndicators(.hidden)
        }
    }

    private var dictionary: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 14) {
                MumlaTextField(mText("När Mumla hör…", "When Mumla hears…"), text: $original)
                Image(systemName: "arrow.right").foregroundStyle(palette.secondary)
                MumlaTextField(mText("…skriv", "…write"), text: $replacement)
                MumlaIconButton("plus", label: mText("Lägg till ord", "Add word"), action: addDictionaryEntry)
                    .disabled(!canAddDictionaryEntry)
            }.onSubmit(addDictionaryEntry)
            ScrollView {
                LazyVStack(spacing: 0) {
                    if coordinator.dictionaryEntries.isEmpty && coordinator.removedDictionaryEntry == nil {
                        MumlaEmptyState(mText("Lär Mumla dina ord", "Teach Mumla your words"), symbol: "text.book.closed",
                                        detail: mText("Lägg till namn och fackord som Mumla hör fel. Till exempel ”kuber netes” → ”Kubernetes”. Tryck Retur för att spara.",
                                                      "Add names and terms that Mumla mishears. For example “kuber netes” → “Kubernetes”. Press Return to save."))
                            .frame(minHeight: 200)
                    }
                    ForEach(coordinator.dictionaryEntries) { entry in
                        if let removed = coordinator.removedDictionaryEntry, removed.nextID == entry.id { undoRow(removed) }
                        HStack(spacing: 20) {
                            Text(entry.original).foregroundStyle(palette.secondary).frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "arrow.right").foregroundStyle(palette.secondary)
                            Text(entry.replacement).fontWeight(.medium).frame(maxWidth: .infinity, alignment: .leading)
                            Button { coordinator.deleteDictionaryEntry(entry) } label: { Image(systemName: "trash").frame(width: 36, height: 36) }
                                .buttonStyle(MumlaKeyStyle()).help(mText("Ta bort", "Delete"))
                                .accessibilityLabel(mText("Ta bort", "Delete") + " " + entry.replacement)
                        }.padding(.vertical, 14)
                        Divider().opacity(0.6)
                    }
                    if let removed = coordinator.removedDictionaryEntry, removed.nextID == nil { undoRow(removed) }
                }
            }
        }.onDisappear { coordinator.clearRemovedDictionaryEntry() }
    }

    @ViewBuilder private func undoRow(_ removed: RemovedDictionaryEntry) -> some View {
        MumlaUndoRow(mText("”\(removed.entry.replacement)” togs bort", "“\(removed.entry.replacement)” deleted")) { coordinator.undoDeleteDictionaryEntry() }
            .padding(.vertical, 10)
        Divider().opacity(0.6)
    }

    private var canAddDictionaryEntry: Bool {
        !original.trimmingCharacters(in: .whitespaces).isEmpty && !replacement.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func addDictionaryEntry() {
        guard canAddDictionaryEntry else { return }
        coordinator.addDictionaryEntry(original: original, replacement: replacement)
        original = ""; replacement = ""
    }

    private var triggerKeyName: String {
        coordinator.settings.triggerKey == .rightOption ? mText("höger ⌥", "right ⌥") : coordinator.settings.triggerKey.displayName
    }

    private var settings: some View {
        ScrollView {
            VStack(spacing: 0) {
                settingsHeader(mText("Aktivering", "Activation"), topPadding: 4)
                settingRow(mText("Dikteringstangent", "Trigger key"), symbol: "keyboard") {
                    HStack(spacing: 4) {
                        ForEach(DictationTriggerKey.allCases, id: \.self) { key in
                            Button { coordinator.setTriggerKey(key) } label: {
                                Text(key == .rightOption ? mText("Höger ⌥", "Right ⌥") : key.displayName)
                                    .mumlaFont(size: 11, weight: .medium).frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MumlaStereoKeyStyle(isLatched: coordinator.settings.triggerKey == key, height: 44))
                            .accessibilityLabel(key == .rightOption ? mText("Höger alternativ", "Right Option") : key.displayName)
                            .accessibilityAddTraits(coordinator.settings.triggerKey == key ? .isSelected : [])
                        }
                    }.frame(width: 240)
                }
                settingRow(mText("Mittenknapp på musen", "Middle mouse button"), symbol: "computermouse",
                           detail: mText("Håll mittenknappen för att diktera. Vanliga klick fungerar som förut.",
                                         "Hold the middle button to dictate. Normal clicks work as before.")) {
                    Toggle(mText("Mittenknapp på musen", "Middle mouse button"), isOn: Binding(
                        get: { coordinator.settings.middleMouseButtonEnabled },
                        set: { coordinator.setMiddleMouseButtonEnabled($0) }
                    ))
                    .toggleStyle(MumlaSwitchStyle(showsLabel: false))
                    .accessibilityIdentifier("settings.middle-mouse-button")
                }
                settingRow(mText("DJI-mikrofonknapp", "DJI mic button"), symbol: "dot.radiowaves.left.and.right",
                           detail: mText("Tryck på knappen för att starta eller stoppa diktering. Kräver en DJI Mic Mini-mottagare via USB.",
                                         "Press the button to start or stop dictation. Requires a DJI Mic Mini receiver over USB.")) {
                    VStack(alignment: .trailing, spacing: 8) {
                        Toggle(mText("DJI-mikrofonknapp", "DJI mic button"), isOn: Binding(
                            get: { coordinator.settings.djiMicButtonEnabled },
                            set: { coordinator.setDJIMicButtonEnabled($0) }
                        ))
                        .toggleStyle(MumlaSwitchStyle(showsLabel: false))
                        .accessibilityIdentifier("settings.dji-mic-button")
                        if coordinator.settings.djiMicButtonEnabled {
                            Text(coordinator.djiMicButtonStatusText).mumlaFont(size: 11)
                                .accessibilityIdentifier("settings.dji-mic-status")
                            if coordinator.djiMicButtonStatus == .helperRunning {
                                Button { coordinator.quitDJIMicHelper?() } label: {
                                    Text(mText("Avsluta den separata appen", "Quit the separate app")).frame(minHeight: 44)
                                }.accessibilityIdentifier("settings.dji-quit-helper")
                            } else if coordinator.djiMicButtonStatus == .permissionRequired {
                                Button { coordinator.requestDJIMicAccess?() } label: {
                                    Text(mText("Tillåt inmatningsövervakning", "Allow Input Monitoring")).frame(minHeight: 44)
                                }
                            } else if coordinator.djiMicButtonStatus == .receiverUnavailable {
                                Button { coordinator.retryDJIMicButton?() } label: {
                                    Text(mText("Försök igen", "Try again")).frame(minHeight: 44)
                                }
                            }
                        }
                    }.multilineTextAlignment(.trailing).frame(maxWidth: 240, alignment: .trailing)
                }
                settingRow(mText("Tangentbordsåtkomst", "Keyboard access"), symbol: "keyboard") {
                    HStack(spacing: 12) {
                        VStack(alignment: .trailing, spacing: 6) {
                            Button { coordinator.requestHotkeyPermission() } label: {
                                Label(coordinator.hotkeyStatusText, systemImage: coordinator.hotkeyMonitorStatus == .active ? "checkmark" : "arrow.up.right")
                                    .padding(12)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityIdentifier("hotkey-access")
                            Text(coordinator.hotkeyDiagnosticText).mumlaFont(size: 11).foregroundStyle(palette.secondary)
                        }.frame(maxWidth: 240)
                        MumlaIconButton("doc.on.doc", label: mText("Kopiera tangentdiagnostik", "Copy hotkey diagnostics")) { coordinator.copyHotkeyDiagnostics() }
                    }
                }
                settingsHeader(mText("Text", "Text"))
                DictationTextSettingsView(coordinator: coordinator) { showTextPreferences = true }
                Divider().opacity(0.6)
                settingRow(mText("Språk", "Language"), symbol: "globe") {
                    HStack(spacing: 4) {
                        ForEach(LanguageMode.allCases, id: \.self) { mode in
                            Button { coordinator.setLanguageMode(mode) } label: {
                                Text(mode == .automatic ? "AUTO" : mode == .swedish ? "SV" : "EN")
                                    .mumlaFont(size: 11, weight: .medium).frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MumlaStereoKeyStyle(isLatched: coordinator.languageMode == mode, height: 44))
                            .accessibilityLabel(mode == .automatic ? mText("Automatiskt", "Automatic") : mode == .swedish ? "Svenska" : "English")
                            .accessibilityAddTraits(coordinator.languageMode == mode ? .isSelected : [])
                        }
                    }.frame(width: 180)
                }
                settingsHeader(mText("Ljud", "Audio"))
                settingRow(mText("Mikrofon", "Microphone"), symbol: "mic") {
                    HStack(spacing: 12) {
                        Menu {
                            Button { coordinator.setPinnedInputDevice(nil) } label: {
                                checkedLabel(mText("Systemets standard", "System Default"), isChecked: coordinator.settings.pinnedInputDevice == nil)
                            }
                            Divider()
                            ForEach(coordinator.inputDevices) { device in
                                Button { coordinator.setPinnedInputDevice(device) } label: {
                                    checkedLabel(device.name, isChecked: coordinator.isPinnedInputDevice(device))
                                }
                            }
                            if let pinned = coordinator.settings.pinnedInputDevice, !coordinator.isPinnedInputDeviceConnected {
                                checkedLabel(pinned.name + " " + mText("(ej ansluten)", "(not connected)"), isChecked: true)
                                    .disabled(true)
                            }
                        } label: {
                            Text(inputDeviceTitle).mumlaFont(size: 11, weight: .medium).lineLimit(1)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .help(mText("Välj en mikrofon så att Mumla inte byter när du ansluter AirPods.", "Pin a microphone so Mumla doesn't switch when AirPods connect."))
                        .accessibilityLabel(mText("Inspelningsenhet", "Input device"))
                        .accessibilityIdentifier("settings.input-device")
                        if coordinator.isSetupStepDone(.microphone) && permissionTick >= 0 {
                            MumlaReadout(mText("Tillåten", "Allowed"))
                        } else {
                            Button { coordinator.performSetupStep(.microphone) } label: {
                                Label(mText("Tillåt", "Allow"), systemImage: "mic").padding(12)
                            }
                        }
                    }
                }
                if let airPods { AirPodsSettingsSection(airPods: airPods) }
                settingsHeader(mText("Visning", "Display"))
                settingRow(mText("Stil", "Style"), symbol: "paintpalette") {
                    MumlaSkinPicker()
                }
                settingRow(mText("Utseende", "Appearance"), symbol: "circle.lefthalf.filled") {
                    MumlaAppearancePicker()
                }
                settingRow(mText("Dikteringsruta", "Dictation overlay"), symbol: "rectangle.bottomthird.inset.filled") {
                    HStack(spacing: 4) {
                        ForEach(DictationOverlayStyle.allCases, id: \.self) { style in
                            Button { coordinator.setDictationOverlayStyle(style) } label: {
                                Text(style == .recorder ? mText("Bandspelare", "Recorder") : mText("Minimal", "Minimal"))
                                    .mumlaFont(size: 11, weight: .medium)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MumlaStereoKeyStyle(isLatched: coordinator.settings.dictationOverlayStyle == style, height: 44))
                            .accessibilityAddTraits(coordinator.settings.dictationOverlayStyle == style ? .isSelected : [])
                            .accessibilityIdentifier("settings.overlay.\(style.rawValue)")
                        }
                    }.frame(width: 210)
                }
                settingRow(mText("Visa kopieringsruta", "Show Copy dialog"), symbol: "doc.on.clipboard") {
                    Toggle(mText("Visa kopieringsruta", "Show Copy dialog"), isOn: Binding(
                        get: { coordinator.settings.showPasteDialog },
                        set: { coordinator.setShowPasteDialog($0) }
                    ))
                    .toggleStyle(MumlaSwitchStyle(showsLabel: false))
                    .help(mText("Avstängt: kopiera till urklipp om inklistring misslyckas.", "When off, copy to the clipboard if pasting fails."))
                    .accessibilityHint(mText("Avstängt: kopiera till urklipp om inklistring misslyckas.", "When off, copy to the clipboard if pasting fails."))
                    .accessibilityIdentifier("settings.show-paste-dialog")
                }
                settingsHeader(mText("Möten", "Meetings"))
                MeetingDetectionSettingsView(app: coordinator, detection: coordinator.meetingDetection)
                Divider().opacity(0.6)
                settingsHeader(mText("System", "System"))
                settingRow(mText("Hjälpmedel", "Accessibility"), symbol: "hand.point.up.left") {
                    // Same pattern as Microphone: a readout when allowed, a key only when there is something to do.
                    if AccessibilityPermission.isTrusted && permissionTick >= 0 {
                        MumlaReadout(mText("Tillåtet", "Allowed"))
                    } else {
                        Button { coordinator.requestAccessibilityPermission() } label: {
                            Label(mText("Öppna inställningar", "Open Settings"), systemImage: "arrow.up.right").padding(12)
                        }
                    }
                }
                settingRow(mText("Starta vid inloggning", "Launch at login"), symbol: "power") {
                    Toggle(mText("Starta vid inloggning", "Launch at login"), isOn: Binding(get: { coordinator.isLaunchAtLoginRequested }, set: { coordinator.setLaunchAtLoginEnabled($0) }))
                        .toggleStyle(MumlaSwitchStyle(showsLabel: false))
                }
                settingRow(mText("Introduktion", "Introduction"), symbol: "sparkles") {
                    Button { coordinator.showOnboarding() } label: { Label(mText("Visa", "Show"), systemImage: "arrow.right").padding(12) }
                }
                settingRow(mText("Talmodell", "Speech model"), symbol: "waveform") {
                    if coordinator.modelDirectory != nil {
                        MumlaReadout(mText("Installerad", "Installed"))
                    } else {
                        Button { coordinator.installModel() } label: { Label(mText("Hämta", "Download"), systemImage: "arrow.down").padding(12) }.disabled(coordinator.isInstallingModel)
                    }
                }
                if coordinator.isInstallingModel { MumlaDownloadGauge(fraction: coordinator.modelInstallProgress.fraction).padding(.top, 16) }
                settingRow(mText("Om Mumla", "About Mumla"), symbol: "info.circle") {
                    Button { showAbout = true } label: { Label(mText("Modeller och licenser", "Models and licenses"), systemImage: "doc.text").padding(12) }
                }
                if updater.isAvailable {
                    settingRow(mText("Uppdateringar", "Updates"), symbol: "arrow.triangle.2.circlepath") {
                        Button { updater.checkForUpdates() } label: {
                            Label(updater.isWaitingForIdle ? mText("Väntar på diktering", "Waiting for dictation") : mText("Sök uppdateringar", "Check for Updates"), systemImage: "arrow.triangle.2.circlepath").padding(12)
                        }
                        .disabled(!updater.canCheckForUpdates)
                        .accessibilityIdentifier("app.check-for-updates")
                    }
                }
                Text(coordinator.statusText).mumlaFont(.caption).foregroundStyle(palette.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24)
            }.buttonStyle(MumlaKeyStyle())
        }
    }

    private var modelDownload: some View {
        HStack(spacing: 18) {
            Image(systemName: "arrow.down.circle").mumlaFont(size: 26, weight: .light).foregroundStyle(palette.accent)
            VStack(alignment: .leading, spacing: 6) {
                Text(coordinator.isInstallingModel ? mText("Förbereder svenska", "Preparing Swedish") : mText("Hämta svenska", "Download Swedish")).mumlaFont(.headline)
                if coordinator.isInstallingModel {
                    MumlaDownloadGauge(fraction: coordinator.modelInstallProgress.fraction).frame(maxWidth: 260)
                } else { Text("688 MB").mumlaFont(.caption).foregroundStyle(palette.secondary) }
            }
            Spacer()
            Button { coordinator.installModel() } label: {
                Label(mText("Hämta", "Download"), systemImage: "arrow.down").mumlaFont(size: 12, weight: .medium)
                    .padding(.horizontal, 12).frame(minHeight: 36)
            }.buttonStyle(MumlaKeyStyle(prominent: true)).disabled(coordinator.isInstallingModel)
                .help(mText("Hämta språkmodell", "Download language model"))
        }.padding(.vertical, 18)
    }

    private var inputDeviceTitle: String {
        guard let pinned = coordinator.settings.pinnedInputDevice else { return mText("Systemets standard", "System Default") }
        // Long device names are shortened, so the menu cannot push the row wider than the window.
        let name = pinned.name.count > 32 ? pinned.name.prefix(31).trimmingCharacters(in: .whitespaces) + "…" : pinned.name
        return coordinator.isPinnedInputDeviceConnected ? name : name + " " + mText("(ej ansluten)", "(not connected)")
    }

    @ViewBuilder private func checkedLabel(_ title: String, isChecked: Bool) -> some View {
        if isChecked { Label(title, systemImage: "checkmark") } else { Text(title) }
    }

    private func settingsHeader(_ title: String, topPadding: CGFloat = 28) -> some View {
        Text(title.uppercased()).mumlaFont(size: 11, weight: .medium).foregroundStyle(palette.secondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, topPadding).padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }

    private func settingRow<Content: View>(_ title: String, symbol: String, detail: String? = nil, @ViewBuilder accessory: () -> Content) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 22).foregroundStyle(palette.secondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                    if let detail {
                        Text(detail).mumlaFont(size: 11).foregroundStyle(palette.secondary).lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }.frame(maxWidth: 420, alignment: .leading)
                Spacer(minLength: 16)
                accessory().fixedSize(horizontal: false, vertical: true)
            }.padding(.vertical, 10).frame(minHeight: 66)
            Divider().opacity(0.6)
        }
    }
    private var records: [DictationRecord] { coordinator.history.filter { query.isEmpty || $0.text.localizedCaseInsensitiveContains(query) } }
    private var subtitle: String {
        switch selection {
        case .dictate: mText("PÅ DEN HÄR MACEN", "ON THIS MAC")
        case .meetings: mText("LJUD OCH TRANSKRIPT", "AUDIO AND TRANSCRIPTS")
        case .history: "\(coordinator.history.count) " + mText("dikteringar", "dictations")
        case .dictionary: "\(coordinator.dictionaryEntries.count) " + mText("sparade ord", "saved words")
        case .settings: mText("Ditt Mumla", "Your Mumla")
        }
    }
}

private enum MainSection: String, CaseIterable, Identifiable {
    case dictate, meetings, history, dictionary, settings
    var id: Self { self }
    var title: String {
        switch self {
        case .dictate: mText("Diktera", "Dictate")
        case .meetings: mText("Möten", "Meetings")
        case .history: mText("Historik", "History")
        case .dictionary: mText("Ordlista", "Dictionary")
        case .settings: mText("Inställningar", "Settings")
        }
    }
    var symbol: String {
        switch self {
        case .dictate: "record.circle"
        case .meetings: "person.2"
        case .history: "clock"
        case .dictionary: "text.book.closed"
        case .settings: "slider.horizontal.3"
        }
    }
}

private struct OnboardingView: View {
    @MumlaTheme private var palette
    @ObservedObject var coordinator: AppCoordinator
    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack {
                MumlaWordmark()
                Spacer()
                Text("\(coordinator.onboardingStep.rawValue + 1) / 5").mumlaFont(.caption).foregroundStyle(palette.secondary)
            }
            VStack(alignment: .leading, spacing: 12) {
                Text(title).mumlaFont(size: 30, weight: .semibold)
                Text(detail).mumlaFont(size: 15).foregroundStyle(palette.secondary).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
            HStack {
                Button { coordinator.completeOnboarding() } label: { Text(mText("Senare", "Later")).padding(12) }.buttonStyle(MumlaKeyStyle())
                Spacer()
                Button { advance() } label: {
                    Label(mText("Fortsätt", "Continue"), systemImage: "arrow.right").padding(.horizontal, 16).frame(height: 42)
                }.buttonStyle(MumlaKeyStyle(prominent: true))
            }
        }.padding(36).frame(width: 470).background { MumlaBackdrop() }
            .mumlaFont(.body)
    }
    private var title: String {
        switch coordinator.onboardingStep {
        case .value: mText("Dina ord. På din Mac.", "Your words. On your Mac.")
        case .microphone: mText("Din mikrofon", "Your microphone")
        case .accessibility: mText("Skriv där du är", "Write where you are")
        case .practice: mText("Prova Mumla", "Try Mumla")
        case .done: mText("Vi hörs.", "Ready when you are.")
        }
    }
    private var detail: String {
        switch coordinator.onboardingStep {
        case .value: mText("Privat diktering. Ljud och text stannar hos dig.", "Private dictation. Your audio and text stay with you.")
        case .microphone: mText("Ge Mumla tillgång till mikrofonen för att diktera.", "Give Mumla microphone access to dictate.")
        case .accessibility: mText("Tillåt inmatningsövervakning för dikteringstangenten och Hjälpmedel för att klistra in i andra appar.", "Allow Input Monitoring for the hotkey and Accessibility to paste into other apps.")
        case .practice: mText("Håll", "Hold") + " \(coordinator.settings.triggerKey.displayName). " + mText("Släpp för att skriva.", "Release to write.")
        case .done: mText("Mumla finns i menyraden. Hämta svenska för att börja.", "Mumla lives in the menu bar. Download Swedish to begin.")
        }
    }
    private func advance() {
        switch coordinator.onboardingStep {
        case .microphone: Task { await coordinator.requestMicrophonePermission(); coordinator.advanceOnboarding() }
        case .accessibility: coordinator.requestHotkeyPermission(); coordinator.requestAccessibilityPermission(); coordinator.advanceOnboarding()
        case .practice: coordinator.showPracticePill(); coordinator.advanceOnboarding()
        case .done: coordinator.completeOnboarding()
        case .value: coordinator.advanceOnboarding()
        }
    }
}

import MumlaCore
import MumlaUI
import SwiftUI

struct MumlaHomeView: View {
    @MumlaTheme private var palette
    @ObservedObject var session: DictationSession
    @ObservedObject var voiceNotes: VoiceNotes
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var keyboardLauncher = KeyboardSessionLauncher.shared
    @State private var tab = HomeTab.dictate
    @State private var pressedTab: HomeTab?
    @State private var showSettings = false
    @State private var showKeyboard = false
    @State private var showAddWord = false
    @State private var showDiscardAudio = false
    @State private var query = ""

    var body: some View {
        Group {
            if palette.skin == .native { nativeShell }
            else { classicShell }
        }
        .tint(palette.accent)
        .mumlaAppearance()
        .mumlaFont(.body)
        .onChange(of: tab) { _, _ in MumlaFeedback.latch() }
        .onChange(of: session.error) { _, error in if error != nil { MumlaFeedback.error() } }
        .sheet(isPresented: $showSettings) { MumlaSettingsSheet(session: session) }
        .sheet(isPresented: $showKeyboard) { KeyboardSetupSheet(session: session) }
        .sheet(isPresented: $showAddWord) { AddWordSheet(session: session) }
        .sheet(item: $session.selectedRecord) { record in TranscriptSheet(record: record, session: session) }
        .alert("Mumla", isPresented: Binding(get: { session.error != nil && !showKeyboard }, set: { if !$0 && !showKeyboard { session.error = nil } })) {
            Button("OK", role: .cancel) { session.error = nil }
        } message: { Text(session.error ?? "") }
        .alert(mText("Radera osparat ljud?", "Discard unsaved audio?"), isPresented: $showDiscardAudio) {
            Button(mText("Radera", "Discard"), role: .destructive) { session.discardPendingAudio() }
            Button(mText("Avbryt", "Cancel"), role: .cancel) {}
        } message: { Text(mText("Det här klippet har inget sparat transkript än.", "This clip does not have a saved transcript yet.")) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && session.state == .recording { Task { await session.finish() } }
            if phase == .active {
                voiceNotes.refresh()
                session.refreshPendingAudio()
                session.prepareKeyboardModel()
                activateKeyboardIfRequested()
            }
        }
        .task {
            session.prepareKeyboardModel()
            activateKeyboardIfRequested()
        }
        .onChange(of: keyboardLauncher.requestID) { _, _ in activateKeyboardIfRequested() }
        .onOpenURL { url in
            guard let destination = KeyboardSessionDestination(url: url) else { return }
            showKeyboard = true
            if destination == .start { keyboardLauncher.requestStart() }
        }
    }

    private var classicShell: some View {
        ZStack {
            MumlaBackdrop()
            VStack(spacing: 12) {
                HStack {
                    MumlaWordmark()
                    Spacer()
                    if tab == .dictate && !session.modelReady {
                        MumlaIconButton("arrow.down", label: mText("Hämta språkmodell", "Download language model")) {
                            Task { await session.install() }
                        }.disabled(session.isInstalling)
                    }
                    MumlaIconButton("keyboard", label: mText("Mumla-tangentbord", "Mumla keyboard")) { showKeyboard = true }
                        .accessibilityIdentifier("keyboard.setup")
                    MumlaIconButton("slider.horizontal.3", label: mText("Inställningar", "Settings")) { showSettings = true }
                }.frame(height: 44)
                if tab == .dictate {
                    dictate
                } else {
                    ScrollView {
                        Group {
                            if tab == .history { history }
                            else if tab == .voiceNotes {
                                VoiceNotesSection(inbox: voiceNotes, playbackAllowed: session.state == .idle && !session.keyboardSnapshot.isAlive())
                            }
                            else { dictionary }
                        }.padding(.bottom, 16)
                    }.scrollIndicators(.hidden)
                }
            }
            .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 8)
            .frame(maxWidth: tab == .dictate ? 900 : 640).frame(maxWidth: .infinity)

        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(palette.background)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { tabBar }
    }

    private var nativeShell: some View {
        TabView(selection: $tab) {
            ForEach(HomeTab.allCases) { item in
                NavigationStack {
                    Group {
                        if item == .dictate { dictate }
                        else {
                            ScrollView {
                                Group {
                                    if item == .history { history }
                                    else if item == .voiceNotes {
                                        VoiceNotesSection(inbox: voiceNotes, playbackAllowed: session.state == .idle && !session.keyboardSnapshot.isAlive())
                                    } else { dictionary }
                                }.padding(.bottom, 16)
                            }
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .frame(maxWidth: item == .dictate ? 900 : 640).frame(maxWidth: .infinity)
                    .background(palette.background)
                    .navigationTitle(item == .dictate ? "Mumla" : item.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            if item == .dictate && !session.modelReady {
                                Button { Task { await session.install() } } label: { Image(systemName: "arrow.down") }
                                    .disabled(session.isInstalling)
                                    .accessibilityLabel(mText("Hämta språkmodell", "Download language model"))
                            }
                            Button { showKeyboard = true } label: { Image(systemName: "keyboard") }
                                .accessibilityLabel(mText("Mumla-tangentbord", "Mumla keyboard"))
                                .accessibilityIdentifier("keyboard.setup")
                            Button { showSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                                .accessibilityLabel(mText("Inställningar", "Settings"))
                                .accessibilityIdentifier("settings.open")
                        }
                    }
                }
                .tabItem { Label(item.title, systemImage: item.symbol) }
                .tag(item)
                .accessibilityIdentifier("tab.\(item.rawValue)")
            }
        }
    }

    private func activateKeyboardIfRequested() {
        guard keyboardLauncher.consumeStart(isForeground: scenePhase == .active && UIApplication.shared.applicationState == .active) else { return }
        showSettings = false
        showAddWord = false
        session.selectedRecord = nil
        showKeyboard = true
        Task { await session.startKeyboardSession() }
    }

    private var dictate: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width > geometry.size.height * 1.3
            let compact = geometry.size.height < 560
            Group {
                if wide {
                    HStack(alignment: .center, spacing: 16) {
                        VStack(spacing: 10) {
                            display(compact: true)
                            MumlaInputMeter(level: session.samples.last ?? 0, samples: session.samples, active: session.state == .recording, compact: true)
                        }
                        VStack(spacing: 12) {
                            transport(compact: true)
                            latestTranscript
                        }
                    }
                } else {
                    VStack(spacing: compact ? 12 : 18) {
                        display(compact: compact)
                        MumlaInputMeter(level: session.samples.last ?? 0, samples: session.samples, active: session.state == .recording, compact: compact)
                        Spacer(minLength: 0)
                        transport(compact: compact)
                        latestTranscript
                    }.frame(maxWidth: 640, maxHeight: 630)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private func display(compact: Bool) -> some View {
        MumlaRecorderDisplay(
            status: displayStatus,
            detail: session.elapsed >= 540 && session.state == .recording
                ? mText("Stopp vid 10 minuter", "Stops at 10 minutes") : recordingTitle,
            elapsed: session.elapsed,
            recording: session.state == .recording,
            compact: compact
        )
    }

    private func transport(compact: Bool) -> some View {
        HStack(alignment: .center, spacing: 10) {
            MumlaTransportKey("xmark", title: session.hasPendingAudio ? mText("Radera klipp", "Discard clip") : mText("Avbryt", "Cancel"), compact: compact) {
                if session.state == .recording { session.cancel() }
                else { showDiscardAudio = true }
            }
                .disabled(session.state != .recording && (session.state != .idle || !session.hasPendingAudio || session.keyboardSnapshot.isAlive()))
            MumlaTransportKey(
                session.state == .recording ? "stop.fill" : session.hasPendingAudio ? "arrow.clockwise" : "circle.fill",
                title: session.state == .recording ? mText("Stoppa", "Stop") : session.hasPendingAudio ? mText("Fortsätt", "Resume") : mText("Spela in", "Record"),
                primary: true, active: session.state == .recording,
                busy: session.state == .transcribing || session.state == .requestingPermission,
                compact: compact
            ) {
                Task {
                    if session.state == .recording { await session.finish() }
                    else if session.hasPendingAudio { await session.transcribePending() }
                    else { await session.record() }
                }
            }
            .disabled(!session.modelReady || session.state == .transcribing || session.state == .requestingPermission || session.keyboardSnapshot.isAlive() || session.isStartingKeyboard)
            .accessibilityIdentifier("recorder.record")
            MumlaTransportKey("text.alignleft", title: mText("Senaste", "Latest"), compact: compact) {
                MumlaFeedback.press()
                session.selectedRecord = session.history.first
            }
            .disabled(session.history.isEmpty)
            .accessibilityIdentifier("showLatestTranscript")
        }
        .padding(.horizontal, 10).padding(.vertical, compact ? 12 : 20).mumlaSurface(radius: 16)
    }

    private var latestTranscript: some View {
        MumlaTranscriptStrip(
            preview: session.history.first?.compactPreview,
            text: session.history.first?.text,
            copied: session.history.first.map { session.copiedID == $0.id } ?? false
        ) {
            if let record = session.history.first { session.copy(record) }
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionHeading(mText("Historik", "History"), count: session.history.count)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(palette.secondary)
                TextField(mText("Sök dikteringar", "Search dictations"), text: $query).textInputAutocapitalization(.never)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .accessibilityLabel(mText("Rensa sökning", "Clear search"))
                }
            }.padding(16).mumlaRecess(radius: 10)
            if filteredHistory.isEmpty && query.isEmpty {
                MumlaEmptyState(mText("Inga dikteringar än", "No dictations yet"), symbol: "text.alignleft",
                                detail: mText("Spela in i Diktera eller använd Mumla-tangentbordet. De \(DictationHistoryStore.defaultLimit) senaste dikteringarna sparas här, bara på den här iPhonen.",
                                              "Record in Dictate or use the Mumla keyboard. Your latest \(DictationHistoryStore.defaultLimit) dictations are saved here, only on this iPhone."),
                                actionTitle: mText("Diktera", "Dictate"), actionSymbol: "waveform") { tab = .dictate }
            } else if filteredHistory.isEmpty {
                MumlaEmptyState(mText("Inga träffar för ”\(query)”", "No results for “\(query)”"), symbol: "magnifyingglass",
                                detail: mText("Sök på ett annat ord ur texten.", "Try another word from the text."),
                                actionTitle: mText("Rensa sökning", "Clear search"), actionSymbol: "xmark") { query = "" }
            }
            ForEach(filteredHistory) { record in TranscriptRow(record: record) { session.selectedRecord = record } }
        }
    }

    private var dictionary: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                sectionHeading(mText("Dina ord", "Your words"), count: session.dictionary.count)
                Spacer()
                // The empty state carries the Add word key, so the list has one entry point at a time.
                if !session.dictionary.isEmpty || session.removedWord != nil {
                    MumlaIconButton("plus", label: mText("Lägg till ord", "Add word")) { showAddWord = true }
                }
            }
            if session.dictionary.isEmpty && session.removedWord == nil {
                MumlaEmptyState(mText("Lär Mumla dina ord", "Teach Mumla your words"), symbol: "text.book.closed",
                                detail: mText("Lägg till namn och fackord som Mumla hör fel. Till exempel ”kuber netes” → ”Kubernetes”.",
                                              "Add names and terms that Mumla mishears. For example “kuber netes” → “Kubernetes”."),
                                actionTitle: mText("Lägg till ord", "Add word")) { showAddWord = true }
            }
            ForEach(session.dictionary) { entry in
                if let removed = session.removedWord, removed.nextID == entry.id { undoRow(removed) }
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(entry.replacement).mumlaFont(.headline)
                        Text(entry.original).mumlaFont(.subheadline).foregroundStyle(palette.secondary)
                    }
                    Spacer()
                    Button(role: .destructive) { session.deleteWord(entry) } label: {
                        Image(systemName: "trash").mumlaFont(size: 18).frame(width: 44, height: 44)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                        .buttonStyle(MumlaKeyStyle())
                        .accessibilityLabel(mText("Ta bort", "Delete") + " " + entry.replacement)
                }.padding(.vertical, 8)
                Divider()
            }
            if let removed = session.removedWord, removed.nextID == nil { undoRow(removed) }
        }.onDisappear { session.clearRemovedWord() }
    }

    @ViewBuilder private func undoRow(_ removed: RemovedDictionaryEntry) -> some View {
        MumlaUndoRow(mText("”\(removed.entry.replacement)” togs bort", "“\(removed.entry.replacement)” deleted")) { session.undoDeleteWord() }
            .padding(.vertical, 8)
        Divider()
    }

    private var tabBar: some View {
        HStack(spacing: 5) {
            ForEach(HomeTab.allCases) { item in
                Button { tab = item } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.symbol).mumlaFont(size: 16, weight: .medium)
                        if verticalSizeClass != .compact {
                            Text(item.title.uppercased()).mumlaFont(size: 10, weight: .medium)
                                .lineLimit(1).minimumScaleFactor(0.85)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    // Four fixed keys: as in the system tab bar, large text shows on touch and hold instead.
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
                .accessibilityShowsLargeContentViewer { Label(item.title, systemImage: item.symbol) }
                .buttonStyle(MumlaStereoKeyStyle(isLatched: (pressedTab ?? tab) == item, height: verticalSizeClass == .compact ? 48 : 72) { pressed in
                    if pressed {
                        MumlaFeedback.press()
                        pressedTab = item
                        if tab != item { MumlaFeedback.prepareLatch() }
                    } else if pressedTab == item {
                        pressedTab = nil
                    }
                })
                .accessibilityLabel(item.title)
                .accessibilityIdentifier("tab.\(item.rawValue)")
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
        .padding(8).mumlaRecess(radius: 13).frame(maxWidth: 520)
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 6)
        .background { MumlaGlassPanel() }
    }

    private func sectionHeading(_ title: String, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if palette.skin == .classic { Text(title).mumlaFont(size: 32, weight: .semibold).lineLimit(1).minimumScaleFactor(0.5) }
            Text("\(count) " + mText("sparade", "saved")).mumlaFont(.subheadline).foregroundStyle(palette.secondary)
        }
    }
    private var filteredHistory: [DictationRecord] { session.history.filter { query.isEmpty || $0.text.localizedCaseInsensitiveContains(query) } }
    private var displayStatus: String {
        if session.keyboardSnapshot.isAlive() { return mText("TANGENTBORD", "KEYBOARD") }
        if session.isInstalling { return mText("HÄMTAR", "LOADING") }
        switch session.state {
        case .recording: return "REC"
        case .transcribing: return mText("BEARBETAR", "PROCESSING")
        case .requestingPermission: return mText("MIKROFON", "MICROPHONE")
        case .idle: return session.modelReady ? "STANDBY" : mText("EJ REDO", "NOT READY")
        }
    }
    private var recordingTitle: String {
        if session.keyboardSnapshot.isAlive() { return mText("Tangentbordssession aktiv", "Keyboard session active") }
        if session.isInstalling { return mText("Förbereder svenska", "Preparing Swedish") + " \(Int(session.progress.fraction * 100)) %" }
        switch session.state {
        case .recording: return mText("Lyssnar", "Listening")
        case .transcribing: return mText("Skriver dina ord", "Transcribing")
        case .requestingPermission: return mText("Väntar på mikrofonen", "Waiting for microphone")
        case .idle: return session.modelReady ? mText("Redo att lyssna", "Ready to listen") : mText("Hämta svenska för att börja", "Download Swedish to begin")
        }
    }
}

private enum HomeTab: String, CaseIterable, Identifiable {
    case dictate, voiceNotes, history, dictionary
    var id: Self { self }
    var title: String {
        switch self {
        case .dictate: mText("Diktera", "Dictate")
        case .voiceNotes: mText("Röstnoter", "Voice Notes")
        case .history: mText("Historik", "History")
        case .dictionary: mText("Ordlista", "Dictionary")
        }
    }
    var symbol: String {
        switch self {
        case .dictate: "waveform"
        case .voiceNotes: "waveform.circle"
        case .history: "clock"
        case .dictionary: "text.book.closed"
        }
    }
}

private struct TranscriptRow: View {
    @MumlaTheme private var palette
    var record: DictationRecord
    var open: () -> Void
    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                }.mumlaFont(.caption).foregroundStyle(palette.secondary)
                Text(record.text).mumlaFont(size: 16).lineSpacing(4).lineLimit(3).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }.padding(20).mumlaSurface(radius: 10)
        }.buttonStyle(.plain).accessibilityIdentifier("history.transcript")
    }
}

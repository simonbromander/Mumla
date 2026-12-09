import AppKit
import AVFoundation
import Carbon
import Foundation
import MumlaAudio
import MumlaCore
import MumlaFormatting
import MumlaUI

@MainActor
final class AppCoordinator: ObservableObject {
    let textModel: QwenTextModel
    @Published var pillState: PillState = .hidden
    @Published private(set) var inputLevel: Double = 0
    @Published private(set) var waveformSamples = Array(repeating: 0.0, count: 43)
    @Published var history: [DictationRecord] = []
    @Published var dictionaryEntries: [DictionaryEntry] = []
    @Published var languageMode: LanguageMode = .automatic
    @Published var settings: AppSettings = .default
    @Published var isOnboardingVisible = false { didSet { meetingDetection.activityChanged() } }
    @Published var onboardingStep: OnboardingStep = .value
    @Published var launchAtLoginStatus: LaunchAtLoginStatus = .disabled
    @Published var modelDirectory: URL?
    @Published var modelInstallProgress: ModelInstallProgress = .idle
    @Published var statusText: String = "Ready"
    @Published private(set) var hotkeyMonitorStatus: HotkeyMonitorStatus = .stopped
    @Published private(set) var djiMicButtonStatus: DJIMicButtonStatus = .off
    @Published var hotkeyGestureStage: HotkeyGestureStage = .waiting
    @Published private(set) var settingsOpenRequest: UUID?
    @Published private(set) var meetingsOpenRequest: UUID?
    @Published private(set) var isMeetingActive = false
    private var isMeetingProcessing = false
    lazy var meetingDetection: MeetingDetectionCoordinator = {
        let result = MeetingDetectionCoordinator()
        result.canSuggest = { [weak self] in
            guard let self else { return false }
            return !self.isInstallingAppUpdate && !self.hasNonMeetingActivity && !self.meetings.isCapturing &&
                !self.isMeetingProcessing && !self.isOnboardingVisible && !IsSecureEventInputEnabled() &&
                self.meetings.availabilityMessage == nil
        }
        result.onStart = { [weak self] detected, title in
            guard let self, !self.hasNonMeetingActivity, !self.meetings.isCapturing, !self.isInstallingAppUpdate else { return }
            self.meetings.refreshSources()
            guard self.meetings.sources.contains(where: { $0.id == detected.id && $0.bundleID == detected.bundleID }) else {
                self.meetings.error = mText("Mötesappen är inte längre tillgänglig.", "The meeting app is no longer available.")
                self.openMeetings(); return
            }
            self.meetings.prepareSuggestedMeeting(title: title)
            await self.meetings.start()
            if !self.meetings.isCapturing { self.openMeetings() }
        }
        return result
    }()
    lazy var meetings: MeetingCoordinator = {
        let result = MeetingCoordinator(directory: historyStore.directory, modelDirectory: { [weak self] in self?.modelDirectory })
        result.microphoneUID = { [weak self] in
            self?.refreshInputDevices()
            return self?.connectedPinnedInputDeviceUID()
        }
        result.canStart = { [weak self] in
            guard let self else { return false }
            return !self.isInstallingAppUpdate && self.activeMode == nil && self.pendingStartID == nil && self.inFlightOperations == 0
        }
        result.canProcess = { [weak self] in
            guard let self else { return false }
            return !self.isInstallingAppUpdate && self.activeMode == nil && self.pendingStartID == nil && self.inFlightOperations == 0
        }
        result.onActivityChanged = { [weak self] capturing, processing in
            if capturing { self?.hidePillTask?.cancel(); self?.pasteVerificationTask?.cancel(); self?.editObserver.cancel() }
            self?.isMeetingActive = capturing; self?.isMeetingProcessing = processing; self?.refreshUpdateActivity()
        }
        result.onRecordingUpdate = { [weak self] elapsed, level, paused in
            guard let self else { return }
            let wasRecording: Bool
            if case .handsFree = self.pillState { wasRecording = true } else { wasRecording = false }
            let needsPresentation = self.pillState == .hidden || wasRecording == paused
            self.pillState = paused ? .message(mText("Möte pausat", "Meeting paused")) : .handsFree(elapsedSeconds: elapsed)
            self.inputLevel = level
            self.waveformSamples.removeFirst(); self.waveformSamples.append(level)
            if needsPresentation { self.showPill?() }
        }
        result.onRecordingEnded = { [weak self] interrupted in
            guard let self else { return }
            if interrupted {
                self.pillState = .message(mText("Mötet avbröts · inspelningen sparad", "Meeting interrupted · recording saved"))
                self.showPill?()
                self.scheduleHidePill(after: .seconds(12))
            } else { self.pillState = .hidden; self.hidePill?() }
        }
        return result
    }()
    @Published private(set) var isBusyForAppUpdate = false
    @Published private(set) var inputDevices: [AudioInputDevice] = []
    @Published private(set) var isFormattingDictation = false
    @Published private(set) var dictationFormattingStatus: String?
    /// The mode for the dictation in progress. Set when recording starts, changeable from the pill.
    @Published private(set) var activeDictationStyle: DictationStyle = .original
    /// The app the dictation will paste into. Nil when Mumla itself is in front.
    @Published private(set) var dictationApp: DictationApp?
    /// Command Mode: Shift is held with the trigger key. The speech becomes an edit of the selected text.
    @Published private(set) var isCommandDictation = false
    /// The text selected when Command Mode started. Nil when nothing usable is selected.
    @Published private(set) var commandSelection: String?
    /// The text model is editing a selection. The pill says "editing" instead of "formatting".
    @Published private(set) var isEditingSelection = false
    /// Correction learning compares the field with dictated words, so it skips text the model wrote for a command.
    private var lastInsertionWasCommand = false

    /// The recorder pill shows mode keys while a dictation records. Meetings and the minimal overlay do not.
    var showsDictationModes: Bool {
        guard !isMeetingActive, settings.dictationOverlayStyle == .recorder else { return false }
        switch pillState { case .listening, .handsFree: return activeMode != nil; default: return false }
    }
    @Published private(set) var appleTextModelAvailability: FormattingAvailability = .modelNotReady
    private(set) var lastRecordingStartupMilliseconds: Double?
    private(set) var isInstallingAppUpdate = false

    var showPill: (() -> Void)?
    var hidePill: (() -> Void)?
    var showMainWindow: (() -> Void)?
    var quit: (() -> Void)?
    var triggerKeyChanged: ((DictationTriggerKey) -> Void)?
    var requestHotkeyAccess: (() -> Void)?
    var djiMicButtonEnabledChanged: ((Bool) -> Void)?
    var middleMouseButtonEnabledChanged: ((Bool) -> Void)?
    var requestDJIMicAccess: (() -> Void)?
    var retryDJIMicButton: (() -> Void)?
    var quitDJIMicHelper: (() -> Void)?

    private let recorder: MicrophoneRecorder
    private var transcriber: LocalPianissimoTranscriber?
    private let modelInstaller: ModelInstaller
    private let historyStore: DictationHistoryStore
    private let dictionaryStore: DictionaryStore
    private let settingsStore: AppSettingsStore
    private let pasteboard: NSPasteboard
    private let inserter: ClipboardTextInserter
    private let dictationFormatter: LocalTranscriptFormatter
    private let appleFormatter: LocalTranscriptFormatter
    private let textPreferences: UserDefaults
    private var formattingTask: Task<FormattingResult, Never>?
    private let correctionLearner = CorrectionLearner()
    private let editObserver = FocusedFieldEditObserver()

    private var activeMode: RecordingMode? {
        didSet {
            if activeMode == nil { activeDJIMicReceiverID = nil }
            refreshUpdateActivity()
        }
    }
    private var activeDJIMicReceiverID: UInt64?
    private var pendingDJIMicStart: (id: UUID, receiverID: UInt64)?
    private var recordingStartedAt: Date?
    #if DEBUG
    /// Design snapshots show the fully set-up app regardless of this Mac's permissions.
    var setupSnapshotOverride = false
    #endif
    /// Recording that started the moment the trigger went down, before the hold was confirmed.
    private var earlyRecording: EarlyRecording?
    private var lastRecordingStartedEarly = false
    private var elapsedTimer: Timer?
    private var modelInstallTask: Task<Void, Never>? { didSet { refreshUpdateActivity() } }
    private var hidePillTask: Task<Void, Never>?
    private var pasteVerificationTask: Task<Void, Never>?
    private var pendingStartID: UUID? { didSet { refreshUpdateActivity() } }
    private var inFlightOperations = 0 { didSet { refreshUpdateActivity() } }
    private var insertionTarget: FocusedTextTargetSnapshot?
    /// The app in front when recording started. Used to find its text field again before pasting.
    private var recordingProcessID: pid_t?
    private var appActivationObserver: NSObjectProtocol?
    private var inputDeviceObserver: AnyObject?
    private let inputDeviceProvider: () -> [AudioInputDevice]

    init(
        recorder: MicrophoneRecorder,
        transcriber: LocalPianissimoTranscriber?,
        modelInstaller: ModelInstaller = ModelInstaller(),
        historyStore: DictationHistoryStore,
        dictionaryStore: DictionaryStore,
        settingsStore: AppSettingsStore,
        modelDirectory: URL?,
        pasteboard: NSPasteboard = .general,
        inserter: ClipboardTextInserter? = nil,
        textModel: QwenTextModel = QwenTextModel(),
        dictationFormatter: LocalTranscriptFormatter? = nil,
        appleFormatter: LocalTranscriptFormatter = .apple,
        textPreferences: UserDefaults = .standard,
        inputDeviceProvider: @escaping () -> [AudioInputDevice] = AudioInputDevices.available
    ) {
        self.recorder = recorder
        self.transcriber = transcriber
        self.modelInstaller = modelInstaller
        self.historyStore = historyStore
        self.dictionaryStore = dictionaryStore
        self.settingsStore = settingsStore
        self.modelDirectory = modelDirectory
        self.pasteboard = pasteboard
        self.inserter = inserter ?? ClipboardTextInserter(pasteboard: pasteboard)
        self.textModel = textModel
        self.dictationFormatter = dictationFormatter ?? textModel.formatter
        self.appleFormatter = appleFormatter
        self.textPreferences = textPreferences
        self.inputDeviceProvider = inputDeviceProvider
    }

    func bootstrap() {
        meetings.bootstrap()
        appActivationObserver = FocusedTextTargetInspector.prepareActivatedApps()
        settings = (try? settingsStore.load()) ?? .default
        languageMode = settings.languageMode
        triggerKeyChanged?(settings.triggerKey)
        djiMicButtonEnabledChanged?(settings.djiMicButtonEnabled)
        middleMouseButtonEnabledChanged?(settings.middleMouseButtonEnabled)
        refreshLaunchAtLoginStatus()
        history = (try? historyStore.load()) ?? []
        dictionaryEntries = (try? dictionaryStore.load()) ?? []
        refreshInputDevices()
        inputDeviceObserver = AudioInputDevices.observeChanges { [weak self] in
            Task { @MainActor in self?.refreshInputDevices() }
        }
        statusText = modelDirectory == nil ? "Model missing" : "Ready"

        if !settings.onboardingCompleted {
            isOnboardingVisible = true
            onboardingStep = .value
            showMainWindow?()
        }
        meetingDetection.configure(enabled: settings.suggestMeetingRecording && meetings.availabilityMessage == nil,
                                   useCalendar: settings.useMeetingCalendar)
    }

    var isInstallingModel: Bool {
        modelInstallTask != nil
    }

    var transcriptFormatter: LocalTranscriptFormatter {
        settings.textModelProvider == .appleIntelligence ? appleFormatter : dictationFormatter
    }

    var transcriptSummarizer: LocalTranscriptSummarizer {
        settings.textModelProvider == .appleIntelligence ? .apple : textModel.summarizer
    }

    func refreshAppleTextModelAvailability() {
        let language: MumlaLanguage
        switch settings.languageMode {
        case .automatic: language = settings.lastLanguage
        case .swedish: language = .swedish
        case .english: language = .english
        }
        appleTextModelAvailability = LocalTranscriptFormatter.appleAvailability(language)
    }

    func setAppUpdateInstallationInProgress(_ inProgress: Bool) {
        isInstallingAppUpdate = inProgress
        if inProgress { meetings.suspendProcessing() } else { meetings.resumeProcessing() }
        meetingDetection.activityChanged()
    }

    private func refreshUpdateActivity() {
        let busy = activeMode != nil || pendingStartID != nil || inFlightOperations > 0 || modelInstallTask != nil || isMeetingActive || isMeetingProcessing
        if isBusyForAppUpdate != busy { isBusyForAppUpdate = busy }
        meetingDetection.activityChanged(recordingMeeting: isMeetingActive)
    }

    var hasNonMeetingActivity: Bool {
        activeMode != nil || pendingStartID != nil || inFlightOperations > 0 || modelInstallTask != nil
    }

    var isLaunchAtLoginRequested: Bool {
        launchAtLoginStatus.isRequested
    }

    func requestMicrophonePermission() async {
        let granted = await recorder.microphonePermissionGranted()
        statusText = granted ? "Microphone ready" : "Microphone permission needed"
    }

    func requestAccessibilityPermission() {
        AccessibilityPermission.request()
        statusText = AccessibilityPermission.isTrusted ? "Accessibility ready" : "Accessibility permission needed"
    }

    func updateHotkeyStatus(_ status: HotkeyMonitorStatus) {
        hotkeyMonitorStatus = status
    }

    func requestHotkeyPermission() {
        requestHotkeyAccess?()
    }

    func updateDJIMicButtonStatus(_ status: DJIMicButtonStatus) { djiMicButtonStatus = status }

    var djiMicButtonStatusText: String {
        switch djiMicButtonStatus {
        case .off: mText("Av", "Off")
        case .paused: mText("Pausad", "Paused")
        case .permissionRequired: mText("Tillåt inmatningsövervakning", "Allow Input Monitoring")
        case .waitingForReceiver: mText("Anslut mottagaren via USB", "Connect the receiver by USB")
        case .ready: mText("Knappen är redo", "Button ready")
        case .receiverUnavailable: mText("Mottagaren är upptagen eller otillgänglig", "Receiver busy or unavailable")
        case .helperRunning: mText("Avsluta DJI Mic Mumla", "Quit DJI Mic Mumla")
        }
    }

    func setMiddleMouseButtonEnabled(_ enabled: Bool) {
        guard settings.middleMouseButtonEnabled != enabled else { return }
        var updated = settings
        updated.middleMouseButtonEnabled = enabled
        do {
            try settingsStore.save(updated)
            settings = updated
            // Keeping the click away from other apps needs Accessibility.
            if enabled, !AccessibilityPermission.isTrusted { AccessibilityPermission.request() }
            middleMouseButtonEnabledChanged?(enabled)
        } catch { statusText = "Settings save failed" }
    }

    func setDJIMicButtonEnabled(_ enabled: Bool) {
        guard settings.djiMicButtonEnabled != enabled else { return }
        var updated = settings
        updated.djiMicButtonEnabled = enabled
        do {
            try settingsStore.save(updated)
            settings = updated
            if !enabled, pendingStartID == pendingDJIMicStart?.id { pendingStartID = nil; pendingDJIMicStart = nil }
            djiMicButtonEnabledChanged?(enabled)
            if enabled { requestDJIMicAccess?() }
        } catch { statusText = "Settings save failed" }
    }

    func djiMicButtonPressed(receiverID: UInt64) async {
        guard settings.djiMicButtonEnabled, !isInstallingAppUpdate else { return }
        if pendingStartID != nil {
            pendingStartID = nil
            pendingDJIMicStart = nil
        } else if activeMode != nil {
            await finishDictation()
        } else if IsSecureEventInputEnabled() {
            showSecureInputWarning()
        } else {
            await startDictation(mode: .handsFree, djiReceiverID: receiverID)
        }
    }

    func djiMicReceiverDisconnected(_ receiverID: UInt64) async {
        if pendingDJIMicStart?.receiverID == receiverID, pendingDJIMicStart?.id == pendingStartID {
            pendingStartID = nil
            pendingDJIMicStart = nil
        }
        if activeDJIMicReceiverID == receiverID { await finishDictation() }
    }

    var hotkeyStatusText: String {
        switch hotkeyMonitorStatus {
        case .active: settings.triggerKey.displayName + " " + mText("redo", "ready")
        case .stopped: mText("Dikteringstangent inaktiv", "Hotkey inactive")
        case .inputMonitoringRequired: mText("Tillåt inmatningsövervakning", "Allow Input Monitoring")
        case .unavailable: mText("Anslut dikteringstangenten igen", "Reconnect hotkey")
        }
    }

    var hotkeyDiagnosticText: String {
        switch hotkeyGestureStage {
        case .waiting: mText("Ingen tangent mottagen", "No trigger received")
        case .pressed: mText("Tangent nedtryckt", "Trigger pressed")
        case .holdStarted: mText("Hålltryck mottaget", "Hold received")
        case .released: mText("Tangent släppt", "Trigger released")
        case .handsFree: mText("Dubbeltryck mottaget", "Double-tap received")
        case .cancelled: mText("Kortkommando avbröt", "Shortcut cancelled")
        case .secureInputBlocked: mText("Säker inmatning blockerar", "Secure Input blocks hotkey")
        }
    }

    func copyHotkeyDiagnostics() {
        let info = Bundle.main.infoDictionary ?? [:]
        let microphone = switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: "authorized"
        case .denied: "denied"
        case .restricted: "restricted"
        case .notDetermined: "not requested"
        @unknown default: "unknown"
        }
        let diagnostic = [
            "Mumla \(info["CFBundleShortVersionString"] ?? "dev") (\(info["CFBundleVersion"] ?? "dev"))",
            "Distribution: \(info["MumlaDistribution"] ?? "dev")",
            "Bundle: \(Bundle.main.bundleIdentifier ?? "unbundled")",
            "Trigger: \(settings.triggerKey.rawValue)\(settings.middleMouseButtonEnabled ? " + middle mouse button" : "")",
            "Input Monitoring: \(CGPreflightListenEventAccess())",
            "Accessibility: \(AccessibilityPermission.isTrusted)",
            "Secure Input: \(IsSecureEventInputEnabled())",
            "Microphone: \(microphone)",
            "Listener: \(hotkeyMonitorStatus)",
            "DJI button: \(settings.djiMicButtonEnabled ? String(describing: djiMicButtonStatus) : "off")",
            "Gesture: \(hotkeyGestureStage.rawValue)",
            "Paste: \(inserter.lastOutcome.rawValue)",
            "Model installed: \(modelDirectory != nil)",
            "Recording startup: \(lastRecordingStartupMilliseconds.map { String(format: lastRecordingStartedEarly ? "%.0f ms (after key press)" : "%.0f ms (after gesture)", $0) } ?? "not measured")",
            "Working: \(isBusyForAppUpdate)"
        ].joined(separator: "\n")
        pasteboard.clearContents()
        _ = pasteboard.setString(diagnostic, forType: .string)
    }

    func startQuickDictation() async {
        await startDictation(mode: .quick)
    }

    func toggleHandsFreeDictation() async {
        if activeMode == .handsFree {
            await finishDictation()
        } else if activeMode == nil {
            await startDictation(mode: .handsFree)
        }
    }

    /// Shift was pressed with the trigger key. Hands-free dictation is not changed.
    func requestCommandMode() {
        guard !isMeetingActive, !isInstallingAppUpdate, activeMode == nil || activeMode == .quick, !isCommandDictation else { return }
        isCommandDictation = true
        if activeMode == .quick { captureCommandSelection() }
    }

    private func captureCommandSelection() {
        commandSelection = insertionTarget.flatMap(FocusedTextTargetInspector.selectedText(for:))
    }

    private func endCommandMode() {
        isCommandDictation = false
        commandSelection = nil
    }

    func controlTapped() async {
        endCommandMode()
        if activeMode == .handsFree {
            await finishDictation()
        }
    }

    func finishDictation() async {
        let isCommand = isCommandDictation
        let selection = commandSelection
        endCommandMode()
        guard activeMode != nil else { pendingStartID = nil; return }
        inFlightOperations += 1
        defer { inFlightOperations -= 1 }
        hidePillTask?.cancel()
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        inputLevel = 0

        let audioURL: URL
        do {
            audioURL = try recorder.stop()
        } catch {
            showError(error.localizedDescription)
            return
        }

        let durationMilliseconds = recordingStartedAt.map { Date().timeIntervalSince($0) * 1000 }
        activeMode = nil
        pillState = .transcribing
        showPill?()

        do {
            let durationSeconds = durationMilliseconds.map { $0 / 1000 }
            let initialLanguage = initialTranscriptionLanguage(durationSeconds: durationSeconds)
            let rawText: String
            if let transcriber {
                let result = try await transcriber.transcribe(audioURL: audioURL, language: initialLanguage)
                rawText = result.text
            } else {
                showError("Download model first")
                return
            }

            let resolvedLanguage = resolvedLanguage(
                for: rawText,
                initialLanguage: initialLanguage,
                durationSeconds: durationSeconds
            )
            let text = currentNormalizer.normalize(rawText, language: resolvedLanguage)
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                pillState = .message("Didn't catch that")
                scheduleHidePill()
                return
            }

            let spoken = DictationRecord(text: text, language: resolvedLanguage, durationMilliseconds: durationMilliseconds)
            let target = currentInsertionTarget()
            if isCommand {
                // The selection may be readable only now, after an Electron app built its Accessibility tree.
                let selection = selection ?? target.flatMap(FocusedTextTargetInspector.selectedText(for:))
                await completeCommand(spoken, selection: selection, target: target)
            } else {
                try await completeDictation(spoken, target: target, style: activeDictationStyle)
            }
        } catch {
            showError(error.localizedDescription)
        }
    }

    /// The text field found when recording started. If none was found, look again in the same app:
    /// an Electron app builds its Accessibility tree during the recording. Never another app.
    private func currentInsertionTarget() -> FocusedTextTargetSnapshot? {
        if let insertionTarget { return insertionTarget }
        guard let recordingProcessID, recordingProcessID != getpid() else { return nil }
        insertionTarget = FocusedTextTargetInspector.captureEditableTarget(processID: recordingProcessID)
        return insertionTarget
    }

    func completeDictation(_ original: DictationRecord, target: FocusedTextTargetSnapshot?, style: DictationStyle? = nil) async throws {
        let style = style ?? settings.dictationStyle
        inFlightOperations += 1
        defer { inFlightOperations -= 1 }
        history = try historyStore.append(original)
        updateLastLanguage(original.language)
        dictationFormattingStatus = nil
        var record = original
        if style.usesTextModel {
            isFormattingDictation = true
            pillState = .transcribing
            showPill?()
            let formatter = transcriptFormatter
            let prompt = textPreferences.string(forKey: LocalTextPreferences.formattingKey) ?? ""
            let task = Task {
                // A user-triggered dictation is explicit work even when another app owns focus.
                await formatter.format(original.text, language: original.language, foreground: true, stylePrompt: prompt, style: style)
            }
            formattingTask = task
            let result = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
            formattingTask = nil
            isFormattingDictation = false
            textModel.refresh()
            if result.status == .cancelled || Task.isCancelled {
                dictationFormattingStatus = mText("Avbrutet. Originalet finns i historiken.", "Cancelled. Original saved in History.")
                pillState = .message(mText("Avbrutet", "Cancelled"))
                scheduleHidePill()
                return
            }
            dictationFormattingStatus = formattingStatusText(result.status, style: style)
            if result.status == .formatted {
                do {
                    let updated = try historyStore.applyFormatting(recordID: original.id, expectedText: original.text,
                                                                  formattedText: result.text, rewrite: style.rewritesWords)
                    if let formatted = updated.first(where: { $0.id == original.id }) {
                        history = updated
                        record = formatted
                    }
                } catch {
                    dictationFormattingStatus = mText("Kunde inte spara formatering. Använder originalet.", "Couldn't save formatting. Using the original.")
                }
            }
        }
        guard !Task.isCancelled else { return }
        lastInsertionWasCommand = false
        presentInsertion(await inserter.insert(record.text, target: target), record: record)
    }

    /// Command Mode: the spoken words are an instruction for the selected text, for example "gör det kortare".
    /// The local text model edits the selection, and the paste replaces it. History keeps the original selection.
    func completeCommand(_ spoken: DictationRecord, selection: String?, target: FocusedTextTargetSnapshot?) async {
        updateLastLanguage(spoken.language)
        guard let target, let selection else {
            dictationFormattingStatus = mText(
                "Markera text i ett textfält först. Håll sedan Shift och \(settings.triggerKey.displayName) och säg vad som ska ändras.",
                "Select text in a text field first. Then hold Shift and \(settings.triggerKey.displayName) and say what to change.")
            pillState = .message(mText("Ingen markerad text", "No text selected"))
            showPill?()
            scheduleHidePill(after: .milliseconds(2400))
            return
        }
        inFlightOperations += 1
        defer { inFlightOperations -= 1 }
        dictationFormattingStatus = nil
        isFormattingDictation = true
        isEditingSelection = true
        defer { isEditingSelection = false }
        pillState = .transcribing
        showPill?()
        let formatter = transcriptFormatter
        let task = Task { await formatter.edit(selection, instruction: spoken.text, language: spoken.language) }
        formattingTask = task
        let result = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        formattingTask = nil
        isFormattingDictation = false
        textModel.refresh()
        if result.status == .cancelled || Task.isCancelled {
            dictationFormattingStatus = mText("Avbrutet. Markeringen är oförändrad.", "Cancelled. The selection is unchanged.")
            pillState = .message(mText("Avbrutet", "Cancelled"))
            scheduleHidePill()
            return
        }
        guard result.status == .formatted else {
            dictationFormattingStatus = commandStatusText(result.status)
            pillState = .message(result.status == .unchanged
                ? mText("Inget att ändra", "Nothing to change")
                : mText("Markeringen är oförändrad", "Selection unchanged"))
            showPill?()
            scheduleHidePill(after: .milliseconds(2400))
            return
        }
        var record = DictationRecord(text: selection, language: spoken.language, durationMilliseconds: spoken.durationMilliseconds)
        do {
            history = try historyStore.append(record)
            history = try historyStore.applyCommandEdit(recordID: record.id, selection: selection, editedText: result.text)
            record = history.first(where: { $0.id == record.id }) ?? record
            dictationFormattingStatus = mText("Markeringen ändrad: ”\(spoken.text)”. Originalet finns i historiken.",
                                              "Selection changed: “\(spoken.text)”. Original saved in History.")
        } catch {
            record.text = result.text
            dictationFormattingStatus = mText("Kunde inte spara i historiken. Ångra i appen med ⌘Z.",
                                              "Couldn't save to History. Undo in the app with ⌘Z.")
        }
        guard !Task.isCancelled else { return }
        lastInsertionWasCommand = true
        presentInsertion(await inserter.insert(record.text, target: target), record: record)
    }

    private func commandStatusText(_ status: FormattingStatus) -> String {
        switch status {
        case .unchanged: mText("Modellen ändrade inget. Markeringen är oförändrad.", "The model changed nothing. The selection is unchanged.")
        case .unavailable(let reason): reason.textModelStatus + " " + mText("Markeringen är oförändrad.", "The selection is unchanged.")
        case .tooLong: mText("Markeringen är för lång för textmodellen.", "The selection is too long for the text model.")
        case .unsafeOutput: mText("Förslaget klarade inte kontrollen. Markeringen är oförändrad.", "The suggestion didn't pass the check. The selection is unchanged.")
        default: mText("Redigeringen misslyckades. Markeringen är oförändrad.", "The edit failed. The selection is unchanged.")
        }
    }

    private func formattingStatusText(_ status: FormattingStatus, style: DictationStyle) -> String {
        switch status {
        case .formatted where style.rewritesWords:
            mText("Omskrivet som \(style.title.lowercased()). Originalet finns i historiken.", "Rewritten as \(style.title.lowercased()). Original saved in History.")
        case .unsafeOutput where style.rewritesWords:
            mText("Omskrivningen ändrade fakta eller namn. Använder originalet.", "The rewrite changed facts or names. Using the original.")
        case .formatted: mText("Formaterat före inklistring", "Formatted before pasting")
        case .unchanged: mText("Modellen returnerade oförändrad text", "Model returned unchanged text")
        case .unavailable(let reason): reason.textModelStatus + " " + mText("Använder originalet.", "Using the original.")
        case .unsafeOutput: mText("Förslaget klarade inte innehållskontrollen. Använder originalet.", "Suggestion didn't pass the content check. Using the original.")
        case .tooLong: mText("För långt för textmodellen. Använder originalet.", "Too long for the text model. Using the original.")
        default: mText("Formatering misslyckades. Använder originalet.", "Formatting failed. Using the original.")
        }
    }

    func cancelDictation() {
        endCommandMode()
        discardEarlyDictation()
        guard !isMeetingActive else { return }
        pendingStartID = nil
        if let formattingTask { formattingTask.cancel(); return }
        guard activeMode != nil else { dismissPill(); return }
        recorder.cancel()
        activeMode = nil
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        inputLevel = 0
        pillState = .message("Cancelled")
        scheduleHidePill()
    }

    func pasteRecord(_ record: DictationRecord) {
        guard canPasteFromHistory else { return }
        pasteRecord(record, target: FocusedTextTargetInspector.captureEditableTarget())
    }

    var canPasteFromHistory: Bool {
        !isInstallingAppUpdate && !isMeetingActive && activeMode == nil && pendingStartID == nil && inFlightOperations == 0 && pillState != .transcribing
    }

    func pasteRecord(_ record: DictationRecord, target: FocusedTextTargetSnapshot?) {
        guard canPasteFromHistory else { return }
        pasteVerificationTask?.cancel()
        editObserver.cancel()
        hidePillTask?.cancel()
        pillState = .transcribing
        showPill?()
        inFlightOperations += 1
        Task {
            defer { inFlightOperations -= 1 }
            presentInsertion(await inserter.insert(record.text, target: target), record: record)
        }
    }

    func copyPillTranscript() {
        guard case let .transcript(record, _) = pillState else { return }
        pasteboard.clearContents()
        let copied = pasteboard.setString(record.text, forType: .string)
        pillState = .transcript(record, copied: copied)
    }

    func dismissPill() {
        guard activeMode == nil, pillState != .transcribing else { return }
        pasteVerificationTask?.cancel()
        hidePillTask?.cancel()
        pillState = .hidden
        hidePill?()
    }

    func presentInsertion(_ result: ClipboardInsertionResult, record: DictationRecord) {
        pasteVerificationTask?.cancel()
        switch result {
        case .inserted:
            hidePillTask?.cancel()
            pillState = .hidden
            hidePill?()
            statusText = "Last dictation ready"
            if !lastInsertionWasCommand { watchForCorrectionLearning() }
            return
        case let .needsCopy(copied):
            if !settings.showPasteDialog {
                finishClipboardFallback(record, alreadyCopied: copied)
                return
            }
            hidePillTask?.cancel()
            pillState = .transcript(record, copied: copied)
            statusText = "Transcript ready"
            pasteVerificationTask = Task { [weak self] in
                guard let self, await self.inserter.confirmPendingInsertion(record.text), !Task.isCancelled,
                      case let .transcript(current, _) = self.pillState, current.id == record.id else { return }
                self.presentInsertion(.inserted, record: record)
            }
        case .blockedSecureField:
            if !settings.showPasteDialog {
                finishClipboardFallback(record)
                return
            }
            hidePillTask?.cancel()
            pillState = .transcript(record, copied: false)
            statusText = "Secure field blocked"
        }
        showPill?()
    }

    private func finishClipboardFallback(_ record: DictationRecord, alreadyCopied: Bool = false) {
        pasteVerificationTask?.cancel()
        hidePillTask?.cancel()
        let outcome = alreadyCopied ? .copied : inserter.copyFallbackTranscript(record.text)
        switch outcome {
        case .copied: statusText = mText("Kopierat till urklipp", "Copied to clipboard")
        case .clipboardChanged: statusText = mText("Urklipp har ändrats. Transkriptet finns i historiken.", "Clipboard changed. Transcript saved in history.")
        case .unavailable: statusText = mText("Kunde inte kopiera. Transkriptet finns i historiken.", "Couldn't copy. Transcript saved in history.")
        }
        pillState = .hidden
        hidePill?()
    }

    func setShowPasteDialog(_ enabled: Bool) {
        guard settings.showPasteDialog != enabled else { return }
        var updated = settings
        updated.showPasteDialog = enabled
        do {
            try settingsStore.save(updated)
            settings = updated
            if !enabled, case let .transcript(record, copied) = pillState {
                finishClipboardFallback(record, alreadyCopied: copied)
            }
        } catch {
            statusText = "Settings save failed"
        }
    }

    func setSuggestMeetingRecording(_ enabled: Bool) {
        guard !enabled || meetings.availabilityMessage == nil else { return }
        var updated = settings
        updated.suggestMeetingRecording = enabled
        do {
            try settingsStore.save(updated); settings = updated
            meetingDetection.configure(enabled: enabled && meetings.availabilityMessage == nil, useCalendar: settings.useMeetingCalendar)
        } catch { statusText = mText("Inställningen kunde inte sparas", "Couldn't save the setting") }
    }

    func setUseMeetingCalendar(_ enabled: Bool) async {
        guard !enabled || meetings.availabilityMessage == nil else { return }
        if enabled, !settings.useMeetingCalendar {
            guard await meetingDetection.requestCalendarAccess() else { return }
        }
        var updated = settings
        updated.useMeetingCalendar = enabled
        do {
            try settingsStore.save(updated); settings = updated
            meetingDetection.configure(enabled: settings.suggestMeetingRecording && meetings.availabilityMessage == nil, useCalendar: enabled)
        } catch { statusText = mText("Inställningen kunde inte sparas", "Couldn't save the setting") }
    }

    func setFormatDictationBeforePasting(_ enabled: Bool) {
        guard settings.formatDictationBeforePasting != enabled else { return }
        var updated = settings
        updated.formatDictationBeforePasting = enabled
        saveDictationSettings(updated)
    }

    /// The mode for apps without their own mode.
    func setDictationStyle(_ style: DictationStyle) {
        guard settings.dictationStyle != style else { return }
        var updated = settings
        updated.dictationStyle = style
        // An app that used the new default no longer needs its own entry.
        updated.appDictationStyles = updated.appDictationStyles.filter { $0.value != style }
        saveDictationSettings(updated)
    }

    func setAppDictationStyle(_ style: DictationStyle, bundleIdentifier: String) {
        var updated = settings
        updated.appDictationStyles[bundleIdentifier] = style == settings.dictationStyle ? nil : style
        guard updated != settings else { return }
        saveDictationSettings(updated)
    }

    func removeAppDictationStyle(bundleIdentifier: String) {
        guard settings.appDictationStyles[bundleIdentifier] != nil else { return }
        var updated = settings
        updated.appDictationStyles[bundleIdentifier] = nil
        saveDictationSettings(updated)
    }

    /// Changes the mode of the dictation in progress and remembers it for the target app.
    /// Choosing the default mode removes the app's own entry.
    func selectDictationStyle(_ style: DictationStyle) {
        activeDictationStyle = style
        guard let app = dictationApp else { return }
        var updated = settings
        updated.appDictationStyles[app.bundleIdentifier] = style == settings.dictationStyle ? nil : style
        guard updated != settings else { return }
        saveDictationSettings(updated)
    }

    private func saveDictationSettings(_ updated: AppSettings) {
        do {
            try settingsStore.save(updated)
            settings = updated
            dictationFormattingStatus = nil
        } catch { statusText = mText("Inställningen kunde inte sparas", "Couldn't save the setting") }
    }

    func setTextModelProvider(_ provider: TextModelProvider) {
        guard settings.textModelProvider != provider else { return }
        var updated = settings
        updated.textModelProvider = provider
        do {
            try settingsStore.save(updated)
            settings = updated
            dictationFormattingStatus = nil
            refreshAppleTextModelAvailability()
        } catch { statusText = "Settings save failed" }
    }

    func setDictationOverlayStyle(_ style: DictationOverlayStyle) {
        guard settings.dictationOverlayStyle != style else { return }
        var updated = settings
        updated.dictationOverlayStyle = style
        do {
            try settingsStore.save(updated)
            settings = updated
            if pillState != .hidden { showPill?() }
        } catch { statusText = "Settings save failed" }
    }

    /// Pins dictation to `device`, or follows the system default input when `nil`.
    func setPinnedInputDevice(_ device: AudioInputDevice?) {
        let pinned = device.map { PinnedInputDevice(uid: $0.uid, name: $0.name) }
        guard settings.pinnedInputDevice != pinned else { return }
        var updated = settings
        updated.pinnedInputDevice = pinned
        do {
            try settingsStore.save(updated)
            settings = updated
        } catch {
            statusText = "Settings save failed"
        }
    }

    func isPinnedInputDevice(_ device: AudioInputDevice) -> Bool {
        guard let pinned = settings.pinnedInputDevice else { return false }
        return AudioInputDevices.match(pinned, in: inputDevices) == device
    }

    var isPinnedInputDeviceConnected: Bool {
        guard let pinned = settings.pinnedInputDevice else { return false }
        return AudioInputDevices.match(pinned, in: inputDevices) != nil
    }

    func refreshInputDevices() {
        let devices = inputDeviceProvider()
        if devices != inputDevices { inputDevices = devices }
    }

    /// UID of the remembered microphone if it's connected now, following it to a new UID if needed.
    private func connectedPinnedInputDeviceUID() -> String? {
        guard let pinned = settings.pinnedInputDevice else { return nil }
        // The device-list observer maintains this cache; the recorder revalidates the UID at start.
        guard let device = AudioInputDevices.match(pinned, in: inputDevices) else { return nil }
        if device.uid != pinned.uid || device.name != pinned.name {
            var updated = settings
            updated.pinnedInputDevice = PinnedInputDevice(uid: device.uid, name: device.name)
            if (try? settingsStore.save(updated)) != nil { settings = updated }
        }
        return device.uid
    }

    func openSettings() {
        settingsOpenRequest = UUID()
        isOnboardingVisible = false
        showMainWindow?()
    }

    func openMeetings() {
        meetingsOpenRequest = UUID()
        isOnboardingVisible = false
        showMainWindow?()
    }

    func openMainWindow() {
        showMainWindow?()
    }

    func setLanguageMode(_ mode: LanguageMode) {
        languageMode = mode
        settings.languageMode = mode
        persistSettings()
    }

    func setTriggerKey(_ key: DictationTriggerKey) {
        guard key != settings.triggerKey else { return }
        var updated = settings
        updated.triggerKey = key
        do {
            try settingsStore.save(updated)
            cancelDictation()
            settings = updated
            triggerKeyChanged?(key)
        } catch { showError(error.localizedDescription) }
    }

    func setLaunchAtLoginEnabled(_ isEnabled: Bool) {
        do {
            launchAtLoginStatus = try LaunchAtLoginController.setEnabled(isEnabled)
            settings.launchAtLogin = launchAtLoginStatus.isRequested
            persistSettings()
            statusText = launchAtLoginStatus == .requiresApproval ? "Approve in System Settings" : "Launch at login \(launchAtLoginStatus.title.lowercased())"
        } catch {
            refreshLaunchAtLoginStatus()
            statusText = error.localizedDescription
        }
    }

    func applyFormatting(_ record: DictationRecord, text: String) throws {
        history = try historyStore.applyFormatting(recordID: record.id, expectedText: record.text, formattedText: text)
    }

    func applySummary(_ record: DictationRecord, text: String) throws {
        history = try historyStore.applySummary(recordID: record.id, expectedText: record.text, summary: text)
    }

    func restoreOriginal(_ record: DictationRecord) {
        do { history = try historyStore.restoreOriginal(recordID: record.id, expectedText: record.text) }
        catch { showError(error.localizedDescription) }
    }

    func addDictionaryEntry(original: String, replacement: String) {
        do {
            dictionaryEntries = try dictionaryStore.add(original: original, replacement: replacement)
            statusText = "Dictionary updated"
        } catch {
            showError(error.localizedDescription)
        }
    }

    func deleteDictionaryEntry(_ entry: DictionaryEntry) {
        do {
            dictionaryEntries = try dictionaryStore.delete(id: entry.id)
            statusText = "Dictionary updated"
        } catch {
            showError(error.localizedDescription)
        }
    }

    func showOnboarding() {
        onboardingStep = .value
        isOnboardingVisible = true
        showMainWindow?()
    }

    func advanceOnboarding() {
        guard let next = onboardingStep.next else {
            completeOnboarding()
            return
        }
        onboardingStep = next
    }

    func retreatOnboarding() {
        if let previous = onboardingStep.previous {
            onboardingStep = previous
        }
    }

    func completeOnboarding() {
        settings.onboardingCompleted = true
        persistSettings()
        isOnboardingVisible = false
        statusText = modelDirectory == nil ? "Model missing" : "Ready"
    }

    func showPracticePill() {
        pillState = .message(mText("Håll", "Hold") + " \(settings.triggerKey.displayName) " + mText("för att diktera", "to dictate"))
        showPill?()
        scheduleHidePill()
    }

    func installModel() {
        guard !isInstallingAppUpdate, modelInstallTask == nil else { return }

        modelInstallTask = Task { [weak self] in
            guard let self else { return }
            await MainActor.run {
                self.modelInstallProgress = ModelInstallProgress(
                    phase: .downloading,
                    fraction: 0,
                    detail: "Starting download"
                )
                self.statusText = "Downloading model"
                if !self.isMeetingActive {
                    self.pillState = .preparing(progress: 0)
                    self.showPill?()
                }
            }

            do {
                let directory = try await self.modelInstaller.install { [weak self] progress in
                    await MainActor.run {
                        guard let self else { return }
                        self.modelInstallProgress = progress
                        self.statusText = progress.statusTitle
                        if !self.isMeetingActive && (progress.phase == .downloading || progress.phase == .compiling) {
                            self.pillState = .preparing(progress: progress.fraction)
                            self.showPill?()
                        }
                    }
                }

                await MainActor.run {
                    self.modelDirectory = directory
                    self.transcriber = LocalPianissimoTranscriber(modelDirectory: directory)
                    self.statusText = "Ready"
                    if !self.isMeetingActive {
                        self.pillState = .message("Model ready")
                        self.showPill?()
                        self.scheduleHidePill()
                    }
                    self.modelInstallTask = nil
                    self.meetings.modelBecameAvailable()
                }
            } catch {
                await MainActor.run {
                    self.modelInstallProgress = ModelInstallProgress(
                        phase: .failed,
                        fraction: self.modelInstallProgress.fraction,
                        detail: error.localizedDescription
                    )
                    self.statusText = "Model install failed"
                    if !self.isMeetingActive {
                        self.pillState = .message("Model install failed")
                        self.showPill?()
                        self.scheduleHidePill()
                    }
                    self.modelInstallTask = nil
                }
            }
        }
    }

    private func initialTranscriptionLanguage(durationSeconds: Double?) -> MumlaLanguage {
        switch languageMode {
        case .swedish:
            return .swedish
        case .english:
            return .english
        case .automatic:
            if let durationSeconds, durationSeconds < 2 {
                return settings.lastLanguage
            }
            return .swedish
        }
    }

    private func resolvedLanguage(
        for transcript: String,
        initialLanguage: MumlaLanguage,
        durationSeconds: Double?
    ) -> MumlaLanguage {
        switch languageMode {
        case .swedish:
            return .swedish
        case .english:
            return .english
        case .automatic:
            let decision = LanguageRouter.route(
                LanguageRoutingInput(
                    durationSeconds: durationSeconds ?? 0,
                    mode: .automatic,
                    lastLanguage: settings.lastLanguage,
                    appleDetection: AppleTextLanguageRecognizer.detect(transcript)
                )
            )
            if decision.reason == .fallbackToLastLanguage {
                return initialLanguage
            }
            return decision.language
        }
    }

    private func updateLastLanguage(_ language: MumlaLanguage) {
        guard settings.lastLanguage != language else { return }
        settings.lastLanguage = language
        persistSettings()
    }

    private var currentNormalizer: TranscriptNormalizer {
        TranscriptNormalizer(dictionaryEntries: dictionaryEntries)
    }

    private func persistSettings() {
        do {
            try settingsStore.save(settings)
        } catch {
            statusText = "Settings save failed"
        }
    }

    private func watchForCorrectionLearning() {
        editObserver.start(learner: correctionLearner) { [weak self] entry in
            self?.suggestCorrection(entry)
        }
    }

    /// Asks in the pill before a learned correction goes into the Dictionary.
    /// Only an idle pill shows the question: a dictation in progress always wins.
    func suggestCorrection(_ entry: DictionaryEntry) {
        guard !dictionaryEntries.contains(where: {
            $0.original.caseInsensitiveCompare(entry.original) == .orderedSame && $0.replacement == entry.replacement
        }) else { return }
        guard activeMode == nil, pendingStartID == nil, inFlightOperations == 0 else { return }
        switch pillState {
        case .hidden, .message, .suggestion: break
        default: return
        }
        pillState = .suggestion(entry)
        statusText = mText("Lägga till \(entry.replacement) i ordlistan?", "Add \(entry.replacement) to the Dictionary?")
        showPill?()
        scheduleHidePill(after: Self.suggestionDuration)
    }

    static let suggestionDuration: Duration = .seconds(10)

    func acceptCorrectionSuggestion() {
        guard case let .suggestion(entry) = pillState else { return }
        hidePillTask?.cancel()
        do {
            dictionaryEntries = try dictionaryStore.add(original: entry.original, replacement: entry.replacement)
            let message = mText("Lade till \(entry.replacement)", "Added \(entry.replacement)")
            statusText = message
            pillState = .message(message)
        } catch {
            statusText = mText("Kunde inte uppdatera ordlistan", "Couldn't update the Dictionary")
            pillState = .message(statusText)
        }
        showPill?()
        scheduleHidePill()
    }

    /// "Not now": Mumla does not ask about this correction again until it quits.
    func declineCorrectionSuggestion() {
        guard case let .suggestion(entry) = pillState else { return }
        correctionLearner.decline(CorrectionCandidate(original: entry.original, replacement: entry.replacement))
        hidePillTask?.cancel()
        pillState = .hidden
        hidePill?()
    }

    private func refreshLaunchAtLoginStatus() {
        launchAtLoginStatus = LaunchAtLoginController.currentStatus()
        if settings.launchAtLogin != launchAtLoginStatus.isRequested {
            settings.launchAtLogin = launchAtLoginStatus.isRequested
            persistSettings()
        }
    }

    /// Starts the microphone the moment the trigger key goes down, so speech from the press onward is kept.
    /// Nothing is shown and nothing is kept unless the hold is confirmed; see `discardEarlyDictation()`.
    func prepareDictation() {
        // Every press starts as plain dictation. Shift turns it into Command Mode after this.
        endCommandMode()
        guard earlyRecording == nil, !isMeetingActive, !isInstallingAppUpdate, activeMode == nil, pendingStartID == nil,
              inFlightOperations == 0, pillState != .transcribing, transcriber != nil,
              recorder.microphonePermissionIsGranted, !IsSecureEventInputEnabled() else { return }
        let deviceUID = connectedPinnedInputDeviceUID()
        guard AudioInputDevices.isReadyForInstantStart(uid: deviceUID) else { return }
        let pressedAt = ContinuousClock.now
        guard (try? recorder.start(inputDeviceUID: deviceUID)) != nil else { return }
        let startup = pressedAt.duration(to: .now).components
        // Focus is read after the mic is running, so the accessibility query never delays the first audio.
        let focus = FocusedTextTargetInspector.captureForDictation()
        guard focus.focus != .secureText else { recorder.cancel(); return }
        earlyRecording = EarlyRecording(
            focus: focus, startedAt: Date(),
            startupMilliseconds: Double(startup.seconds) * 1_000 + Double(startup.attoseconds) / 1e15
        )
    }

    /// The press was a tap or a shortcut, not a hold: delete the early audio.
    func discardEarlyDictation() {
        endCommandMode()
        guard earlyRecording != nil else { return }
        earlyRecording = nil
        recorder.cancel()
    }

    private func startDictation(mode: RecordingMode, djiReceiverID: UInt64? = nil) async {
        if mode != .quick || djiReceiverID != nil { endCommandMode() }
        if let early = earlyRecording {
            earlyRecording = nil
            if mode == .quick, djiReceiverID == nil, !isMeetingActive, !isInstallingAppUpdate, activeMode == nil,
               pendingStartID == nil, inFlightOperations == 0, pillState != .transcribing {
                pasteVerificationTask?.cancel()
                hidePillTask?.cancel()
                editObserver.cancel()
                insertionTarget = early.focus.target
                beginRecording(mode: mode, startedAt: early.startedAt, startupMilliseconds: early.startupMilliseconds, early: true)
                return
            }
            recorder.cancel()
        }
        guard !isMeetingActive else { statusText = mText("Möte pågår", "Meeting in progress"); return }
        guard !isInstallingAppUpdate, activeMode == nil, pendingStartID == nil, inFlightOperations == 0, pillState != .transcribing else { return }
        let startup = ContinuousClock.now
        pasteVerificationTask?.cancel()
        hidePillTask?.cancel()
        editObserver.cancel()

        let focus = FocusedTextTargetInspector.captureForDictation()
        if focus.focus == .secureText {
            statusText = "Secure input active"
            return
        }

        guard transcriber != nil else {
            if isInstallingModel {
                pillState = .preparing(progress: modelInstallProgress.fraction)
            } else {
                pillState = .message("Download model first")
                showMainWindow?()
            }
            showPill?()
            scheduleHidePill()
            return
        }

        let startID = UUID()
        pendingStartID = startID
        if let djiReceiverID { pendingDJIMicStart = (startID, djiReceiverID) }
        defer { if pendingDJIMicStart?.id == startID { pendingDJIMicStart = nil } }
        insertionTarget = focus.target
        let permission = await recorder.microphonePermissionGranted()
        guard pendingStartID == startID else { return }
        pendingStartID = nil
        guard permission else {
            pillState = .message("Microphone permission needed")
            showPill?()
            scheduleHidePill()
            return
        }

        do {
            _ = try recorder.start(inputDeviceUID: connectedPinnedInputDeviceUID())
            let elapsed = startup.duration(to: .now).components
            activeDJIMicReceiverID = djiReceiverID
            beginRecording(mode: mode, startedAt: Date(),
                           startupMilliseconds: Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15, early: false)
        } catch {
            showError(error.localizedDescription)
        }
    }

    private func beginRecording(mode: RecordingMode, startedAt: Date, startupMilliseconds: Double, early: Bool) {
        lastRecordingStartupMilliseconds = startupMilliseconds
        lastRecordingStartedEarly = early
        activeMode = mode
        recordingStartedAt = startedAt
        dictationApp = DictationApp.target(processID: insertionTarget?.processID)
        recordingProcessID = insertionTarget?.processID ?? NSWorkspace.shared.frontmostApplication?.processIdentifier
        if insertionTarget == nil, let recordingProcessID {
            // An Electron app may not have built its Accessibility tree yet. Ask now; look again before pasting.
            FocusedTextTargetInspector.prepareAccessibility(processID: recordingProcessID)
        }
        activeDictationStyle = settings.dictationStyle(forApp: dictationApp?.bundleIdentifier)
        if isCommandDictation { captureCommandSelection() }
        waveformSamples = Array(repeating: 0, count: 43)
        pillState = mode == .quick ? .listening(elapsedSeconds: 0) : .handsFree(elapsedSeconds: 0)
        showPill?()
        startElapsedTimer(mode: mode)
    }

    private func startElapsedTimer(mode: RecordingMode) {
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.activeMode == mode, let startedAt = self.recordingStartedAt else { return }
                let elapsed = Date().timeIntervalSince(startedAt)
                self.inputLevel = self.recorder.inputLevel()
                self.waveformSamples.removeFirst()
                self.waveformSamples.append(min(1, self.inputLevel * 4))
                self.pillState = mode == .quick ? .listening(elapsedSeconds: elapsed) : .handsFree(elapsedSeconds: elapsed)
                if elapsed >= 600 { await self.finishDictation() }
            }
        }
    }

    private func showError(_ message: String) {
        endCommandMode()
        recorder.cancel()
        pendingStartID = nil
        activeMode = nil
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        inputLevel = 0
        pillState = .message(message)
        statusText = message
        showPill?()
        scheduleHidePill()
    }

    /// Explains why the trigger key did nothing; dictation already in progress keeps its pill.
    /// macOS doesn't reliably report which app holds Secure Input, so the message names none.
    func showSecureInputWarning() {
        guard activeMode == nil, pendingStartID == nil else { return }
        switch pillState {
        case .hidden, .message, .suggestion: break
        default: return
        }
        pillState = .message(Self.secureInputWarning)
        showPill?()
        scheduleHidePill(after: .seconds(4))
    }

    static let secureInputWarning = mText(
        "Säker inmatning är på. Stäng lösenordshanterare och lösenordsfält.",
        "Secure Input is on. Close password managers and password fields."
    )

    private func scheduleHidePill(after delay: Duration = .milliseconds(1400)) {
        hidePillTask?.cancel()
        hidePillTask = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            guard let self, self.activeMode == nil, self.pendingStartID == nil else { return }
            switch self.pillState {
            case .message, .suggestion: break
            default: return
            }
            self.pillState = .hidden
            self.hidePill?()
        }
    }

    #if DEBUG
    func prepareRecordingSnapshot() {
        pillState = .listening(elapsedSeconds: 17)
        waveformSamples = (0..<43).map { 0.12 + abs(sin(Double($0) * 0.7)) * 0.75 }
        activeMode = .quick
        dictationApp = DictationApp(bundleIdentifier: "com.tinyspeck.slackmacgap", name: "Slack")
        activeDictationStyle = .message
    }

    func prepareCommandSnapshot(selection: String?) {
        prepareRecordingSnapshot()
        isCommandDictation = true
        commandSelection = selection
    }
    #endif
}

enum RecordingMode {
    case quick
    case handsFree
}

enum PillState: Equatable {
    case hidden
    case preparing(progress: Double)
    case listening(elapsedSeconds: TimeInterval)
    case handsFree(elapsedSeconds: TimeInterval)
    case transcribing
    case message(String)
    case transcript(DictationRecord, copied: Bool)
    /// A learned correction that waits for "Add" or "Not now".
    case suggestion(DictionaryEntry)
}

enum OnboardingStep: Int, CaseIterable {
    case value
    case microphone
    case accessibility
    case practice
    case done

    var next: OnboardingStep? {
        OnboardingStep(rawValue: rawValue + 1)
    }

    var previous: OnboardingStep? {
        OnboardingStep(rawValue: rawValue - 1)
    }
}

private extension ModelInstallProgress {
    var statusTitle: String {
        switch phase {
        case .idle:
            return "Model missing"
        case .downloading:
            return "Downloading model \(Int((fraction * 100).rounded()))%"
        case .verifying:
            return "Verifying model"
        case .compiling:
            return "Preparing model \(Int((fraction * 100).rounded()))%"
        case .installed:
            return "Ready"
        case .failed:
            return "Model install failed"
        }
    }
}

private struct EarlyRecording {
    let focus: (focus: FocusedTextTarget, target: FocusedTextTargetSnapshot?)
    let startedAt: Date
    let startupMilliseconds: Double
}

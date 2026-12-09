import Foundation

public struct AppSettings: Codable, Equatable, Sendable {
    public var languageMode: LanguageMode
    public var lastLanguage: MumlaLanguage
    public var soundFeedbackEnabled: Bool
    public var launchAtLogin: Bool
    public var onboardingCompleted: Bool
    public var triggerKey: DictationTriggerKey
    public var showPasteDialog: Bool
    /// The default mode for dictation. Apps in `appDictationStyles` override it.
    public var dictationStyle: DictationStyle
    /// Modes the user chose for specific apps, keyed by bundle identifier.
    public var appDictationStyles: [String: DictationStyle]
    /// Compatibility with builds before modes: true for any mode that uses the text model.
    public var formatDictationBeforePasting: Bool {
        get { dictationStyle.usesTextModel }
        set { dictationStyle = newValue ? (dictationStyle.usesTextModel ? dictationStyle : .clean) : .original }
    }
    public var textModelProvider: TextModelProvider
    public var dictationOverlayStyle: DictationOverlayStyle
    public var djiMicButtonEnabled: Bool
    /// Also start dictation with the middle mouse button, alongside the trigger key.
    public var middleMouseButtonEnabled: Bool
    public var suggestMeetingRecording: Bool
    public var useMeetingCalendar: Bool
    /// When set, dictation records from this input device instead of following the system default.
    public var pinnedInputDevice: PinnedInputDevice?

    public init(
        languageMode: LanguageMode = .automatic,
        lastLanguage: MumlaLanguage = .swedish,
        soundFeedbackEnabled: Bool = true,
        launchAtLogin: Bool = false,
        onboardingCompleted: Bool = false,
        triggerKey: DictationTriggerKey = .control,
        showPasteDialog: Bool = true,
        pinnedInputDevice: PinnedInputDevice? = nil,
        djiMicButtonEnabled: Bool = false,
        middleMouseButtonEnabled: Bool = false,
        formatDictationBeforePasting: Bool = false,
        dictationStyle: DictationStyle? = nil,
        appDictationStyles: [String: DictationStyle] = [:],
        dictationOverlayStyle: DictationOverlayStyle = .recorder,
        textModelProvider: TextModelProvider = .qwen,
        suggestMeetingRecording: Bool = false,
        useMeetingCalendar: Bool = false
    ) {
        self.languageMode = languageMode
        self.lastLanguage = lastLanguage
        self.soundFeedbackEnabled = soundFeedbackEnabled
        self.launchAtLogin = launchAtLogin
        self.onboardingCompleted = onboardingCompleted
        self.triggerKey = triggerKey
        self.showPasteDialog = showPasteDialog
        self.pinnedInputDevice = pinnedInputDevice
        self.djiMicButtonEnabled = djiMicButtonEnabled
        self.middleMouseButtonEnabled = middleMouseButtonEnabled
        self.dictationStyle = dictationStyle ?? (formatDictationBeforePasting ? .clean : .original)
        self.appDictationStyles = appDictationStyles
        self.dictationOverlayStyle = dictationOverlayStyle
        self.textModelProvider = textModelProvider
        self.suggestMeetingRecording = suggestMeetingRecording
        self.useMeetingCalendar = useMeetingCalendar
    }

    public static let `default` = AppSettings()

    private enum CodingKeys: String, CodingKey {
        case languageMode
        case lastLanguage
        case soundFeedbackEnabled
        case launchAtLogin
        case onboardingCompleted
        case triggerKey
        case showPasteDialog
        case pinnedInputDevice
        case djiMicButtonEnabled
        case middleMouseButtonEnabled
        case formatDictationBeforePasting
        case dictationStyle
        case appDictationStyles
        case dictationOverlayStyle
        case textModelProvider
        case suggestMeetingRecording
        case useMeetingCalendar
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        languageMode = try container.decodeIfPresent(LanguageMode.self, forKey: .languageMode) ?? .automatic
        lastLanguage = try container.decodeIfPresent(MumlaLanguage.self, forKey: .lastLanguage) ?? .swedish
        soundFeedbackEnabled = try container.decodeIfPresent(Bool.self, forKey: .soundFeedbackEnabled) ?? true
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        onboardingCompleted = try container.decodeIfPresent(Bool.self, forKey: .onboardingCompleted) ?? false
        triggerKey = try container.decodeIfPresent(DictationTriggerKey.self, forKey: .triggerKey) ?? .control
        showPasteDialog = try container.decodeIfPresent(Bool.self, forKey: .showPasteDialog) ?? true
        pinnedInputDevice = try container.decodeIfPresent(PinnedInputDevice.self, forKey: .pinnedInputDevice)
        djiMicButtonEnabled = try container.decodeIfPresent(Bool.self, forKey: .djiMicButtonEnabled) ?? false
        middleMouseButtonEnabled = try container.decodeIfPresent(Bool.self, forKey: .middleMouseButtonEnabled) ?? false
        let legacyFormatting = try container.decodeIfPresent(Bool.self, forKey: .formatDictationBeforePasting) ?? false
        dictationStyle = try container.decodeIfPresent(DictationStyle.self, forKey: .dictationStyle)
            ?? (legacyFormatting ? .clean : .original)
        appDictationStyles = (try? container.decodeIfPresent([String: DictationStyle].self, forKey: .appDictationStyles)) ?? [:]
        dictationOverlayStyle = try container.decodeIfPresent(DictationOverlayStyle.self, forKey: .dictationOverlayStyle) ?? .recorder
        textModelProvider = try container.decodeIfPresent(TextModelProvider.self, forKey: .textModelProvider) ?? .qwen
        suggestMeetingRecording = try container.decodeIfPresent(Bool.self, forKey: .suggestMeetingRecording) ?? false
        useMeetingCalendar = try container.decodeIfPresent(Bool.self, forKey: .useMeetingCalendar) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(languageMode, forKey: .languageMode)
        try container.encode(lastLanguage, forKey: .lastLanguage)
        try container.encode(soundFeedbackEnabled, forKey: .soundFeedbackEnabled)
        try container.encode(launchAtLogin, forKey: .launchAtLogin)
        try container.encode(onboardingCompleted, forKey: .onboardingCompleted)
        try container.encode(triggerKey, forKey: .triggerKey)
        try container.encode(showPasteDialog, forKey: .showPasteDialog)
        try container.encodeIfPresent(pinnedInputDevice, forKey: .pinnedInputDevice)
        try container.encode(djiMicButtonEnabled, forKey: .djiMicButtonEnabled)
        try container.encode(middleMouseButtonEnabled, forKey: .middleMouseButtonEnabled)
        // Older builds read only this key, so a downgrade keeps formatting on or off.
        try container.encode(formatDictationBeforePasting, forKey: .formatDictationBeforePasting)
        try container.encode(dictationStyle, forKey: .dictationStyle)
        try container.encode(appDictationStyles, forKey: .appDictationStyles)
        try container.encode(dictationOverlayStyle, forKey: .dictationOverlayStyle)
        try container.encode(textModelProvider, forKey: .textModelProvider)
        try container.encode(suggestMeetingRecording, forKey: .suggestMeetingRecording)
        try container.encode(useMeetingCalendar, forKey: .useMeetingCalendar)
    }
}

public enum DictationOverlayStyle: String, Codable, CaseIterable, Sendable {
    case recorder, minimal
}

public enum TextModelProvider: String, Codable, CaseIterable, Sendable {
    case qwen, appleIntelligence

    public var displayName: String {
        self == .qwen ? "Qwen3.5 4B" : "Apple Intelligence"
    }
}

public struct PinnedInputDevice: Codable, Equatable, Sendable {
    /// Core Audio device UID, stable across reconnects and restarts.
    public var uid: String
    /// Last known display name, shown while the device is disconnected.
    public var name: String

    public init(uid: String, name: String) {
        self.uid = uid
        self.name = name
    }
}

public final class AppSettingsStore: @unchecked Sendable {
    private let fileURL: URL
    private let lock = NSLock()

    public init(directory: URL) {
        self.fileURL = directory.appendingPathComponent("settings.json")
    }

    public static func defaultStore(fileManager: FileManager = .default) -> AppSettingsStore {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return AppSettingsStore(directory: base.appendingPathComponent("Mumla", isDirectory: true))
    }

    public func load() throws -> AppSettings {
        try lock.withLock {
            guard FileManager.default.fileExists(atPath: fileURL.path) else {
                return .default
            }
            let data = try Data(contentsOf: fileURL)
            return try JSONDecoder().decode(AppSettings.self, from: data)
        }
    }

    public func save(_ settings: AppSettings) throws {
        try lock.withLock {
            let data = try JSONEncoder.prettySettings.encode(settings)
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: fileURL, options: .atomic)
        }
    }
}

private extension JSONEncoder {
    static var prettySettings: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension NSLock {
    func withLock<T>(_ body: () throws -> T) throws -> T {
        lock()
        defer { unlock() }
        return try body()
    }
}

import MumlaCore
import MumlaUI
import MumlaFormatting
import SwiftUI

struct DictationTextSettingsView: View {
    @MumlaTheme private var palette
    @ObservedObject var coordinator: AppCoordinator
    var customize: () -> Void
    @State private var modelExpanded = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Label(mText("Standardläge", "Default mode"), systemImage: "text.badge.star")
                    .mumlaFont(size: 12)
                HStack(spacing: 4) {
                    ForEach(DictationStyle.allCases, id: \.self) { style in
                        let selected = coordinator.settings.dictationStyle == style
                        Button { coordinator.setDictationStyle(style) } label: {
                            Text(style.title)
                                .mumlaFont(size: 11, weight: .semibold)
                                .lineLimit(1).minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(MumlaStereoKeyStyle(isLatched: selected, height: 44))
                        .help(style.explanation)
                        .accessibilityHint(style.explanation)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("settings.dictation-mode.\(style.rawValue)")
                    }
                }
                Text(coordinator.settings.dictationStyle.explanation)
                    .mumlaFont(size: 11).foregroundStyle(palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            appModes
            HStack(alignment: .center, spacing: 16) {
                Button(action: customize) {
                    Label(mText("Textpreferenser", "Text preferences"), systemImage: "slider.horizontal.3")
                        .padding(12)
                }
                .buttonStyle(MumlaKeyStyle())
                .accessibilityIdentifier("settings.text-preferences")
                Spacer(minLength: 0)
                Text(coordinator.isFormattingDictation ? mText("Formaterar…", "Formatting…")
                     : coordinator.dictationFormattingStatus ?? (coordinator.settings.formatDictationBeforePasting
                       ? mText("Lokal textmodell · inget lämnar Macen", "Local text model · nothing leaves the Mac")
                       : mText("Direkt diktering", "Direct dictation")))
                    .mumlaFont(size: 11).foregroundStyle(palette.secondary)
                    .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.dictation-formatting-status")
            }
            Label(mText("Textmodell", "Text model"), systemImage: "cpu")
                .mumlaFont(size: 12)
            HStack(spacing: 4) {
                ForEach(TextModelProvider.allCases, id: \.self) { provider in
                    Button { coordinator.setTextModelProvider(provider) } label: {
                        Text(provider.displayName)
                            .mumlaFont(size: 11, weight: .semibold)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MumlaStereoKeyStyle(isLatched: coordinator.settings.textModelProvider == provider, height: 44))
                    .accessibilityAddTraits(coordinator.settings.textModelProvider == provider ? .isSelected : [])
                    .accessibilityIdentifier("settings.text-model.\(provider.rawValue)")
                }
            }
            if coordinator.settings.textModelProvider == .qwen {
                DisclosureGroup(isExpanded: $modelExpanded) {
                    QwenTextModelControls(model: coordinator.textModel, isInUse: coordinator.isFormattingDictation)
                        .padding(.top, 12)
                } label: {
                    Label("Qwen3.5 4B", systemImage: "internaldrive")
                        .mumlaFont(size: 12)
                }
                .accessibilityIdentifier("settings.text-model")
            } else {
                HStack(spacing: 12) {
                    Label(coordinator.appleTextModelAvailability.textModelStatus,
                          systemImage: coordinator.appleTextModelAvailability == .available ? "checkmark.circle" : "exclamationmark.circle")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button { coordinator.refreshAppleTextModelAvailability() } label: {
                        Image(systemName: "arrow.clockwise").frame(width: 32, height: 32)
                    }
                    .buttonStyle(MumlaKeyStyle())
                    .help(mText("Kontrollera modellstatus", "Check model status"))
                    .accessibilityLabel(mText("Kontrollera modellstatus", "Check model status"))
                }
                    .mumlaFont(size: 12)
                    .foregroundStyle(palette.secondary)
                    .accessibilityIdentifier("settings.apple-text-model-status")
            }
        }
        .padding(.vertical, 16)
        .onAppear { coordinator.refreshAppleTextModelAvailability() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { coordinator.refreshAppleTextModelAvailability() }
        }
        .onChange(of: coordinator.settings.languageMode) { _, _ in coordinator.refreshAppleTextModelAvailability() }
        .onChange(of: coordinator.settings.lastLanguage) { _, _ in coordinator.refreshAppleTextModelAvailability() }
    }

    /// Apps with their own mode. A mode chosen in the recorder pill is saved here.
    private var appModes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(mText("Lägen per app", "Modes per app"), systemImage: "app.badge")
                .mumlaFont(size: 12)
            let apps = coordinator.settings.appDictationStyles
                .map { (id: $0.key, name: DictationApp.name(for: $0.key), style: $0.value) }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            if apps.isEmpty {
                Text(mText("Välj ett läge i inspelningsrutan medan du dikterar. Mumla minns det för den appen.",
                           "Choose a mode in the recorder while you dictate. Mumla remembers it for that app."))
                    .mumlaFont(size: 11).foregroundStyle(palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.app-modes.empty")
            } else {
                ForEach(apps, id: \.id) { app in
                    HStack(spacing: 10) {
                        if let icon = DictationApp.icon(for: app.id) {
                            Image(nsImage: icon).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
                        } else {
                            Image(systemName: "app").frame(width: 20, height: 20).accessibilityHidden(true)
                        }
                        Text(app.name).lineLimit(1)
                        Spacer(minLength: 8)
                        Menu {
                            ForEach(DictationStyle.allCases, id: \.self) { style in
                                Button(style.title) { coordinator.setAppDictationStyle(style, bundleIdentifier: app.id) }
                            }
                        } label: {
                            Text(app.style.title).mumlaFont(size: 11, weight: .semibold)
                        }
                        .menuStyle(.borderlessButton).fixedSize()
                        .accessibilityLabel(mText("Läge för \(app.name): \(app.style.title)", "Mode for \(app.name): \(app.style.title)"))
                        Button { coordinator.removeAppDictationStyle(bundleIdentifier: app.id) } label: {
                            Image(systemName: "xmark").frame(width: 28, height: 28)
                        }
                        .buttonStyle(MumlaKeyStyle())
                        .help(mText("Använd standardläget för \(app.name)", "Use the default mode for \(app.name)"))
                        .accessibilityLabel(mText("Använd standardläget för \(app.name)", "Use the default mode for \(app.name)"))
                    }
                    .mumlaFont(size: 12)
                    .accessibilityIdentifier("settings.app-mode.\(app.id)")
                }
            }
        }
    }
}

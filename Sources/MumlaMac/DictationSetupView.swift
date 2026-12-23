import AppKit
import AVFoundation
import MumlaCore
import MumlaUI
import SwiftUI

/// The things Mumla needs before "hold the key and talk" works everywhere.
enum DictationSetupStep: CaseIterable, Identifiable {
    case model, microphone, keyboard, accessibility
    var id: Self { self }

    var title: String {
        switch self {
        case .model: mText("Svensk talmodell", "Swedish speech model")
        case .microphone: mText("Mikrofon", "Microphone")
        case .keyboard: mText("Dikteringstangent", "Dictation key")
        case .accessibility: mText("Skriva i andra appar", "Typing into other apps")
        }
    }

    var detail: String {
        switch self {
        case .model: mText("688 MB. Hämtas en gång och körs bara på den här Macen.", "688 MB. Downloaded once and runs only on this Mac.")
        case .microphone: mText("Så att Mumla kan höra dig.", "So Mumla can hear you.")
        case .keyboard: mText("Inmatningsövervakning, så att tangenten fungerar i alla appar.", "Input Monitoring, so the key works in every app.")
        case .accessibility: mText("Hjälpmedel, så att texten hamnar där markören står.", "Accessibility, so text lands where your cursor is.")
        }
    }

    var symbol: String {
        switch self {
        case .model: "waveform"
        case .microphone: "mic"
        case .keyboard: "keyboard"
        case .accessibility: "character.cursor.ibeam"
        }
    }
}

extension AppCoordinator {
    func isSetupStepDone(_ step: DictationSetupStep) -> Bool {
        #if DEBUG
        if setupSnapshotOverride { return true }
        #endif
        switch step {
        case .model: return modelDirectory != nil
        case .microphone: return AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        case .keyboard: return hotkeyMonitorStatus == .active
        case .accessibility: return AccessibilityPermission.isTrusted
        }
    }

    var isDictationSetupComplete: Bool { DictationSetupStep.allCases.allSatisfy(isSetupStepDone) }

    func performSetupStep(_ step: DictationSetupStep) {
        switch step {
        case .model:
            installModel()
        case .microphone:
            if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
                Task { await requestMicrophonePermission() }
            } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                // A denied prompt is never shown again; System Settings is the only way back.
                NSWorkspace.shared.open(url)
            }
        case .keyboard:
            requestHotkeyPermission()
        case .accessibility:
            requestAccessibilityPermission()
        }
    }
}

/// Shown on the Dictate screen until everything needed for dictation is in place.
struct DictationSetupCard: View {
    @MumlaTheme private var palette
    @ObservedObject var coordinator: AppCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Changes when the app becomes active, so permissions granted in System Settings show at once.
    let refresh: Int

    var body: some View {
        let done = DictationSetupStep.allCases.filter(coordinator.isSetupStepDone).count
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(mText("KOM IGÅNG", "GET STARTED")).mumlaFont(size: 11, weight: .semibold)
                Spacer()
                Text(mText("\(done) av 4 klara", "\(done) of 4 done")).mumlaFont(size: 11).foregroundStyle(palette.secondary)
                    .accessibilityIdentifier("setup.progress")
            }.padding(.bottom, 10)
            ForEach(DictationSetupStep.allCases) { step in
                row(step)
                if step != DictationSetupStep.allCases.last { Divider().opacity(0.5) }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .mumlaSurface(radius: 14)
    }

    @ViewBuilder private func row(_ step: DictationSetupStep) -> some View {
        let isDone = coordinator.isSetupStepDone(step)
        HStack(spacing: 12) {
            Image(systemName: isDone ? "checkmark.circle.fill" : step.symbol)
                .mumlaFont(size: 15).frame(width: 22)
                .foregroundStyle(isDone ? palette.accent : palette.secondary)
                .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                .animation(.easeOut(duration: 0.2), value: isDone)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title).mumlaFont(size: 13, weight: .medium)
                if !isDone {
                    Text(step.detail).mumlaFont(size: 11).foregroundStyle(palette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            if isDone {
                Text(mText("Klart", "Done")).mumlaFont(size: 11).foregroundStyle(palette.secondary)
            } else if step == .model && coordinator.isInstallingModel {
                MumlaDownloadGauge(fraction: coordinator.modelInstallProgress.fraction).frame(width: 140)
            } else {
                Button { coordinator.performSetupStep(step) } label: {
                    Text(actionTitle(step)).mumlaFont(size: 12, weight: .medium)
                        .padding(.horizontal, 12).frame(minHeight: 32)
                }
                .buttonStyle(MumlaKeyStyle())
                .accessibilityIdentifier("setup.\(step)")
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
    }

    private func actionTitle(_ step: DictationSetupStep) -> String {
        switch step {
        case .model: mText("Hämta", "Download")
        case .microphone: AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined ? mText("Tillåt", "Allow") : mText("Öppna inställningar", "Open Settings")
        case .keyboard, .accessibility: mText("Tillåt", "Allow")
        }
    }
}

/// Teaches the one gesture that matters: hold the key anywhere and talk.
struct DictationGestureGuide: View {
    @MumlaTheme private var palette
    let triggerKey: DictationTriggerKey

    var body: some View {
        // Full labels when they fit; otherwise short labels, so no label is cut off.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { items(short: false) }
            HStack(spacing: 12) { items(short: true) }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mText(
            "Håll \(keyName) i valfri app och prata. Tryck två gånger för handsfree. Håll Shift och \(keyName) för att redigera markerad text. Escape avbryter.",
            "Hold \(keyName) in any app and talk. Press twice for hands-free. Hold Shift and \(keyName) to edit selected text. Escape cancels."
        ))
    }

    @ViewBuilder private func items(short: Bool) -> some View {
        item(short ? mText("Prata", "Talk") : mText("Håll och prata", "Hold and talk"), keys: [keyName])
        item(mText("Handsfree", "Hands-free"), keys: [keyName, keyName])
        item(short ? mText("Redigera", "Edit") : mText("Redigera markering", "Edit selection"), keys: ["⇧", keyName])
        item(mText("Avbryt", "Cancel"), keys: ["esc"])
    }

    private var keyName: String {
        triggerKey == .rightOption ? mText("höger ⌥", "right ⌥") : triggerKey.displayName
    }

    private func item(_ title: String, keys: [String]) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in MumlaKeyCap(key) }
            Text(title).mumlaFont(size: 12).foregroundStyle(palette.secondary)
                .fixedSize()
        }
    }
}

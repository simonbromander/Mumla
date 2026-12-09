import AppKit
import MumlaAirband
import MumlaUI

/// The "AirPods" submenu in Mumla's menu bar. It replaces the separate Airband app.
@MainActor
final class AirPodsMenu: NSObject {
    static let airbandBundleID = "codes.kaeden.airband"

    let airPods: AirPodsHighStereo
    private let runningAirband: @MainActor () -> [NSRunningApplication]

    init(airPods: AirPodsHighStereo,
         runningAirband: @escaping @MainActor () -> [NSRunningApplication] = {
             NSRunningApplication.runningApplications(withBundleIdentifier: AirPodsMenu.airbandBundleID)
         }) {
        self.airPods = airPods
        self.runningAirband = runningAirband
        super.init()
    }

    func makeItem() -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false

        let status = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        status.identifier = .init("airpods.status")
        status.isEnabled = false
        submenu.addItem(status)
        submenu.addItem(.separator())

        let toggle = item(mText("Behåll hög ljudkvalitet", "Keep High-Quality Sound"), action: #selector(toggleEnabled))
        toggle.identifier = .init("airpods.toggle")
        toggle.state = airPods.isEnabled ? .on : .off
        toggle.toolTip = mText(
            "Håller AirPods i 48 kHz stereo när mikrofonen används, och gör mikrofonen redo direkt.",
            "Keeps AirPods in 48 kHz stereo while the microphone is in use, and keeps the mic ready."
        )
        submenu.addItem(toggle)

        submenu.addItem(.separator())
        let header = NSMenuItem(title: mText("Läge", "Mode"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        submenu.addItem(header)
        for mode in AirPodsAudioMode.allCases {
            let modeItem = item(mode.title, action: #selector(selectMode(_:)))
            modeItem.identifier = .init("airpods.mode.\(mode.rawValue)")
            modeItem.representedObject = mode.rawValue
            modeItem.state = airPods.mode == mode ? .on : .off
            modeItem.toolTip = mode.summary
            modeItem.indentationLevel = 1
            submenu.addItem(modeItem)
        }

        if !runningAirband().isEmpty {
            submenu.addItem(.separator())
            let quit = item(mText("Avsluta Airband-appen", "Quit the Airband App"), action: #selector(quitAirband))
            quit.identifier = .init("airpods.quitAirband")
            quit.toolTip = mText(
                "Mumla gör nu samma sak. Kör inte båda samtidigt.",
                "Mumla now does the same job. Do not run both at the same time."
            )
            submenu.addItem(quit)
        }

        let root = NSMenuItem(title: "AirPods", action: nil, keyEquivalent: "")
        root.identifier = .init("airpods.menu")
        root.submenu = submenu
        return root
    }

    var statusTitle: String { airPods.statusText }

    private func item(_ title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func toggleEnabled() {
        airPods.setEnabled(!airPods.isEnabled)
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = AirPodsAudioMode(rawValue: raw) else { return }
        airPods.setMode(mode)
    }

    @objc private func quitAirband() {
        for app in runningAirband() { _ = app.terminate() }
    }
}

extension AirPodsAudioMode {
    var title: String {
        switch self {
        case .balanced: return mText("Balanserat", "Balanced")
        case .alwaysReady: return mText("Alltid redo", "Always Ready")
        case .batterySaver: return mText("Spara batteri", "Battery Saver")
        }
    }

    var summary: String {
        switch self {
        case .balanced:
            return mText("Byter till vanligt ljud efter 10 minuter borta eller i viloläge.",
                         "Returns to normal audio after 10 minutes away or on sleep.")
        case .alwaysReady:
            return mText("Håller hög kvalitet hela tiden när datorn är vaken. Drar mer batteri i AirPods.",
                         "Holds high quality whenever the Mac is awake. Uses more AirPods battery.")
        case .batterySaver:
            return mText("Byter till vanligt ljud 15 minuter efter att mikrofonen använts. Första starten tar cirka 1 sekund.",
                         "Returns to normal audio 15 minutes after mic use. The first start takes about 1 second.")
        }
    }
}

extension AirPodsHighStereo {
    var statusText: String {
        let name = headsetName ?? "AirPods"
        switch status {
        case .off:
            return headsetName == nil ? mText("Av", "Off") : "\(name) · " + mText("vanligt ljud", "normal audio")
        case .noSupportedHeadset:
            return mText("Inga AirPods som stöds anslutna", "No supported AirPods connected")
        case .switching:
            return "\(name) · " + mText("växlar…", "switching…")
        case .turningOff:
            return "\(name) · " + mText("stänger av…", "turning off…")
        case .highStereo:
            let mic = isMicReady ? mText(", mikrofon redo", ", mic ready") : ""
            return "\(name) · " + mText("48 kHz stereo", "48 kHz stereo") + mic
        case .lowerQualityStereo(let kilohertz):
            return "\(name) · \(kilohertz) kHz stereo"
        case .mono:
            return "\(name) · " + mText("mono (lägre kvalitet)", "mono (lower quality)")
        case .waitingForOtherMicApp:
            return "\(name) · " + mText("väntar på att mikrofonen släpps", "waiting for the mic to be released")
        case .waitingForAudioPause:
            return "\(name) · " + mText("pausa ljudet för 48 kHz", "pause audio for 48 kHz")
        case .paused:
            return "\(name) · " + mText("pausat, vanligt ljud", "paused, normal audio")
        case .blockedByAccessory(let names):
            let list = names.isEmpty ? mText("ett Bluetooth-tillbehör", "a Bluetooth accessory") : names.joined(separator: ", ")
            return mText("Blockeras av \(list)", "Blocked by \(list)")
        }
    }
}

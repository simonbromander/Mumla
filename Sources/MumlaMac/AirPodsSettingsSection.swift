import MumlaAirband
import MumlaUI
import SwiftUI

/// Settings for keeping AirPods in high-quality sound while Mumla listens (from Airband).
struct AirPodsSettingsSection: View {
    @MumlaTheme private var palette
    @ObservedObject var airPods: AirPodsHighStereo

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "airpods.pro").frame(width: 22).foregroundStyle(palette.secondary).padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(mText("Hög ljudkvalitet i AirPods", "High-quality AirPods sound"))
                    Text(mText("Musiken låter som vanligt medan du dikterar, och mikrofonen startar direkt.",
                               "Music keeps sounding normal while you dictate, and the mic starts instantly."))
                        .mumlaFont(size: 11).foregroundStyle(palette.secondary).lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Circle().fill(statusColor).frame(width: 6, height: 6)
                        Text(airPods.statusText).mumlaFont(size: 11).foregroundStyle(palette.secondary)
                            .accessibilityIdentifier("settings.airpods.status")
                    }.padding(.top, 2)
                }.frame(maxWidth: 420, alignment: .leading)
                Spacer(minLength: 16)
                Toggle(mText("Hög ljudkvalitet i AirPods", "High-quality AirPods sound"), isOn: Binding(
                    get: { airPods.isEnabled }, set: { airPods.setEnabled($0) }
                ))
                .toggleStyle(MumlaSwitchStyle(showsLabel: false))
                .accessibilityIdentifier("settings.airpods.enabled")
            }.padding(.vertical, 14).frame(minHeight: 66)
            if airPods.isEnabled {
                HStack(spacing: 12) {
                    Spacer().frame(width: 22)
                    Text(mText("Läge", "Mode")).mumlaFont(size: 12).foregroundStyle(palette.secondary)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(AirPodsAudioMode.allCases) { mode in
                            Button { airPods.setMode(mode) } label: {
                                Text(mode.title).mumlaFont(size: 11, weight: .medium).frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MumlaStereoKeyStyle(isLatched: airPods.mode == mode, height: 44))
                            .help(mode.summary)
                            .accessibilityHint(mode.summary)
                            .accessibilityAddTraits(airPods.mode == mode ? .isSelected : [])
                            .accessibilityIdentifier("settings.airpods.mode.\(mode.rawValue)")
                        }
                    }.frame(width: 330)
                }.padding(.bottom, 8)
                if let mode = airPods.mode {
                    Text(mode.summary).mumlaFont(size: 11).foregroundStyle(palette.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing).padding(.bottom, 12)
                }
            }
            Divider().opacity(0.6)
        }
    }

    private var statusColor: Color {
        switch airPods.status {
        case .highStereo: palette.accent
        case .blockedByAccessory, .mono: .yellow
        default: palette.secondary.opacity(0.6)
        }
    }
}

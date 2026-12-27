import SwiftUI

public struct MumlaRecordingLight: View {
    @MumlaTheme private var palette
    private let recording: Bool
    private let onDisplay: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// - Parameter onDisplay: Pass false when the light sits on the chassis instead of the sage display.
    public init(recording: Bool, onDisplay: Bool = true) { self.recording = recording; self.onDisplay = onDisplay }
    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !recording || reduceMotion)) { context in
            let opacity = recording && !reduceMotion ? 0.90 + 0.10 * sin(context.date.timeIntervalSinceReferenceDate * .pi / 0.85) : 1
            Circle().fill(recording ? (onDisplay ? palette.lcdRecording : palette.recording) : palette.skin == .native ? palette.secondary : palette.lcdInk.opacity(0.65)).opacity(opacity)
        }.frame(width: 7, height: 7).accessibilityHidden(true)
    }
}

public struct MumlaPanelHeader: View {
    @MumlaTheme private var palette
    private let title: String
    private let closeLabel: String
    private let closeIdentifier: String
    private let escapeCloses: Bool
    private let close: () -> Void

    /// - Parameter escapeCloses: Pass false when the panel already has its own cancel key.
    public init(_ title: String, closeLabel: String, closeIdentifier: String = "panel.close", escapeCloses: Bool = true,
                close: @escaping () -> Void) {
        self.title = title
        self.closeLabel = closeLabel
        self.closeIdentifier = closeIdentifier
        self.escapeCloses = escapeCloses
        self.close = close
    }

    public var body: some View {
        HStack(spacing: 16) {
            Text(title).mumlaFont(.title2, weight: .semibold).accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            MumlaIconButton("xmark", label: closeLabel, action: close)
                .keyboardShortcut(escapeCloses ? .cancelAction : nil)
                .accessibilityIdentifier(closeIdentifier)
        }
        .padding(24)
        .background(palette.background)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .overlay(alignment: .bottom) { Divider().overlay(.white.opacity(0.04)) }
    }
}

public struct MumlaTextField: View {
    @MumlaTheme private var palette
    private let title: String
    @Binding private var text: String

    public init(_ title: String, text: Binding<String>) {
        self.title = title
        _text = text
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).mumlaFont(.caption, weight: .medium).foregroundStyle(palette.secondary)
            if palette.skin == .native {
                TextField(title, text: $text).textFieldStyle(.roundedBorder)
            } else {
            TextField(title, text: $text)
                .textFieldStyle(.plain).mumlaFont(.body)
                .padding(16).mumlaRecess(radius: 8)
            }
        }
    }
}

public struct MumlaReadout: View {
    @MumlaTheme private var palette
    private let value: String
    public init(_ value: String) { self.value = value }
    public var body: some View {
        Text(value).mumlaFont(.subheadline).foregroundStyle(palette.accent)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 10).mumlaRecess(radius: 6)
    }
}

public struct MumlaSwitchStyle: ToggleStyle {
    @MumlaTheme private var palette
    private let showsLabel: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    public init(showsLabel: Bool = true) { self.showsLabel = showsLabel }

    @ViewBuilder public func makeBody(configuration: Configuration) -> some View {
        if palette.skin == .native {
            if showsLabel {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
            } else {
                Toggle(isOn: configuration.$isOn) { configuration.label }.labelsHidden().toggleStyle(.switch)
            }
        } else { classicSwitch(configuration) }
    }
    private func classicSwitch(_ configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
            MumlaFeedback.press()
        } label: {
            HStack(spacing: 16) {
                if showsLabel {
                    configuration.label.foregroundStyle(.primary).multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                }
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    HStack {
                        Image(systemName: "power").foregroundStyle(configuration.isOn ? palette.accent : palette.secondary)
                        Spacer()
                        Circle().strokeBorder(palette.secondary, lineWidth: 1).frame(width: 8, height: 8)
                    }.mumlaFont(size: 10, weight: .bold).padding(.horizontal, 8)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(LinearGradient(colors: [palette.keyTop, palette.keyBottom], startPoint: .top, endPoint: .bottom))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.25), lineWidth: 1))
                        .overlay {
                            HStack(spacing: 3) {
                                ForEach(0..<3) { _ in
                                    Capsule().fill(.black.opacity(0.5)).frame(width: 1, height: 12)
                                        .shadow(color: .white.opacity(0.2), radius: 0, x: 1)
                                }
                            }
                        }
                        .shadow(color: .black.opacity(0.8), radius: 2, y: 2)
                        .frame(width: 28, height: 28).padding(4)
                }
                .frame(width: 68, height: 36).mumlaRecess(radius: 7)
                .dynamicTypeSize(...DynamicTypeSize.large)
                .padding(.vertical, 4).opacity(enabled ? 1 : 0.5)
                .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.8), value: configuration.isOn)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
        }
    }
}

public struct MumlaDownloadGauge: View {
    @MumlaTheme private var palette
    private let fraction: Double
    public init(fraction: Double) { self.fraction = min(1, max(0, fraction.isFinite ? fraction : 0)) }

    public var body: some View {
        if palette.skin == .native {
            ProgressView(value: fraction).progressViewStyle(.linear)
                .accessibilityLabel(mText("Hämtar språkmodell", "Downloading language model"))
        } else { classicGauge }
    }
    private var classicGauge: some View {
        HStack(spacing: 3) {
            ForEach(0..<24) { index in
                Rectangle().fill(Double(index) / 24 < fraction ? palette.accent : palette.meterOff)
                    .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.12)).frame(height: 1) }
            }
        }
        .frame(height: 10).padding(8).mumlaRecess(radius: 5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mText("Hämtar språkmodell", "Downloading language model"))
        .accessibilityValue("\(Int(fraction * 100)) %")
    }
}

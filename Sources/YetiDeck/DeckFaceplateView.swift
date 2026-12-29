import SwiftUI
import AppKit

/// Main 1980s Hi-Fi Rack Module Faceplate (Dark & Chrome Editions).
struct DeckFaceplateView: View {
    @ObservedObject var state: YetiState
    var onHideToMenuBar: () -> Void
    var onQuit: () -> Void

    private var palette: HiFiPalette { HiFiPalette(edition: state.edition) }

    var body: some View {
        ZStack {
            BrushedAluminumChassis(palette: palette)

            VStack(spacing: 12) {
                topBrandBar
                vuAndVfdBay
                controlsDeck
                bottomUtilityBar
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 16)

            // 4 corner rack screws
            VStack {
                HStack {
                    RackScrew(palette: palette)
                    Spacer()
                    RackScrew(palette: palette)
                }
                Spacer()
                HStack {
                    RackScrew(palette: palette)
                    Spacer()
                    RackScrew(palette: palette)
                }
            }
            .padding(8)
            .allowsHitTesting(false)
        }
        .frame(width: 720, height: 456)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(palette.isChrome ? 0.85 : 0.25),
                            Color.black.opacity(palette.isChrome ? 0.35 : 0.85)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.4
                )
        )
    }

    // MARK: - Top Brand, Edition Switch (Dark / Chrome) & Status LEDs

    private var topBrandBar: some View {
        HStack(spacing: 10) {
            // Subtle window controls
            HStack(spacing: 6) {
                Button(action: onHideToMenuBar) {
                    Circle()
                        .fill(palette.isChrome ? Color(white: 0.45) : Color(white: 0.28))
                        .frame(width: 9.5, height: 9.5)
                        .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 0.6))
                }
                .buttonStyle(.plain)
                .help("Hide to Menu Bar")

                Button(action: onQuit) {
                    Circle()
                        .fill(Color(red: 0.72, green: 0.24, blue: 0.22))
                        .frame(width: 9.5, height: 9.5)
                        .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 0.6))
                }
                .buttonStyle(.plain)
                .help("Quit YetiDeck")
            }

            // Engraved Brand & Model
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(state.modelDisplayName)
                    .font(.system(size: 16.5, weight: .black, design: .rounded))
                    .tracking(2.4)
                    .foregroundColor(palette.silkscreen)

                Text(state.modelBadge)
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.5)
                    .foregroundColor(palette.isChrome ? Color(red: 0.74, green: 0.36, blue: 0.04) : HiFiPalette.ledAmber)

                Text("STUDIO PREAMP DECK")
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(palette.silkscreenDim)
            }

            Spacer()

            // Tactile DARK / CHROME Edition Switch
            Button(action: { state.toggleEdition() }) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: palette.isChrome
                                    ? [Color.white, Color(white: 0.55)]
                                    : [Color(white: 0.32), Color(white: 0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 8, height: 8)
                        .overlay(Circle().stroke(Color.black.opacity(0.45), lineWidth: 0.6))

                    Text(palette.isChrome ? "CHROME" : "DARK")
                        .font(.system(size: 8.2, weight: .heavy, design: .monospaced))
                        .tracking(1.0)
                        .foregroundColor(palette.silkscreen)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: [palette.buttonTopIdle, palette.buttonBottomIdle],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(
                            LinearGradient(
                                colors: [palette.buttonRimHighlight, palette.buttonRimShadow],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.9
                        )
                )
            }
            .buttonStyle(.plain)
            .help("Switch between Dark (1984 Anthracite) and Chrome (1981 Silver) Edition")

            // Hardware & live voice signal LEDs
            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    StatusLED(isOn: state.isVoiceActive && !state.micMuted, color: HiFiPalette.ledAmber, size: 6.5)
                    Text("SIG")
                        .font(.system(size: 7.8, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.silkscreenDim)
                }

                HStack(spacing: 4) {
                    StatusLED(isOn: state.isAudioConnected, color: HiFiPalette.ledGreen, size: 6.5)
                    Text("USB")
                        .font(.system(size: 7.8, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.silkscreenDim)
                }

                HStack(spacing: 4) {
                    StatusLED(isOn: state.isHIDConnected, color: HiFiPalette.vfdCyan, size: 6.5)
                    Text("HID")
                        .font(.system(size: 7.8, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.silkscreenDim)
                }
            }
        }
    }

    // MARK: - Deeply Recessed Dual Analog VU + Live 16-Band VFD Spectrum Bay

    private var vuAndVfdBay: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                AnalogVUMeter(
                    channelLabel: "CH-L",
                    level: state.vuLeft,
                    isPeak: state.peakLeft,
                    isDimmed: state.micMuted || !state.isMeterEnabled || !state.isAudioConnected
                )
                AnalogVUMeter(
                    channelLabel: "CH-R",
                    level: state.vuRight,
                    isPeak: state.peakRight,
                    isDimmed: state.micMuted || !state.isMeterEnabled || !state.isAudioConnected
                )
            }

            // 1980s Vacuum Fluorescent Display (VFD) Glass: Live Readout + 16-Band Real-Time Voice Spectrum
            HStack(spacing: 12) {
                if let flash = state.statusFlash {
                    Text("▸ \(flash)")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(HiFiPalette.ledAmber)
                        .shadow(color: HiFiPalette.ledAmber.opacity(0.65), radius: 4)
                        .lineLimit(1)
                } else if !state.isAudioConnected {
                    Text("NO SIGNAL  •  CONNECT USB MICROPHONE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(HiFiPalette.ledRed)
                        .shadow(color: HiFiPalette.ledRed.opacity(0.55), radius: 4)
                } else {
                    HStack(spacing: 10) {
                        vfdItem(label: "MODE", value: state.pattern.shortLabel, color: HiFiPalette.vfdCyan)
                        vfdDivider
                        vfdItem(label: "GAIN", value: "\(Int(round(state.micGain * 100)))%", color: state.micMuted ? HiFiPalette.ledRed : HiFiPalette.vfdCyan)
                        vfdDivider
                        vfdItem(label: "PHONES", value: state.phonesMuted ? "OFF" : "\(Int(round(state.phonesVolume * 100)))%", color: state.phonesMuted ? Color(white: 0.45) : HiFiPalette.vfdCyan)
                        vfdDivider
                        vfdItem(label: "CLK", value: String(format: "%.1fk", state.sampleRate / 1000.0), color: HiFiPalette.vfdCyan)
                    }
                }

                Spacer(minLength: 6)

                // Live 16-band phosphor voice spectrum analyzer!
                VFDSpectrumView(
                    bands: state.spectrumBands,
                    peaks: state.spectrumPeaks,
                    isMuted: state.micMuted || !state.isMeterEnabled,
                    isActive: state.isAudioConnected && state.isMeterEnabled
                )

                // Live / Muted phosphor badge
                if state.micMuted {
                    Text("MUTED")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(HiFiPalette.ledRed)
                        .shadow(color: HiFiPalette.ledRed.opacity(0.85), radius: 5)
                        .frame(width: 40, alignment: .trailing)
                } else if state.isAudioConnected {
                    Text(state.isVoiceActive ? "● ON AIR" : "● LIVE")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundColor(state.isVoiceActive ? HiFiPalette.ledAmber : HiFiPalette.ledGreen)
                        .shadow(color: (state.isVoiceActive ? HiFiPalette.ledAmber : HiFiPalette.ledGreen).opacity(0.8), radius: 5)
                        .frame(width: 52, alignment: .trailing)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(red: 0.022, green: 0.048, blue: 0.056))
                    .overlay(
                        LinearGradient(
                            colors: [Color.white.opacity(0.06), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    )
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black, lineWidth: 1.5))
            )
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(palette.bayWell)
                .overlay(
                    // Deep physical recessed bezel (dark top inner shadow, bright bottom rim reflection)
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(
                            LinearGradient(
                                colors: [palette.wellRimTop, palette.wellRimBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.6
                        )
                )
        )
    }

    private func vfdItem(label: String, value: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 8, weight: .medium, design: .monospaced))
                .foregroundColor(color.opacity(0.52))
            Text(value)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(color)
                .shadow(color: color.opacity(0.55), radius: 3)
        }
    }

    private var vfdDivider: some View {
        Rectangle()
            .fill(HiFiPalette.vfdCyan.opacity(0.18))
            .frame(width: 1, height: 11)
    }

    // MARK: - Main Controls Deck: Knobs + Big Studio Presets + Polar Pattern

    private var controlsDeck: some View {
        HStack(spacing: 16) {
            // Left Column: MIC GAIN Knob + Hardware Mute
            VStack(spacing: 12) {
                HiFiRotaryKnob(
                    title: "MIC GAIN",
                    subtitle: state.micMuted ? "MUTED" : "\(Int(round(state.micGain * 100)))%",
                    value: Binding(get: { state.micGain }, set: { state.setMicGain($0) }),
                    palette: palette,
                    defaultValue: 0.65,
                    accentColor: state.micMuted ? HiFiPalette.ledRed : HiFiPalette.ledAmber,
                    isDimmed: state.micMuted,
                    size: 70
                ) { state.setMicGain($0) }

                HiFiPushButton(
                    label: state.micMuted ? "MUTED" : "MIC MUTE",
                    isActive: state.micMuted,
                    palette: palette,
                    ledColor: HiFiPalette.ledRed,
                    width: 110,
                    height: 34,
                    action: { state.toggleMicMute() }
                ) { EmptyView() }
            }
            .frame(width: 122)

            EtchedVerticalDivider(palette: palette)
                .padding(.vertical, 6)

            // Center Column: Big STUDIO PRESETS + Big POLAR PATTERN Selector
            VStack(spacing: 12) {
                // Row 1: 4 Big Studio Presets (1-click full recall, right-click to save)
                VStack(spacing: 6) {
                    sectionHeader("STUDIO PRESETS  •  1-CLICK SETUP")
                    HStack(spacing: 8) {
                        ForEach(Array(state.presets.enumerated()), id: \.element.id) { idx, preset in
                            let isSel = (state.activePresetID == preset.id)
                            let ledColor: Color = {
                                switch preset.ledTheme {
                                case .amber: return HiFiPalette.ledAmber
                                case .emerald: return HiFiPalette.ledGreen
                                case .ice: return HiFiPalette.ledIce
                                case .studio: return HiFiPalette.vfdCyan
                                case .off: return HiFiPalette.ledAmber
                                }
                            }()
                            HiFiPushButton(
                                label: preset.title,
                                sublabel: preset.subtitle,
                                isActive: isSel,
                                palette: palette,
                                ledColor: ledColor,
                                height: 44,
                                action: { state.applyPreset(idx) }
                            ) {
                                Image(systemName: preset.iconSymbol)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(isSel ? ledColor : palette.silkscreenDim)
                            }
                            .contextMenu {
                                Button("Save current settings to \(preset.title)") {
                                    state.overwritePreset(idx)
                                }
                            }
                            .help("\(preset.title): \(preset.pattern.fullName), \(Int(round(preset.micGain * 100)))% Gain, 48 kHz — Right-click to overwrite")
                        }
                    }
                }

                // Row 2: 4 Big Polar Pattern Hardware Buttons
                VStack(spacing: 6) {
                    sectionHeader("POLAR PATTERN")
                    HStack(spacing: 8) {
                        ForEach(PickupPattern.displayOrder) { pat in
                            let selected = (state.pattern == pat)
                            HiFiPushButton(
                                label: pat.shortLabel,
                                isActive: selected,
                                palette: palette,
                                ledColor: HiFiPalette.ledAmber,
                                height: 40,
                                action: { state.selectPattern(pat) }
                            ) {
                                PolarPatternIcon(
                                    pattern: pat,
                                    color: selected ? HiFiPalette.ledAmber : palette.silkscreenDim
                                )
                            }
                        }
                    }
                }
            }

            EtchedVerticalDivider(palette: palette)
                .padding(.vertical, 6)

            // Right Column: PHONES LEVEL Knob + Monitor Mute
            VStack(spacing: 12) {
                HiFiRotaryKnob(
                    title: "PHONES",
                    subtitle: state.phonesMuted ? "OFF" : "\(Int(round(state.phonesVolume * 100)))%",
                    value: Binding(get: { state.phonesVolume }, set: { state.setPhonesVolume($0) }),
                    palette: palette,
                    defaultValue: 0.55,
                    accentColor: state.phonesMuted ? palette.silkscreenDim : HiFiPalette.vfdCyan,
                    isDimmed: state.phonesMuted,
                    size: 70
                ) { state.setPhonesVolume($0) }

                HiFiPushButton(
                    label: state.phonesMuted ? "MON OFF" : "MON MUTE",
                    isActive: state.phonesMuted,
                    palette: palette,
                    ledColor: HiFiPalette.ledRed,
                    width: 110,
                    height: 34,
                    action: { state.togglePhonesMute() }
                ) { EmptyView() }
            }
            .frame(width: 122)
        }
    }

    // MARK: - Bottom Bar: Ring LED Color + Clock / VU / Default Input Micro-Switches

    private var bottomUtilityBar: some View {
        VStack(spacing: 8) {
            EtchedDivider(palette: palette)

            HStack(spacing: 14) {
                // LED Ring Color selector (HID++ 0x8070)
                HStack(spacing: 7) {
                    Text("RING LED")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(1.1)
                        .foregroundColor(palette.silkscreenDim)

                    ForEach(LEDTheme.allCases) { theme in
                        let isSel = (state.ledTheme == theme)
                        let c = theme.rgb
                        let dotColor = theme == .off
                            ? Color(white: 0.25)
                            : Color(red: Double(c.r)/255, green: Double(c.g)/255, blue: Double(c.b)/255)

                        Button(action: { state.selectLEDTheme(theme) }) {
                            Circle()
                                .fill(dotColor)
                                .frame(width: 14, height: 14)
                                .overlay(
                                    Circle().stroke(
                                        isSel ? (palette.isChrome ? Color.black : Color.white) : Color.black.opacity(0.65),
                                        lineWidth: isSel ? 1.8 : 1.0
                                    )
                                )
                                .shadow(color: isSel ? dotColor.opacity(0.85) : .clear, radius: 4)
                        }
                        .buttonStyle(.plain)
                        .help(theme.rawValue)
                    }
                }

                Spacer()

                // Hardware utility switches
                HStack(spacing: 7) {
                    HiFiPushButton(
                        label: "44.1k",
                        isActive: abs(state.sampleRate - 44100) < 100,
                        palette: palette,
                        ledColor: HiFiPalette.vfdCyan,
                        width: 62,
                        height: 28,
                        action: { state.setSampleRate(44100) }
                    ) { EmptyView() }

                    HiFiPushButton(
                        label: "48.0k",
                        isActive: abs(state.sampleRate - 48000) < 100,
                        palette: palette,
                        ledColor: HiFiPalette.vfdCyan,
                        width: 62,
                        height: 28,
                        action: { state.setSampleRate(48000) }
                    ) { EmptyView() }

                    HiFiPushButton(
                        label: "VU METER",
                        isActive: state.isMeterEnabled,
                        palette: palette,
                        ledColor: HiFiPalette.ledGreen,
                        width: 82,
                        height: 28,
                        action: { state.toggleMeter() }
                    ) { EmptyView() }

                    HiFiPushButton(
                        label: state.isDefaultInput ? "DEF MIC" : "SET DEF",
                        isActive: state.isDefaultInput,
                        palette: palette,
                        ledColor: HiFiPalette.ledAmber,
                        width: 78,
                        height: 28,
                        action: { state.setAsDefaultInput() }
                    ) { EmptyView() }
                }
            }
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        HStack(spacing: 7) {
            EtchedDivider(palette: palette)
            Text(text)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .tracking(1.4)
                .foregroundColor(palette.silkscreenDim)
                .fixedSize()
            EtchedDivider(palette: palette)
        }
    }
}

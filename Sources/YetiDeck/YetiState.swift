import Foundation
import SwiftUI

enum DeckEdition: String, CaseIterable, Codable {
    case dark = "DARK"
    case chrome = "CHROME"
}

struct StudioPreset: Codable, Equatable, Identifiable {
    let id: String
    var title: String
    var subtitle: String
    var iconSymbol: String
    var micGain: Float
    var phonesVolume: Float
    var pattern: PickupPattern
    var sampleRate: Double
    var ledTheme: LEDTheme
}

@MainActor
final class YetiState: ObservableObject {
    @Published var edition: DeckEdition = .dark
    @Published var isAudioConnected: Bool = false
    @Published var isHIDConnected: Bool = false
    @Published var firmwareVersion: String = "—"

    @Published var micGain: Float = 0.65
    @Published var micMuted: Bool = false
    @Published var phonesVolume: Float = 0.55
    @Published var phonesMuted: Bool = false
    @Published var sampleRate: Double = 48000
    @Published var isDefaultInput: Bool = false

    @Published var pattern: PickupPattern = .cardioid
    @Published var ledTheme: LEDTheme = .amber

    // Live audio metering & 16-band VFD spectrum
    @Published var vuLeft: Float = 0
    @Published var vuRight: Float = 0
    @Published var peakLeft: Bool = false
    @Published var peakRight: Bool = false
    @Published var spectrumBands: [Float] = Array(repeating: 0, count: 16)
    @Published var spectrumPeaks: [Float] = Array(repeating: 0, count: 16)
    @Published var isVoiceActive: Bool = false
    @Published var isMeterEnabled: Bool = true

    @Published var activePresetID: String? = nil
    @Published var statusFlash: String? = nil

    /// 4 classic studio presets covering all core Yeti X & USB mic workflows.
    /// Click to apply everything at once; right-click any button to overwrite with current settings.
    @Published var presets: [StudioPreset] = [
        StudioPreset(
            id: "yt_pod",
            title: "YT / POD",
            subtitle: "VOICE",
            iconSymbol: "mic.fill",
            micGain: 0.65,
            phonesVolume: 0.55,
            pattern: .cardioid,
            sampleRate: 48000,
            ledTheme: .amber
        ),
        StudioPreset(
            id: "call",
            title: "CALL",
            subtitle: "VISIO",
            iconSymbol: "video.fill",
            micGain: 0.72,
            phonesVolume: 0.55,
            pattern: .cardioid,
            sampleRate: 48000,
            ledTheme: .emerald
        ),
        StudioPreset(
            id: "interview",
            title: "INTERVIEW",
            subtitle: "DUO",
            iconSymbol: "person.2.fill",
            micGain: 0.62,
            phonesVolume: 0.55,
            pattern: .bidirectional,
            sampleRate: 48000,
            ledTheme: .ice
        ),
        StudioPreset(
            id: "music_asmr",
            title: "MUSIC",
            subtitle: "STEREO",
            iconSymbol: "waveform",
            micGain: 0.55,
            phonesVolume: 0.60,
            pattern: .stereo,
            sampleRate: 48000,
            ledTheme: .studio
        )
    ]

    let audio = YetiAudioController()
    let driver: MicrophoneDriver

    private let presetsKey = "YetiDeck.StudioPresets.v2"
    private let ledKey = "YetiDeck.LEDTheme.v1"
    private let editionKey = "YetiDeck.DeckEdition.v1"
    private var flashWorkItem: DispatchWorkItem?
    private var isSyncingFromHardware = false

    var modelDisplayName: String { driver.capabilities.modelDisplayName }
    var modelBadge: String { driver.capabilities.modelBadge }

    init(driver: MicrophoneDriver = DriverRegistry.createDefaultDriver()) {
        self.driver = driver
        self.audio.targetDeviceNameMatch = driver.capabilities.coreAudioNameMatch

        loadSavedSettings()

        audio.onStateChanged = { [weak self] in
            Task { @MainActor in self?.syncFromAudioHardware() }
        }

        audio.onMeterUpdate = { [weak self] frame in
            Task { @MainActor in
                guard let self else { return }
                if self.micMuted {
                    self.vuLeft = 0
                    self.vuRight = 0
                    self.peakLeft = false
                    self.peakRight = false
                    self.spectrumBands = Array(repeating: 0, count: 16)
                    self.spectrumPeaks = Array(repeating: 0, count: 16)
                    self.isVoiceActive = false
                } else {
                    self.vuLeft = frame.left
                    self.vuRight = frame.right
                    self.peakLeft = frame.peakLeft
                    self.peakRight = frame.peakRight
                    self.spectrumBands = frame.bands
                    self.spectrumPeaks = frame.bandPeaks
                    self.isVoiceActive = frame.voiceActive
                }
            }
        }

        driver.onConnectionChanged = { [weak self] connected, fw in
            Task { @MainActor in
                guard let self else { return }
                self.isHIDConnected = connected
                if let fw { self.firmwareVersion = fw }
                if connected {
                    self.flashStatus("USB LOCKED • FW \(self.firmwareVersion)")
                }
            }
        }

        driver.onPatternChanged = { [weak self] newPattern in
            Task { @MainActor in
                self?.pattern = newPattern
            }
        }

        audio.start()
        driver.start()
        syncFromAudioHardware()
        if isMeterEnabled {
            audio.startMetering()
        }
    }

    func shutdown() {
        audio.stop()
        driver.stop()
    }

    func syncFromAudioHardware() {
        isSyncingFromHardware = true
        defer { isSyncingFromHardware = false }

        isAudioConnected = (audio.inputDeviceID != 0 || audio.outputDeviceID != 0)
        if isAudioConnected {
            micGain = audio.micGain
            micMuted = audio.micMuted
            phonesVolume = audio.phonesVolume
            phonesMuted = audio.phonesMuted
            sampleRate = audio.inputSampleRate
            isDefaultInput = audio.isDefaultInput
        }
    }

    // MARK: - Edition Toggle (Dark / Chrome)

    func toggleEdition() {
        withAnimation(.easeInOut(duration: 0.28)) {
            edition = (edition == .dark) ? .chrome : .dark
        }
        UserDefaults.standard.set(edition.rawValue, forKey: editionKey)
        flashStatus(edition == .chrome ? "CHROME EDITION • 1981 SILVER" : "DARK EDITION • 1984 ANTHRACITE")
    }

    // MARK: - Hardware Actions

    func setMicGain(_ value: Float) {
        let clamped = max(0, min(1, value))
        micGain = clamped
        activePresetID = nil
        if !isSyncingFromHardware { audio.micGain = clamped }
    }

    func toggleMicMute() {
        micMuted.toggle()
        audio.micMuted = micMuted
        flashStatus(micMuted ? "MIC MUTED" : "MIC LIVE")
    }

    func setPhonesVolume(_ value: Float) {
        let clamped = max(0, min(1, value))
        phonesVolume = clamped
        activePresetID = nil
        if !isSyncingFromHardware { audio.phonesVolume = clamped }
    }

    func togglePhonesMute() {
        phonesMuted.toggle()
        audio.phonesMuted = phonesMuted
        flashStatus(phonesMuted ? "PHONES MUTED" : "PHONES ACTIVE")
    }

    func selectPattern(_ newPattern: PickupPattern) {
        pattern = newPattern
        activePresetID = nil
        driver.setPattern(newPattern)
        flashStatus("PATTERN: \(newPattern.shortLabel)")
    }

    func selectLEDTheme(_ theme: LEDTheme) {
        ledTheme = theme
        UserDefaults.standard.set(theme.rawValue, forKey: ledKey)
        let c = theme.rgb
        driver.setLEDColor(r: c.r, g: c.g, b: c.b)
        flashStatus("LED: \(theme.rawValue)")
    }

    func setSampleRate(_ rate: Double) {
        sampleRate = rate
        audio.inputSampleRate = rate
        flashStatus(String(format: "CLOCK: %.1f kHz", rate / 1000.0))
    }

    func setAsDefaultInput() {
        audio.setAsDefaultInput()
        flashStatus("\(modelDisplayName) = DEFAULT INPUT")
    }

    func toggleMeter() {
        isMeterEnabled.toggle()
        if isMeterEnabled {
            audio.startMetering()
            flashStatus("VU & SPECTRUM ON")
        } else {
            audio.stopMetering()
            flashStatus("VU STANDBY (0% CPU)")
        }
    }

    func setWindowVisible(_ visible: Bool) {
        if visible && isMeterEnabled {
            audio.startMetering()
        } else {
            audio.stopMetering()
        }
    }

    // MARK: - Studio Presets (1-Click Full Hardware Recall)

    func applyPreset(_ index: Int) {
        guard presets.indices.contains(index) else { return }
        let p = presets[index]
        activePresetID = p.id

        pattern = p.pattern
        driver.setPattern(p.pattern)

        micGain = p.micGain
        audio.micGain = p.micGain

        micMuted = false
        audio.micMuted = false

        phonesVolume = p.phonesVolume
        audio.phonesVolume = p.phonesVolume

        phonesMuted = false
        audio.phonesMuted = false

        sampleRate = p.sampleRate
        audio.inputSampleRate = p.sampleRate

        audio.setAsDefaultInput()
        isDefaultInput = audio.isDefaultInput

        ledTheme = p.ledTheme
        UserDefaults.standard.set(p.ledTheme.rawValue, forKey: ledKey)
        let c = p.ledTheme.rgb
        driver.setLEDColor(r: c.r, g: c.g, b: c.b)

        if !isMeterEnabled { isMeterEnabled = true }
        audio.startMetering()

        flashStatus("\(p.title) • \(p.pattern.shortLabel) • \(Int(round(p.micGain * 100)))% • 48kHz")
    }

    func overwritePreset(_ index: Int) {
        guard presets.indices.contains(index) else { return }
        presets[index].micGain = micGain
        presets[index].phonesVolume = phonesVolume
        presets[index].pattern = pattern
        presets[index].sampleRate = sampleRate
        presets[index].ledTheme = ledTheme
        activePresetID = presets[index].id
        savePresets()
        flashStatus("SAVED CURRENT TO \(presets[index].title)")
    }

    private func flashStatus(_ message: String) {
        flashWorkItem?.cancel()
        statusFlash = message
        let item = DispatchWorkItem { [weak self] in
            self?.statusFlash = nil
        }
        flashWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: item)
    }

    private func loadSavedSettings() {
        if let rawEd = UserDefaults.standard.string(forKey: editionKey),
           let savedEd = DeckEdition(rawValue: rawEd) {
            edition = savedEd
        }
        if let data = UserDefaults.standard.data(forKey: presetsKey),
           let decoded = try? JSONDecoder().decode([StudioPreset].self, from: data),
           decoded.count == 4 {
            presets = decoded
        }
        if let raw = UserDefaults.standard.string(forKey: ledKey),
           let savedTheme = LEDTheme(rawValue: raw) {
            ledTheme = savedTheme
        }
    }

    private func savePresets() {
        if let data = try? JSONEncoder().encode(presets) {
            UserDefaults.standard.set(data, forKey: presetsKey)
        }
    }
}

import Foundation

/// Generic CoreAudio-only fallback driver for any standard USB microphone
/// (e.g., Shure MV7, Rode NT-USB+, Blue Yeti Classic, Elgato Wave, HyperX QuadCast).
/// Serves as a clean template for contributors adding hardware-specific drivers.
final class GenericUSBMicDriver: MicrophoneDriver {
    let capabilities = MicrophoneCapabilities(
        modelDisplayName: "USB-MIC",
        modelBadge: "MODEL 80",
        coreAudioNameMatch: nil,
        supportedPatterns: [],
        supportsLEDControl: false,
        supportsHeadphoneOut: true
    )

    var isHardwareConnected: Bool { false }
    var firmwareVersion: String { "UAC" }

    var onConnectionChanged: ((Bool, String?) -> Void)?
    var onPatternChanged: ((PickupPattern) -> Void)?

    func start() {}
    func stop() {}
    func setPattern(_ pattern: PickupPattern) {}
    func setLEDColor(r: UInt8, g: UInt8, b: UInt8) {}
}

import Foundation

/// Polar pickup patterns supported across studio USB microphones.
enum PickupPattern: UInt8, CaseIterable, Identifiable, Codable {
    case stereo = 0
    case omnidirectional = 1
    case cardioid = 2
    case bidirectional = 3

    var id: UInt8 { rawValue }

    var shortLabel: String {
        switch self {
        case .cardioid: return "CARDIOID"
        case .omnidirectional: return "OMNI"
        case .bidirectional: return "BI-DIR"
        case .stereo: return "STEREO"
        }
    }

    var fullName: String {
        switch self {
        case .cardioid: return "Cardioid"
        case .omnidirectional: return "Omnidirectional"
        case .bidirectional: return "Bidirectional"
        case .stereo: return "Stereo"
        }
    }

    static let displayOrder: [PickupPattern] = [.cardioid, .omnidirectional, .bidirectional, .stereo]
}

/// Curated 1980s Hi-Fi LED ring color themes.
enum LEDTheme: String, CaseIterable, Identifiable, Codable {
    case amber = "AMBER 80"
    case emerald = "VFD GREEN"
    case ice = "ICE BLUE"
    case studio = "WARM WHT"
    case off = "STEALTH"

    var id: String { rawValue }

    var rgb: (r: UInt8, g: UInt8, b: UInt8) {
        switch self {
        case .amber:   return (255, 140, 20)
        case .emerald: return (0, 235, 145)
        case .ice:     return (45, 195, 255)
        case .studio:  return (255, 238, 210)
        case .off:     return (0, 0, 0)
        }
    }
}

/// Hardware capabilities exposed by a specific microphone driver.
struct MicrophoneCapabilities {
    let modelDisplayName: String
    let modelBadge: String
    let coreAudioNameMatch: String?
    let supportedPatterns: [PickupPattern]
    let supportsLEDControl: Bool
    let supportsHeadphoneOut: Bool
}

/// Implement this protocol to add support for a new USB microphone to YetiDeck.
/// See CONTRIBUTING.md for a 5-minute walkthrough.
protocol MicrophoneDriver: AnyObject {
    var capabilities: MicrophoneCapabilities { get }
    var isHardwareConnected: Bool { get }
    var firmwareVersion: String { get }

    var onConnectionChanged: ((Bool, String?) -> Void)? { get set }
    var onPatternChanged: ((PickupPattern) -> Void)? { get set }

    func start()
    func stop()
    func setPattern(_ pattern: PickupPattern)
    func setLEDColor(r: UInt8, g: UInt8, b: UInt8)
}

/// Registry of all microphone drivers compiled into YetiDeck.
/// Contributors: append your new `MicrophoneDriver` factory here!
enum DriverRegistry {
    static func createDefaultDriver() -> MicrophoneDriver {
        // Primary hardware driver: Logitech / Blue Yeti X (HID++ 2.0/4.2)
        // Falls back cleanly to CoreAudio for any USB mic if HID++ is not present.
        return YetiXDriver()
    }
}

# Contributing to YetiDeck

YetiDeck is designed around a clean, pluggable **`MicrophoneDriver`** protocol so anyone can add native hardware support for their favorite USB microphone without touching the UI or CoreAudio engine.

## How to Add a New Microphone (5 Minutes)

1. **Create a new driver file** in `Sources/YetiDeck/Drivers/`, e.g. `ShureMV7Driver.swift` or `YetiGXDriver.swift`.
2. **Conform to `MicrophoneDriver`** (see `Sources/YetiDeck/Drivers/MicrophoneDriver.swift` and `YetiXDriver.swift` for a complete reference):
   - Define `capabilities` (`modelDisplayName`, `coreAudioNameMatch`, `supportedPatterns`, `supportsLEDControl`, `supportsHeadphoneOut`).
   - Implement `start()` / `stop()` to open your device's USB HID interface via `IOKit.hid`.
   - Implement `setPattern(_:)` and `setLEDColor(r:g:b:)` if your mic supports them.
   - Fire `onConnectionChanged` and `onPatternChanged` on the main queue when hardware state changes.
3. **Register your driver** in `DriverRegistry` inside `Sources/YetiDeck/Drivers/MicrophoneDriver.swift`.
4. **Build & test locally:**
   ```bash
   ./build_app.sh
   open /Applications/YetiDeck.app
   ```
5. **Open a Pull Request** describing the microphone model, USB VID/PID, and tested macOS version.

## Design Philosophy

- **Keep it lean:** Zero third-party dependencies, Apple system frameworks only.
- **Keep it tactile:** Every control should feel like a real 1980s studio Hi-Fi rack component.
- **Zero idle bloat:** Metering must always pause cleanly when the window is hidden or `VU METER` is turned off.

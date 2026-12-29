# YetiDeck — 1980s Hi-Fi Studio Deck for USB Microphones (macOS)

A **~1.2 MB**, 100% native Swift/SwiftUI macOS control deck for the **Logitech / Blue Yeti X** (and extensible to other USB microphones) — built as a zero-bloat replacement for heavy manufacturer suites like G HUB.

Inspired by 1981–1984 Japanese studio Hi-Fi rack decks, featuring **Dark Edition** (brushed anthracite aluminum) and **Chrome Edition** (1981 satin silver aluminum).

## Highlights

- **Ultra-light & native:** Pure Swift + SwiftUI + CoreAudio + IOKit + Accelerate (`vDSP`). ~1.2 MB `.app` bundle, zero Electron, zero background daemons, **0% CPU when hidden** in the menu bar.
- **Real hardware control (Yeti X over HID++ 2.0/4.2 & CoreAudio):**
  - Mic preamp gain & hardware mute (bidirectional sync with the physical knob)
  - Headphone monitor volume & mute
  - Polar pickup patterns (`Cardioid`, `Omni`, `Bi-Dir`, `Stereo`) via HID++ `0x8330`
  - LED ring color themes via HID++ `0x8070`
  - Sample rate switch (`44.1 kHz` / `48.0 kHz`) & 1-click default macOS input
- **Live 1980s Metering:**
  - Dual warm-amber backlit analog needle VU meters (`CH-L` / `CH-R`) with voice-reactive tungsten glow & Peak LEDs
  - Real-time **16-band VFD phosphor spectrum analyzer** with falling peak-hold caps (`Accelerate` FFT)
- **4 One-Click Studio Presets:** `YT / POD`, `CALL`, `INTERVIEW`, `MUSIC` (right-click any preset to overwrite with your current setup).
- **Dark ↔ Chrome Edition:** Instant faceplate switch between 1984 Anthracite and 1981 Brushed Chrome.
- **Open-Source Pluggable Drivers:** Add support for other USB microphones (Yeti Classic, Yeti GX, Shure MV7, Elgato Wave, Rode NT-USB+, etc.) in a single Swift file.

## Build & Install (macOS 14+)

Requires Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/MINTAVOCADO/YetiDeck.git
cd YetiDeck
./build_app.sh
open /Applications/YetiDeck.app
```

## Supported Microphones

| Microphone | CoreAudio (Gain / Mute / Rate / VU) | Polar Pattern (HID) | LED Ring (HID) |
| :--- | :---: | :---: | :---: |
| **Logitech / Blue Yeti X** (`046D:0AAF`, `0AC6`) | ✅ | ✅ | ✅ |
| **Any standard USB Microphone** (fallback) | ✅ | — | — |

Want to add native HID support for your microphone? See [CONTRIBUTING.md](CONTRIBUTING.md)!

## License

MIT — see [LICENSE](LICENSE).

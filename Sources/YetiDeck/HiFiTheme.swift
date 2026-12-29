import SwiftUI

/// Complete material & lighting palette for 1980s Hi-Fi Dark vs Chrome Editions.
struct HiFiPalette {
    let edition: DeckEdition

    var isChrome: Bool { edition == .chrome }

    // Brushed aluminum faceplate gradient
    var chassisTop: Color {
        isChrome
            ? Color(red: 0.87, green: 0.88, blue: 0.89)
            : Color(red: 0.175, green: 0.182, blue: 0.195)
    }
    var chassisMid: Color {
        isChrome
            ? Color(red: 0.78, green: 0.80, blue: 0.82)
            : Color(red: 0.125, green: 0.132, blue: 0.145)
    }
    var chassisBottom: Color {
        isChrome
            ? Color(red: 0.67, green: 0.69, blue: 0.72)
            : Color(red: 0.088, green: 0.094, blue: 0.105)
    }

    // Silkscreen printed legends
    var silkscreen: Color {
        isChrome
            ? Color(red: 0.11, green: 0.12, blue: 0.14)
            : Color(red: 0.88, green: 0.89, blue: 0.86)
    }
    var silkscreenDim: Color {
        isChrome
            ? Color(red: 0.34, green: 0.36, blue: 0.40)
            : Color(red: 0.56, green: 0.58, blue: 0.57)
    }

    // Engraved hairline dividers (etched groove effect: dark line + bright highlight)
    var grooveDark: Color {
        isChrome ? Color.black.opacity(0.22) : Color.black.opacity(0.55)
    }
    var grooveLight: Color {
        isChrome ? Color.white.opacity(0.65) : Color.white.opacity(0.11)
    }

    // Recessed meter bay & control wells
    var bayWell: Color { Color(red: 0.055, green: 0.058, blue: 0.066) }
    var wellRimTop: Color { Color.black.opacity(isChrome ? 0.48 : 0.80) }
    var wellRimBottom: Color { Color.white.opacity(isChrome ? 0.72 : 0.14) }

    // Push-button keycaps (machined aluminum caps)
    var buttonTopIdle: Color { isChrome ? Color(white: 0.88) : Color(white: 0.24) }
    var buttonBottomIdle: Color { isChrome ? Color(white: 0.71) : Color(white: 0.13) }
    var buttonTopActive: Color { isChrome ? Color(white: 0.74) : Color(white: 0.15) }
    var buttonBottomActive: Color { isChrome ? Color(white: 0.65) : Color(white: 0.10) }
    var buttonRimHighlight: Color { Color.white.opacity(isChrome ? 0.80 : 0.18) }
    var buttonRimShadow: Color { Color.black.opacity(isChrome ? 0.42 : 0.85) }
    var buttonLabelIdle: Color { isChrome ? Color(white: 0.24) : Color(white: 0.62) }
    var buttonLabelActive: Color { isChrome ? Color(white: 0.08) : Color(white: 0.94) }

    // Rotary knob metallic cap
    var knobCollarTop: Color { isChrome ? Color(white: 0.62) : Color(white: 0.26) }
    var knobCollarBottom: Color { isChrome ? Color(white: 0.34) : Color(white: 0.08) }
    var knobCapStops: [Color] {
        if isChrome {
            return [
                Color(white: 0.78), Color(white: 0.97), Color(white: 0.68),
                Color(white: 0.94), Color(white: 0.64), Color(white: 0.92), Color(white: 0.78)
            ]
        } else {
            return [
                Color(white: 0.30), Color(white: 0.56), Color(white: 0.24),
                Color(white: 0.50), Color(white: 0.20), Color(white: 0.48), Color(white: 0.30)
            ]
        }
    }
    var knobWellFill: Color { isChrome ? Color.black.opacity(0.14) : Color.black.opacity(0.45) }

    // Screw head metal
    var screwLight: Color { isChrome ? Color(white: 0.86) : Color(white: 0.38) }
    var screwMid: Color { isChrome ? Color(white: 0.62) : Color(white: 0.18) }
    var screwDark: Color { isChrome ? Color(white: 0.42) : Color(white: 0.08) }

    // 1980s VFD & LED accents (constant luminous colors)
    static let vfdCyan = Color(red: 0.26, green: 0.96, blue: 0.78)
    static let ledAmber = Color(red: 1.00, green: 0.62, blue: 0.14)
    static let ledGreen = Color(red: 0.20, green: 0.92, blue: 0.46)
    static let ledRed = Color(red: 1.00, green: 0.24, blue: 0.18)
    static let ledIce = Color(red: 0.24, green: 0.78, blue: 1.00)

    // Warm tungsten analog VU meter dial
    static let vuDialTop = Color(red: 0.99, green: 0.86, blue: 0.54)
    static let vuDialMid = Color(red: 0.92, green: 0.71, blue: 0.33)
    static let vuDialEdge = Color(red: 0.64, green: 0.42, blue: 0.15)
    static let vuInk = Color(red: 0.13, green: 0.08, blue: 0.04)
    static let vuRed = Color(red: 0.84, green: 0.12, blue: 0.10)
}

/// Brushed anodized aluminum faceplate with directional sheen, brushed grain, and machined rack bevels.
struct BrushedAluminumChassis: View {
    let palette: HiFiPalette

    var body: some View {
        ZStack {
            // Base vertical anodized aluminum gradient
            LinearGradient(
                colors: [palette.chassisTop, palette.chassisMid, palette.chassisBottom],
                startPoint: .top,
                endPoint: .bottom
            )

            // Subtle diagonal ambient studio light reflection
            LinearGradient(
                colors: [
                    Color.white.opacity(palette.isChrome ? 0.24 : 0.05),
                    Color.clear,
                    Color.black.opacity(palette.isChrome ? 0.10 : 0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Horizontal lathe-brushed metal micro-grain
            Canvas { ctx, size in
                var y: CGFloat = 0
                var i = 0
                while y < size.height {
                    if i % 3 == 0 {
                        ctx.fill(
                            Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                            with: .color(Color.white.opacity(palette.isChrome ? 0.09 : 0.026))
                        )
                    } else if i % 5 == 0 {
                        ctx.fill(
                            Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                            with: .color(Color.black.opacity(palette.isChrome ? 0.035 : 0.04))
                        )
                    }
                    y += 2
                    i += 1
                }
            }
            .allowsHitTesting(false)

            // Left & right machined rack-ear vertical grooves
            HStack {
                rackEarGroove.padding(.leading, 22)
                Spacer()
                rackEarGroove.padding(.trailing, 22)
            }
            .allowsHitTesting(false)

            // Top specular chamfer edge & bottom dark undercut (physical slab thickness)
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white.opacity(palette.isChrome ? 0.85 : 0.24))
                    .frame(height: 1.5)
                Spacer()
                Rectangle()
                    .fill(Color.black.opacity(palette.isChrome ? 0.35 : 0.75))
                    .frame(height: 2.0)
            }
            .allowsHitTesting(false)
        }
    }

    private var rackEarGroove: some View {
        HStack(spacing: 0) {
            Rectangle().fill(palette.grooveDark).frame(width: 1)
            Rectangle().fill(palette.grooveLight).frame(width: 1)
        }
        .padding(.vertical, 14)
    }
}

/// Recessed machined hex rack-mount screw.
struct RackScrew: View {
    let palette: HiFiPalette

    var body: some View {
        ZStack {
            // Countersunk well
            Circle()
                .fill(Color.black.opacity(palette.isChrome ? 0.28 : 0.70))
                .frame(width: 13, height: 13)
                .offset(y: -0.5)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [palette.screwLight, palette.screwMid, palette.screwDark],
                        center: .topLeading,
                        startRadius: 1,
                        endRadius: 8
                    )
                )
                .frame(width: 11, height: 11)
                .overlay(Circle().stroke(Color.black.opacity(0.65), lineWidth: 0.9))
                .overlay(Circle().stroke(Color.white.opacity(palette.isChrome ? 0.55 : 0.16), lineWidth: 0.5).padding(0.5))

            Rectangle()
                .fill(Color.black.opacity(0.70))
                .frame(width: 6.5, height: 1.3)
                .rotationEffect(.degrees(-32))
        }
    }
}

/// Recessed jewel indicator LED with specular lens highlight.
struct StatusLED: View {
    let isOn: Bool
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.82))
                .frame(width: size + 3.5, height: size + 3.5)
                .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.5))

            Circle()
                .fill(isOn ? color : color.opacity(0.18))
                .frame(width: size, height: size)
                .shadow(color: isOn ? color.opacity(0.9) : .clear, radius: isOn ? 5 : 0)

            Circle()
                .fill(Color.white.opacity(isOn ? 0.72 : 0.16))
                .frame(width: size * 0.36, height: size * 0.36)
                .offset(x: -size * 0.16, y: -size * 0.16)
        }
    }
}

/// Machined etched horizontal divider (dark groove + bright lower edge).
struct EtchedDivider: View {
    let palette: HiFiPalette
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(palette.grooveDark).frame(height: 1)
            Rectangle().fill(palette.grooveLight).frame(height: 1)
        }
    }
}

/// Machined etched vertical divider.
struct EtchedVerticalDivider: View {
    let palette: HiFiPalette
    var body: some View {
        HStack(spacing: 0) {
            Rectangle().fill(palette.grooveDark).frame(width: 1)
            Rectangle().fill(palette.grooveLight).frame(width: 1)
        }
    }
}

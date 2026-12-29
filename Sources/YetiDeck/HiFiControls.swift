import SwiftUI

/// Precision 1980s machined aluminum rotary potentiometer knob with deep recessed well & 3D relief.
struct HiFiRotaryKnob: View {
    let title: String
    let subtitle: String
    @Binding var value: Float
    let palette: HiFiPalette
    var defaultValue: Float = 0.65
    var accentColor: Color = HiFiPalette.ledAmber
    var isDimmed: Bool = false
    var size: CGFloat = 68
    var onChange: (Float) -> Void

    @State private var dragStartValue: Float? = nil

    private var angleDegrees: Double {
        -135.0 + Double(max(0, min(1, value))) * 270.0
    }

    var body: some View {
        VStack(spacing: 5) {
            Text(title)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .tracking(1.5)
                .foregroundColor(palette.silkscreen)

            ZStack {
                // Radial silkscreened scale ticks around knob bezel
                Canvas { ctx, sz in
                    let center = CGPoint(x: sz.width / 2, y: sz.height / 2)
                    let tickInner = size / 2 + 6
                    let tickOuter = size / 2 + 11.5
                    let steps = 10
                    for i in 0...steps {
                        let frac = Double(i) / Double(steps)
                        let deg = -135.0 + frac * 270.0
                        let rad = (deg - 90.0) * .pi / 180.0
                        let isMajor = (i % 2 == 0)
                        let p1 = CGPoint(x: center.x + cos(rad) * tickInner, y: center.y + sin(rad) * tickInner)
                        let p2 = CGPoint(x: center.x + cos(rad) * (isMajor ? tickOuter + 1.8 : tickOuter - 1), y: center.y + sin(rad) * (isMajor ? tickOuter + 1.8 : tickOuter - 1))
                        var path = Path()
                        path.move(to: p1)
                        path.addLine(to: p2)
                        let isLit = Float(frac) <= value + 0.001 && !isDimmed
                        ctx.stroke(
                            path,
                            with: .color(isLit ? accentColor : palette.silkscreenDim.opacity(0.65)),
                            lineWidth: isMajor ? 1.6 : 0.95
                        )
                    }
                }
                .frame(width: size + 30, height: size + 30)

                // Recessed circular control well
                Circle()
                    .fill(palette.knobWellFill)
                    .frame(width: size + 8, height: size + 8)
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [palette.wellRimTop, palette.wellRimBottom],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.2
                            )
                    )

                // Deep directional cast shadow (gives heavy machined-metal lift)
                Circle()
                    .fill(Color.black.opacity(palette.isChrome ? 0.38 : 0.80))
                    .frame(width: size, height: size)
                    .offset(y: 5.5)
                    .blur(radius: 5)

                // Outer knurled collar
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [palette.knobCollarTop, palette.knobCollarBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size, height: size)
                    .overlay(
                        Circle()
                            .strokeBorder(style: StrokeStyle(lineWidth: 2.4, dash: [1.5, 2.2]))
                            .foregroundColor(Color.white.opacity(palette.isChrome ? 0.40 : 0.18))
                    )
                    .overlay(
                        Circle().stroke(Color.black.opacity(0.55), lineWidth: 0.8)
                    )

                // Lathe-turned brushed metallic top cap
                Circle()
                    .fill(
                        AngularGradient(
                            colors: palette.knobCapStops,
                            center: .center
                        )
                    )
                    .frame(width: size - 10, height: size - 10)
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(palette.isChrome ? 0.90 : 0.40), Color.black.opacity(0.45)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.1
                            )
                    )

                // Engraved pointer notch rotating with value
                VStack {
                    Capsule()
                        .fill(isDimmed ? palette.silkscreenDim : accentColor)
                        .frame(width: 3.2, height: size * 0.27)
                        .shadow(color: isDimmed ? .clear : accentColor.opacity(0.85), radius: 3)
                        .padding(.top, 6.5)
                    Spacer()
                }
                .frame(width: size - 10, height: size - 10)
                .rotationEffect(.degrees(angleDegrees))
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if dragStartValue == nil { dragStartValue = value }
                        let start = dragStartValue ?? value
                        let delta = Float(-gesture.translation.height / 140.0)
                        let next = max(0, min(1, start + delta))
                        if abs(next - value) > 0.002 {
                            value = next
                            onChange(next)
                        }
                    }
                    .onEnded { _ in dragStartValue = nil }
            )
            .onTapGesture(count: 2) {
                value = defaultValue
                onChange(defaultValue)
            }

            Text(subtitle)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(isDimmed ? palette.silkscreenDim : (palette.isChrome ? palette.silkscreen : accentColor))
        }
    }
}

/// Sculpted 1980s mechanical rectangular push-button with 3D beveled keycap & embedded slit LED.
struct HiFiPushButton<Icon: View>: View {
    let label: String
    var sublabel: String? = nil
    let isActive: Bool
    let palette: HiFiPalette
    var ledColor: Color = HiFiPalette.ledAmber
    var width: CGFloat? = nil
    var height: CGFloat = 38
    var action: () -> Void
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        Button(action: action) {
            VStack(spacing: sublabel == nil ? 4 : 2.5) {
                // Embedded glowing slit LED inside recessed dark bezel
                Capsule()
                    .fill(isActive ? ledColor : Color.black.opacity(palette.isChrome ? 0.35 : 0.65))
                    .frame(width: 20, height: 3.2)
                    .shadow(color: isActive ? ledColor.opacity(0.95) : .clear, radius: 4.5)

                HStack(spacing: 4) {
                    icon()
                    Text(label)
                        .font(.system(size: 8.8, weight: .heavy, design: .monospaced))
                        .tracking(0.7)
                        .foregroundColor(isActive ? palette.buttonLabelActive : palette.buttonLabelIdle)
                }

                if let sublabel {
                    Text(sublabel)
                        .font(.system(size: 7.0, weight: .semibold, design: .monospaced))
                        .tracking(0.9)
                        .foregroundColor(isActive ? palette.silkscreen.opacity(0.75) : palette.silkscreenDim.opacity(0.8))
                }
            }
            .frame(maxWidth: width == nil ? .infinity : width, minHeight: height, maxHeight: height)
            .background(
                ZStack {
                    // Button cast shadow (recedes when button is depressed!)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.black.opacity(palette.isChrome ? 0.32 : 0.78))
                        .offset(y: isActive ? 0.5 : 2.5)
                        .blur(radius: isActive ? 1 : 2.5)

                    // Beveled metallic keycap
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: isActive
                                    ? [palette.buttonTopActive, palette.buttonBottomActive]
                                    : [palette.buttonTopIdle, palette.buttonBottomIdle],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
            .overlay(
                // Top specular bevel & bottom shadow bevel
                RoundedRectangle(cornerRadius: 4)
                    .stroke(
                        LinearGradient(
                            colors: isActive
                                ? [Color.black.opacity(0.45), palette.buttonRimHighlight.opacity(0.5)]
                                : [palette.buttonRimHighlight, palette.buttonRimShadow],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1.0
                    )
            )
            .overlay(
                // Subtle active LED glow edge
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isActive ? ledColor.opacity(0.42) : Color.clear, lineWidth: 0.9)
            )
            .offset(y: isActive ? 1.0 : 0)
        }
        .buttonStyle(.plain)
    }
}

/// Crisp vector icons for the 4 studio polar pickup patterns.
struct PolarPatternIcon: View {
    let pattern: PickupPattern
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let c = CGPoint(x: w / 2, y: h / 2)
            let style = StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round)

            switch pattern {
            case .cardioid:
                var p = Path()
                p.move(to: CGPoint(x: c.x, y: h * 0.84))
                p.addCurve(to: CGPoint(x: c.x, y: h * 0.22), control1: CGPoint(x: w * 0.08, y: h * 0.72), control2: CGPoint(x: w * 0.14, y: h * 0.16))
                p.addCurve(to: CGPoint(x: c.x, y: h * 0.84), control1: CGPoint(x: w * 0.86, y: h * 0.16), control2: CGPoint(x: w * 0.92, y: h * 0.72))
                ctx.stroke(p, with: .color(color), style: style)

            case .omnidirectional:
                let rect = CGRect(x: w * 0.16, y: h * 0.16, width: w * 0.68, height: h * 0.68)
                ctx.stroke(Path(ellipseIn: rect), with: .color(color), style: style)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 1.2, y: c.y - 1.2, width: 2.4, height: 2.4)), with: .color(color))

            case .bidirectional:
                let r = h * 0.24
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - 2 * r, width: 2 * r, height: 2 * r)), with: .color(color), style: style)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y, width: 2 * r, height: 2 * r)), with: .color(color), style: style)

            case .stereo:
                let r = w * 0.26
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 1.45, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(color), style: style)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.55, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(color), style: style)
            }
        }
        .frame(width: 13, height: 13)
    }
}

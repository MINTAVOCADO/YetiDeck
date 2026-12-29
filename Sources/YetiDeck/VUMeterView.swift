import SwiftUI

/// Authentic 1980s warm-amber backlit analog needle VU meter with live voice-reactive tungsten bloom.
struct AnalogVUMeter: View {
    let channelLabel: String
    let level: Float        // 0.0 ... 1.0
    let isPeak: Bool
    let isDimmed: Bool

    private var needleAngle: Double {
        let clamped = Double(max(0, min(1, level)))
        return -46.0 + clamped * 92.0
    }

    // Subtle warm lamp bloom when voice drives the meter
    private var lampBoost: Double {
        isDimmed ? 0.0 : Double(min(1, level)) * 0.22
    }

    var body: some View {
        ZStack {
            // Warm tungsten backlit dial face (brightens subtly with voice)
            RoundedRectangle(cornerRadius: 4)
                .fill(
                    RadialGradient(
                        colors: isDimmed
                            ? [HiFiPalette.vuDialMid.opacity(0.28), HiFiPalette.vuDialEdge.opacity(0.20), Color(red: 0.12, green: 0.09, blue: 0.06)]
                            : [HiFiPalette.vuDialTop, HiFiPalette.vuDialMid, HiFiPalette.vuDialEdge],
                        center: UnitPoint(x: 0.5, y: 0.24),
                        startRadius: 4,
                        endRadius: 125
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(red: 1.0, green: 0.88, blue: 0.55).opacity(lampBoost))
                        .blendMode(.plusLighter)
                )

            // Printed analog scale, ticks, and needle
            Canvas { ctx, size in
                let pivot = CGPoint(x: size.width / 2, y: size.height + 24)
                let outerR = size.height + 8
                let innerR = size.height - 2

                let marks: [(Double, String, Bool)] = [
                    (-44, "-20", false),
                    (-30, "-10", false),
                    (-18, "-7", false),
                    (-8,  "-5", false),
                    (4,   "-3", false),
                    (18,  "0",  false),
                    (32,  "+2", true),
                    (44,  "+3", true)
                ]

                // Normal scale arc
                var normalArc = Path()
                normalArc.addArc(
                    center: pivot,
                    radius: outerR - 4,
                    startAngle: .degrees(-90 - 44),
                    endAngle: .degrees(-90 + 18),
                    clockwise: false
                )
                ctx.stroke(normalArc, with: .color(HiFiPalette.vuInk.opacity(0.88)), lineWidth: 1.35)

                // Red overload arc
                var redArc = Path()
                redArc.addArc(
                    center: pivot,
                    radius: outerR - 3.5,
                    startAngle: .degrees(-90 + 18),
                    endAngle: .degrees(-90 + 44),
                    clockwise: false
                )
                ctx.stroke(redArc, with: .color(HiFiPalette.vuRed), lineWidth: 3.2)

                // Minor ticks
                for deg in stride(from: -44.0, through: 44.0, by: 4.0) {
                    let rad = (deg - 90.0) * .pi / 180.0
                    let p1 = CGPoint(x: pivot.x + cos(rad) * (innerR + 2), y: pivot.y + sin(rad) * (innerR + 2))
                    let p2 = CGPoint(x: pivot.x + cos(rad) * (outerR - 4), y: pivot.y + sin(rad) * (outerR - 4))
                    var tick = Path()
                    tick.move(to: p1)
                    tick.addLine(to: p2)
                    let isRed = deg > 18
                    ctx.stroke(tick, with: .color((isRed ? HiFiPalette.vuRed : HiFiPalette.vuInk).opacity(0.55)), lineWidth: 0.7)
                }

                // Major ticks + labels
                for (deg, label, isRed) in marks {
                    let rad = (deg - 90.0) * .pi / 180.0
                    let p1 = CGPoint(x: pivot.x + cos(rad) * (innerR - 2), y: pivot.y + sin(rad) * (innerR - 2))
                    let p2 = CGPoint(x: pivot.x + cos(rad) * (outerR - 2), y: pivot.y + sin(rad) * (outerR - 2))
                    var tick = Path()
                    tick.move(to: p1)
                    tick.addLine(to: p2)
                    ctx.stroke(tick, with: .color(isRed ? HiFiPalette.vuRed : HiFiPalette.vuInk), lineWidth: 1.3)

                    let lp = CGPoint(x: pivot.x + cos(rad) * (outerR + 8), y: pivot.y + sin(rad) * (outerR + 8))
                    let text = Text(label)
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .foregroundColor(isRed ? HiFiPalette.vuRed : HiFiPalette.vuInk)
                    ctx.draw(text, at: lp, anchor: .center)
                }

                let vuBadge = Text("VU")
                    .font(.system(size: 13.5, weight: .heavy, design: .serif))
                    .foregroundColor(HiFiPalette.vuInk.opacity(0.85))
                ctx.draw(vuBadge, at: CGPoint(x: size.width / 2, y: size.height * 0.64), anchor: .center)

                let chBadge = Text(channelLabel)
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(HiFiPalette.vuInk.opacity(0.68))
                ctx.draw(chBadge, at: CGPoint(x: 16, y: size.height - 10), anchor: .leading)

                // Needle cast shadow
                let nRad = (needleAngle - 90.0) * .pi / 180.0
                let tip = CGPoint(x: pivot.x + cos(nRad) * (outerR + 2), y: pivot.y + sin(nRad) * (outerR + 2))
                var shadowPath = Path()
                shadowPath.move(to: CGPoint(x: pivot.x + 2, y: pivot.y))
                shadowPath.addLine(to: CGPoint(x: tip.x + 2, y: tip.y + 2))
                ctx.stroke(shadowPath, with: .color(Color.black.opacity(0.30)), lineWidth: 2.2)

                // Needle blade
                var needlePath = Path()
                needlePath.move(to: pivot)
                needlePath.addLine(to: tip)
                ctx.stroke(needlePath, with: .color(Color(red: 0.08, green: 0.06, blue: 0.05)), lineWidth: 1.65)
            }
            .clipped()

            // Peak LED
            VStack {
                HStack {
                    Spacer()
                    HStack(spacing: 3) {
                        Text("PEAK")
                            .font(.system(size: 6.5, weight: .bold, design: .monospaced))
                            .foregroundColor(HiFiPalette.vuInk.opacity(0.75))
                        Circle()
                            .fill(isPeak ? HiFiPalette.ledRed : Color(red: 0.30, green: 0.12, blue: 0.10))
                            .frame(width: 6, height: 6)
                            .shadow(color: isPeak ? HiFiPalette.ledRed : .clear, radius: 4)
                    }
                    .padding(.top, 5)
                    .padding(.trailing, 7)
                }
                Spacer()
            }

            // Pivot hood
            VStack {
                Spacer()
                HalfCircle()
                    .fill(Color(white: 0.07))
                    .frame(width: 28, height: 11)
            }

            // Acrylic glass diagonal specular reflection + recessed inner shadow
            LinearGradient(
                colors: [Color.white.opacity(0.24), Color.clear, Color.black.opacity(0.28)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.black.opacity(0.88), lineWidth: 2.2)
        }
        .frame(height: 82)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .animation(.interpolatingSpring(stiffness: 240, damping: 22), value: needleAngle)
    }
}

/// Live 1980s Vacuum Fluorescent Display (VFD) 16-band phosphor spectrum analyzer with falling peak-hold caps.
struct VFDSpectrumView: View {
    let bands: [Float]
    let peaks: [Float]
    let isMuted: Bool
    let isActive: Bool

    private let segments = 8

    var body: some View {
        Canvas { ctx, size in
            let count = min(bands.count, 16)
            guard count > 0 else { return }

            let gapX: CGFloat = 2.5
            let barW = (size.width - CGFloat(count - 1) * gapX) / CGFloat(count)
            let gapY: CGFloat = 1.6
            let segH = (size.height - CGFloat(segments - 1) * gapY) / CGFloat(segments)

            for i in 0..<count {
                let x = CGFloat(i) * (barW + gapX)
                let level = isMuted ? 0 : Double(max(0, min(1, bands[i])))
                let peak = isMuted ? 0 : Double(max(0, min(1, i < peaks.count ? peaks[i] : 0)))
                let litSegs = Int(round(level * Double(segments)))
                let peakSeg = Int(floor(peak * Double(segments)))

                for s in 0..<segments {
                    let y = size.height - CGFloat(s + 1) * segH - CGFloat(s) * gapY
                    let rect = CGRect(x: x, y: y, width: barW, height: segH)
                    let path = Path(roundedRect: rect, cornerRadius: 0.8)

                    // Classic 80s VFD phosphor color zones: cyan/emerald -> amber -> crimson top
                    let segColor: Color = {
                        if s >= segments - 1 { return HiFiPalette.ledRed }
                        if s >= segments - 3 { return HiFiPalette.ledAmber }
                        return HiFiPalette.vfdCyan
                    }()

                    if s < litSegs {
                        ctx.fill(path, with: .color(segColor))
                    } else if s == peakSeg && peak > 0.08 {
                        ctx.fill(path, with: .color(segColor.opacity(0.95)))
                    } else {
                        // Subtle unlit phosphor filament grid
                        ctx.fill(path, with: .color(HiFiPalette.vfdCyan.opacity(isActive ? 0.07 : 0.035)))
                    }
                }
            }
        }
        .frame(width: 146, height: 24)
    }
}

private struct HalfCircle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(
            center: CGPoint(x: rect.midX, y: rect.maxY),
            radius: rect.width / 2,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        p.closeSubpath()
        return p
    }
}

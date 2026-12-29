#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="YetiDeck"
BUILD_BIN="$DIR/.build/release/$APP_NAME"
APP_BUNDLE="$DIR/$APP_NAME.app"
INSTALL_PATH="/Applications/$APP_NAME.app"

echo "1. Building release binary..."
cd "$DIR"
swift build -c release

echo "2. Generating 1980s Hi-Fi AppIcon.icns..."
ICONSET="$DIR/.build/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"

swift - << 'SWIFT' "$ICONSET"
import AppKit

let outDir = CommandLine.arguments[1]
let sizes: [(String, CGFloat)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
]

func drawIcon(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    let ctx = NSGraphicsContext.current!.cgContext
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.06
    let body = rect.insetBy(dx: inset, dy: inset)
    let radius = size * 0.21

    // Brushed gunmetal aluminum body
    let bodyPath = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(bodyPath)
    ctx.clip()
    let bgGrad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            CGColor(red: 0.22, green: 0.23, blue: 0.25, alpha: 1),
            CGColor(red: 0.10, green: 0.11, blue: 0.12, alpha: 1)
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

    // Recessed VU meter window in upper half
    let vuRect = CGRect(x: size * 0.16, y: size * 0.44, width: size * 0.68, height: size * 0.36)
    let vuPath = CGPath(roundedRect: vuRect, cornerWidth: size * 0.05, cornerHeight: size * 0.05, transform: nil)
    ctx.saveGState()
    ctx.addPath(vuPath)
    ctx.clip()
    let vuGrad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            CGColor(red: 0.99, green: 0.85, blue: 0.50, alpha: 1),
            CGColor(red: 0.86, green: 0.58, blue: 0.18, alpha: 1)
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(vuGrad, start: CGPoint(x: size/2, y: vuRect.maxY), end: CGPoint(x: size/2, y: vuRect.minY), options: [])

    // VU scale arc + red zone
    let pivot = CGPoint(x: size / 2, y: vuRect.minY - size * 0.06)
    let arcR = size * 0.32
    ctx.setStrokeColor(CGColor(red: 0.15, green: 0.09, blue: 0.05, alpha: 0.9))
    ctx.setLineWidth(max(1.2, size * 0.014))
    ctx.addArc(center: pivot, radius: arcR, startAngle: .pi * 0.72, endAngle: .pi * 0.40, clockwise: true)
    ctx.strokePath()

    ctx.setStrokeColor(CGColor(red: 0.85, green: 0.14, blue: 0.10, alpha: 1))
    ctx.setLineWidth(max(1.8, size * 0.022))
    ctx.addArc(center: pivot, radius: arcR, startAngle: .pi * 0.40, endAngle: .pi * 0.28, clockwise: true)
    ctx.strokePath()

    // Needle pointing to sweet spot
    ctx.setStrokeColor(CGColor(red: 0.10, green: 0.08, blue: 0.06, alpha: 1))
    ctx.setLineWidth(max(1.2, size * 0.016))
    ctx.move(to: pivot)
    let angle = CGFloat.pi * 0.43
    ctx.addLine(to: CGPoint(x: pivot.x + cos(angle) * (arcR * 1.05), y: pivot.y + sin(angle) * (arcR * 1.05)))
    ctx.strokePath()
    ctx.restoreGState()

    // VU window dark frame
    ctx.addPath(vuPath)
    ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.85))
    ctx.setLineWidth(max(1.2, size * 0.018))
    ctx.strokePath()

    // Bottom machined aluminum rotary knob
    let knobR = size * 0.135
    let knobCenter = CGPoint(x: size * 0.50, y: size * 0.24)
    let knobRect = CGRect(x: knobCenter.x - knobR, y: knobCenter.y - knobR, width: knobR * 2, height: knobR * 2)
    ctx.setFillColor(CGColor(red: 0.35, green: 0.37, blue: 0.40, alpha: 1))
    ctx.fillEllipse(in: knobRect)
    ctx.setStrokeColor(CGColor(red: 0.85, green: 0.87, blue: 0.90, alpha: 0.5))
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokeEllipse(in: knobRect)

    // Amber pointer notch on knob
    ctx.setStrokeColor(CGColor(red: 1.0, green: 0.65, blue: 0.15, alpha: 1))
    ctx.setLineWidth(max(1.5, size * 0.02))
    ctx.setLineCap(.round)
    ctx.move(to: knobCenter)
    ctx.addLine(to: CGPoint(x: knobCenter.x + knobR * 0.55, y: knobCenter.y + knobR * 0.55))
    ctx.strokePath()

    // Outer subtle aluminum bevel
    ctx.addPath(bodyPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    ctx.setLineWidth(max(1.0, size * 0.014))
    ctx.strokePath()

    img.unlockFocus()
    return img
}

for (name, sz) in sizes {
    let img = drawIcon(size: sz)
    if let tiff = img.tiffRepresentation,
       let rep = NSBitmapImageRep(data: tiff),
       let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
    }
}
SWIFT

iconutil -c icns "$ICONSET" -o "$DIR/.build/AppIcon.icns"

echo "3. Assembling $APP_NAME.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BUILD_BIN" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$DIR/.build/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

cat << 'PLIST' > "$APP_BUNDLE/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>YetiDeck</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.yetideck.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>YetiDeck</string>
    <key>CFBundleDisplayName</key>
    <string>YetiDeck</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>YetiDeck reads live audio levels from your Yeti X to drive the analog VU meters.</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "4. Installing to $INSTALL_PATH..."
rm -rf "$INSTALL_PATH"
cp -R "$APP_BUNDLE" "$INSTALL_PATH"

echo "Done! Bundle size: $(du -sh "$APP_BUNDLE" | awk '{print $1}')"

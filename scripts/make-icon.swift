#!/usr/bin/env swift
import AppKit

// Draws the app icon and writes it as an .icns file, and as a picture for the README.
//
//     swift scripts/make-icon.swift
//
// Run it from the root of the repository. It writes packaging/Resources/AppIcon.icns and
// docs/icon.png. Both are checked in, so this is only needed when the picture changes.
//
// The picture: a speech bubble that is a mug of coffee. The last of its three dots is green, the sign
// of being online. Everything is drawn here from plain shapes. No system symbol is used, since their
// licence does not allow them in an app icon, and no logo of any chat app.

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

/// Draws into the current context, which is `side` pixels wide and scaled to 1024 points.
func draw(side: Int) {
    // The smallest sizes have no room for the steam. The mug moves to the middle and its dots grow.
    let isSmall = side < 48
    let lift: CGFloat = isSmall ? 34 : 0

    // The plate, with a spot of light behind the mug. A shadow does not follow the scale by itself.
    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let scale = CGFloat(side) / 1024
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
    shadow.shadowBlurRadius = 22 * scale
    shadow.shadowOffset = NSSize(width: 0, height: -10 * scale)
    shadow.set()
    color(0x004F46).setFill()
    plate.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    plate.addClip()
    let light = NSPoint(x: 512, y: 560)
    NSGradient(colors: [color(0x147A6D), color(0x004F46), color(0x002B27)], atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
        .draw(fromCenter: light, radius: 0, toCenter: light, radius: 640, options: [.drawsAfterEndingLocation])
    NSGraphicsContext.restoreGraphicsState()

    // The mug: its handle, the bubble and the tail of the bubble.
    let cream = color(0xF9F1E4)
    cream.setFill()
    cream.setStroke()
    let handle = NSBezierPath(roundedRect: NSRect(x: 668, y: 402 + lift, width: 166, height: 212), xRadius: 78, yRadius: 78)
    handle.lineWidth = 52
    handle.stroke()
    NSBezierPath(roundedRect: NSRect(x: 190, y: 332 + lift, width: 550, height: 352), xRadius: 96, yRadius: 96).fill()
    let tail = NSBezierPath()
    tail.move(to: NSPoint(x: 274, y: 362 + lift))
    tail.line(to: NSPoint(x: 274, y: 222 + lift))
    tail.line(to: NSPoint(x: 428, y: 348 + lift))
    tail.close()
    tail.lineJoinStyle = .round
    tail.lineWidth = 24
    tail.fill()
    tail.stroke()

    if !isSmall {
        cream.withAlphaComponent(0.78).setStroke()
        for x in [370.0, 465.0, 560.0] {
            let steam = NSBezierPath()
            steam.move(to: NSPoint(x: x, y: 730))
            steam.curve(to: NSPoint(x: x, y: 834), controlPoint1: NSPoint(x: x + 44, y: 764),
                        controlPoint2: NSPoint(x: x - 44, y: 800))
            steam.lineWidth = 24
            steam.lineCapStyle = .round
            steam.stroke()
        }
    }

    func dot(_ x: CGFloat, _ radius: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: x - radius, y: 508 + lift - radius, width: 2 * radius, height: 2 * radius))
    }
    color(0xA3B1A7).setFill()
    dot(318, isSmall ? 58 : 46).fill()
    dot(465, isSmall ? 58 : 46).fill()
    NSGradient(starting: color(0x86DB7C), ending: color(0x3BA44C))!.draw(in: dot(612, isSmall ? 78 : 64), angle: -90)
}

func png(side: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
    draw(side: side)
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

let target = "packaging/Resources/AppIcon.icns"
let folder = FileManager.default.temporaryDirectory.appending(path: "icon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: folder) }
for points in [16, 32, 128, 256, 512] {
    try png(side: points).write(to: folder.appending(path: "icon_\(points)x\(points).png"))
    try png(side: points * 2).write(to: folder.appending(path: "icon_\(points)x\(points)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(filePath: "/usr/bin/iconutil")
iconutil.arguments = ["--convert", "icns", "--output", target, folder.path(percentEncoded: false)]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
try png(side: 256).write(to: URL(filePath: "docs/icon.png"))

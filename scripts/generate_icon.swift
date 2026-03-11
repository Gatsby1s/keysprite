import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("usage: generate_icon.swift <iconset_dir>\n", stderr)
    exit(1)
}

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

let sizes = [16, 32, 128, 256, 512]

for size in sizes {
    try render(size: size, suffix: "", pixelSize: size)
    try render(size: size, suffix: "@2x", pixelSize: size * 2)
}

func render(size: Int, suffix: String, pixelSize: Int) throws {
    let canvas = CGFloat(pixelSize)
    let image = NSImage(size: NSSize(width: canvas, height: canvas))
    image.lockFocus()

    func scale(_ value: CGFloat) -> CGFloat {
        canvas * value
    }

    let rect = NSRect(x: 0, y: 0, width: canvas, height: canvas)
    NSColor.clear.setFill()
    rect.fill()

    let background = NSBezierPath(
        roundedRect: rect.insetBy(dx: scale(0.06), dy: scale(0.06)),
        xRadius: scale(0.22),
        yRadius: scale(0.22)
    )
    NSColor(calibratedRed: 0.10, green: 0.42, blue: 0.30, alpha: 1.0).setFill()
    background.fill()

    let insetRect = rect.insetBy(dx: scale(0.20), dy: scale(0.20))
    let ring = NSBezierPath(roundedRect: insetRect, xRadius: scale(0.18), yRadius: scale(0.18))
    NSColor(calibratedRed: 0.95, green: 0.88, blue: 0.72, alpha: 1.0).setStroke()
    ring.lineWidth = scale(0.06)
    ring.stroke()

    let pointer = NSBezierPath()
    pointer.move(to: NSPoint(x: scale(0.40), y: scale(0.70)))
    pointer.line(to: NSPoint(x: scale(0.67), y: scale(0.55)))
    pointer.line(to: NSPoint(x: scale(0.52), y: scale(0.34)))
    pointer.close()
    NSColor.white.setFill()
    pointer.fill()

    let sparkle = NSBezierPath()
    sparkle.move(to: NSPoint(x: scale(0.70), y: scale(0.78)))
    sparkle.line(to: NSPoint(x: scale(0.73), y: scale(0.70)))
    sparkle.line(to: NSPoint(x: scale(0.81), y: scale(0.67)))
    sparkle.line(to: NSPoint(x: scale(0.73), y: scale(0.64)))
    sparkle.line(to: NSPoint(x: scale(0.70), y: scale(0.56)))
    sparkle.line(to: NSPoint(x: scale(0.67), y: scale(0.64)))
    sparkle.line(to: NSPoint(x: scale(0.59), y: scale(0.67)))
    sparkle.line(to: NSPoint(x: scale(0.67), y: scale(0.70)))
    sparkle.close()
    NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.33, alpha: 1.0).setFill()
    sparkle.fill()

    image.unlockFocus()

    guard
        let tiff = image.tiffRepresentation,
        let rep = NSBitmapImageRep(data: tiff),
        let png = rep.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "KeySpriteIcon", code: 1)
    }

    let filename = "icon_\(size)x\(size)\(suffix).png"
    try png.write(to: outputDirectory.appendingPathComponent(filename))
}

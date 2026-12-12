import AppKit
import Foundation

let arguments = CommandLine.arguments
let output = arguments.count > 1 ? arguments[1] : "Resources/AppIcon.icns"
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent(".build/AppIcon.iconset")
let master = root.appendingPathComponent(".build/AppIcon-1024.png")

try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

NSColor.clear.setFill()
NSRect(x: 0, y: 0, width: size, height: size).fill()

let outer = NSRect(x: 72, y: 72, width: 880, height: 880)
let squircle = NSBezierPath(roundedRect: outer, xRadius: 205, yRadius: 205)

NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.32)
shadow.shadowBlurRadius = 38
shadow.shadowOffset = NSSize(width: 0, height: -14)
shadow.set()
NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.08, alpha: 1).setFill()
squircle.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
squircle.addClip()
let gradient = NSGradient(
    starting: NSColor(calibratedRed: 0.17, green: 0.18, blue: 0.21, alpha: 1),
    ending: NSColor(calibratedRed: 0.035, green: 0.04, blue: 0.05, alpha: 1)
)
gradient?.draw(in: outer, angle: -90)

let border = NSBezierPath(roundedRect: outer.insetBy(dx: 1.5, dy: 1.5), xRadius: 203, yRadius: 203)
NSColor.white.withAlphaComponent(0.10).setStroke()
border.lineWidth = 3
border.stroke()
NSGraphicsContext.restoreGraphicsState()

let envelopeRect = NSRect(x: 262, y: 358, width: 500, height: 338)
NSGraphicsContext.saveGraphicsState()
let envelopeShadow = NSShadow()
envelopeShadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
envelopeShadow.shadowBlurRadius = 26
envelopeShadow.shadowOffset = NSSize(width: 0, height: -10)
envelopeShadow.set()
let envelope = NSBezierPath(roundedRect: envelopeRect, xRadius: 44, yRadius: 44)
NSColor.white.setFill()
envelope.fill()
NSGraphicsContext.restoreGraphicsState()

let flap = NSBezierPath()
flap.move(to: NSPoint(x: envelopeRect.minX + 10, y: envelopeRect.maxY - 14))
flap.line(to: NSPoint(x: envelopeRect.midX, y: envelopeRect.minY + 118))
flap.line(to: NSPoint(x: envelopeRect.maxX - 10, y: envelopeRect.maxY - 14))
flap.lineWidth = 24
flap.lineCapStyle = .round
flap.lineJoinStyle = .round
NSColor(calibratedRed: 0.075, green: 0.085, blue: 0.10, alpha: 1).setStroke()
flap.stroke()

let dotRect = NSRect(x: 728, y: 692, width: 108, height: 108)
NSGraphicsContext.saveGraphicsState()
let dotShadow = NSShadow()
dotShadow.shadowColor = NSColor(calibratedRed: 0.25, green: 0.48, blue: 1, alpha: 0.65)
dotShadow.shadowBlurRadius = 22
dotShadow.shadowOffset = .zero
dotShadow.set()
NSColor(calibratedRed: 0.36, green: 0.58, blue: 1.0, alpha: 1).setFill()
NSBezierPath(ovalIn: dotRect).fill()
NSGraphicsContext.restoreGraphicsState()

let dotHighlight = NSBezierPath(ovalIn: dotRect.insetBy(dx: 8, dy: 8))
NSColor.white.withAlphaComponent(0.22).setStroke()
dotHighlight.lineWidth = 3
dotHighlight.stroke()

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Could not render icon\n", stderr)
    exit(1)
}
try png.write(to: master)

let variants: [(String, Int)] = [
    ("icon_16x16", 16),
    ("icon_16x16@2x", 32),
    ("icon_32x32", 32),
    ("icon_32x32@2x", 64),
    ("icon_128x128", 128),
    ("icon_128x128@2x", 256),
    ("icon_256x256", 256),
    ("icon_256x256@2x", 512),
    ("icon_512x512", 512),
    ("icon_512x512@2x", 1024)
]

for (name, pixels) in variants {
    let destination = iconset.appendingPathComponent("\(name).png")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
    process.arguments = ["-z", "\(pixels)", "\(pixels)", master.path, "--out", destination.path]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent(output).path]
try iconutil.run()
iconutil.waitUntilExit()

print("Icon written to \(output)")

import Foundation
import Cocoa
import CoreGraphics

func createIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    
    let context = NSGraphicsContext.current!.cgContext
    
    // Background: Rounded rectangle with gradient
    let rect = CGRect(x: size * 0.05, y: size * 0.05, width: size * 0.9, height: size * 0.9)
    let path = CGPath(roundedRect: rect, cornerWidth: size * 0.2, cornerHeight: size * 0.2, transform: nil)
    context.addPath(path)
    context.clip()
    
    let colors = [NSColor.systemBlue.cgColor, NSColor.systemIndigo.cgColor] as CFArray
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
    
    // Icon content: A symlink arrow and an external drive
    // External Drive base
    let driveRect = CGRect(x: size * 0.2, y: size * 0.2, width: size * 0.6, height: size * 0.3)
    let drivePath = CGPath(roundedRect: driveRect, cornerWidth: size * 0.05, cornerHeight: size * 0.05, transform: nil)
    context.setFillColor(NSColor.white.withAlphaComponent(0.2).cgColor)
    context.addPath(drivePath)
    context.fillPath()
    
    context.setStrokeColor(NSColor.white.cgColor)
    context.setLineWidth(size * 0.03)
    context.addPath(drivePath)
    context.strokePath()
    
    // Status dots on drive
    for i in 0..<3 {
        let dotRect = CGRect(x: size * 0.25 + CGFloat(i) * size * 0.08, y: size * 0.3, width: size * 0.04, height: size * 0.04)
        context.addEllipse(in: dotRect)
        context.setFillColor(NSColor.white.cgColor)
        context.fillPath()
    }
    
    // Symlink Arrow
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.setLineWidth(size * 0.06)
    
    // Curve
    context.beginPath()
    context.move(to: CGPoint(x: size * 0.3, y: size * 0.6))
    context.addCurve(to: CGPoint(x: size * 0.7, y: size * 0.7), control1: CGPoint(x: size * 0.3, y: size * 0.8), control2: CGPoint(x: size * 0.7, y: size * 0.85))
    context.strokePath()
    
    // Arrow head
    context.beginPath()
    context.move(to: CGPoint(x: size * 0.6, y: size * 0.75))
    context.addLine(to: CGPoint(x: size * 0.7, y: size * 0.7))
    context.addLine(to: CGPoint(x: size * 0.62, y: size * 0.62))
    context.strokePath()
    
    // App icon "badge" - a small checkmark
    let checkCircle = CGRect(x: size * 0.6, y: size * 0.2, width: size * 0.25, height: size * 0.25)
    context.setFillColor(NSColor.systemGreen.cgColor)
    context.fillEllipse(in: checkCircle)
    
    context.beginPath()
    context.move(to: CGPoint(x: size * 0.65, y: size * 0.32))
    context.addLine(to: CGPoint(x: size * 0.7, y: size * 0.27))
    context.addLine(to: CGPoint(x: size * 0.8, y: size * 0.38))
    context.setStrokeColor(NSColor.white.cgColor)
    context.setLineWidth(size * 0.04)
    context.strokePath()
    
    image.unlockFocus()
    return image
}

let iconSizes: [CGFloat] = [16, 32, 64, 128, 256, 512, 1024]
let iconSetURL = URL(fileURLWithPath: "AppIcon.iconset")
try? FileManager.default.createDirectory(at: iconSetURL, withIntermediateDirectories: true)

for size in iconSizes {
    let image = createIcon(size: size)
    let tiff = image.tiffRepresentation!
    let bitmap = NSBitmapImageRep(data: tiff)!
    let png = bitmap.representation(using: .png, properties: [:])!
    
    let scale1 = "icon_\(Int(size))x\(Int(size)).png"
    try! png.write(to: iconSetURL.appendingPathComponent(scale1))
    
    if size <= 512 {
        let scale2 = "icon_\(Int(size))x\(Int(size))@2x.png"
        let image2x = createIcon(size: size * 2)
        let tiff2x = image2x.tiffRepresentation!
        let bitmap2x = NSBitmapImageRep(data: tiff2x)!
        let png2x = bitmap2x.representation(using: .png, properties: [:])!
        try! png2x.write(to: iconSetURL.appendingPathComponent(scale2))
    }
}

// Convert iconset to icns
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", "AppIcon.iconset"]
try! process.run()
process.waitUntilExit()

// Move icns to Resources
try? FileManager.default.createDirectory(at: URL(fileURLWithPath: "Sources/SymlinkAppUpdater/Resources"), withIntermediateDirectories: true)
try? FileManager.default.removeItem(at: URL(fileURLWithPath: "Sources/SymlinkAppUpdater/Resources/AppIcon.icns"))
try! FileManager.default.moveItem(at: URL(fileURLWithPath: "AppIcon.icns"), to: URL(fileURLWithPath: "Sources/SymlinkAppUpdater/Resources/AppIcon.icns"))

// Cleanup
try? FileManager.default.removeItem(at: iconSetURL)

print("Icon generated and moved to Sources/SymlinkAppUpdater/Resources/AppIcon.icns")

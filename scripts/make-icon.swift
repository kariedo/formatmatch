// Draws Resources/AppIcon.icns and docs/images/icon.png.
// Usage: swift scripts/make-icon.swift
import AppKit

let canvas: CGFloat = 1024

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
  NSColor(
    srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
    blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func drawLetter(_ font: NSFont, _ fill: NSColor, center: CGPoint, angle: CGFloat = 0) {
  let letter = NSAttributedString(string: "A", attributes: [.font: font])
  let line = CTLineCreateWithAttributedString(letter)
  let run = (CTLineGetGlyphRuns(line) as! [CTRun])[0]
  var glyph = CGGlyph()
  CTRunGetGlyphs(run, CFRange(location: 0, length: 1), &glyph)
  guard let path = CTFontCreatePathForGlyph(font, glyph, nil) else { return }
  let box = path.boundingBox
  let context = NSGraphicsContext.current!.cgContext
  context.saveGState()
  context.translateBy(x: center.x, y: center.y)
  context.rotate(by: angle * .pi / 180)
  context.translateBy(x: -box.midX, y: -box.midY)
  context.addPath(path)
  context.setFillColor(fill.cgColor)
  context.fillPath()
  context.restoreGState()
}

/// A styled letter fades out behind the plain one that replaces it.
func drawIcon() {
  let body = NSBezierPath(
    roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
  NSGradient(starting: color(0x1B2A4A), ending: color(0x2F6FDE))!.draw(in: body, angle: 60)

  let serif = NSFont(name: "Georgia-BoldItalic", size: 560) ?? .boldSystemFont(ofSize: 560)
  drawLetter(serif, color(0xFFB347, 0.95), center: CGPoint(x: 385, y: 590), angle: 10)
  drawLetter(.systemFont(ofSize: 640, weight: .bold), .white, center: CGPoint(x: 590, y: 455))
}

func png(_ pixels: Int) -> Data {
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
  let scale = CGFloat(pixels) / canvas
  NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
  drawIcon()
  NSGraphicsContext.restoreGraphicsState()
  return bitmap.representation(using: .png, properties: [:])!
}

let files = FileManager.default
let iconset = files.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? files.removeItem(at: iconset)
try files.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
  try png(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
  try png(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
try files.createDirectory(atPath: "docs/images", withIntermediateDirectories: true)
try png(256).write(to: URL(fileURLWithPath: "docs/images/icon.png"))
exit(iconutil.terminationStatus)

// Draws the Yalla Netla3 app icon: a dotted path from home (a ring) to a rose pin, on indigo.
// Usage (macOS): swift tool/make_icon.swift <output.png> [size] [mark]
// Then resize with sips into ios/Runner/Assets.xcassets/AppIcon.appiconset (no alpha).
// With `mark`: the mark alone on a transparent canvas, for the launch screen
// (path in lavender so it reads on both the light and the dark launch background).
// Same drawing as tool/make_icons.py, which makes the Android and web icons.
import AppKit

let args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "icon.png"
let size = CGFloat(args.count > 2 ? Double(args[2]) ?? 1024 : 1024)
let markOnly = args.count > 3 && args[3] == "mark"

func rgb(_ hex: UInt32) -> CGColor {
  CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
          blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
let indigo = rgb(0x2D2A6E), rose = rgb(0xB5617E)
let trailColor = markOnly ? rgb(0x8A87C9) : rgb(0xFFFFFF)

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .calibratedRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

if !markOnly {
  ctx.setFillColor(indigo)
  ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
}

// The mark lives in a 100-unit box.
let k = size * (markOnly ? 0.9 : 0.74) / 100
let off = (size - 100 * k) / 2
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: off + x * k, y: size - (off + y * k)) }

// The path: round dots every 8 units.
let trail = CGMutablePath()
trail.move(to: p(16, 86))
trail.addCurve(to: p(48, 62), control1: p(34, 86), control2: p(30, 64))
trail.addCurve(to: p(66, 42), control1: p(66, 60), control2: p(70, 54))
ctx.addPath(trail)
ctx.setStrokeColor(trailColor)
ctx.setLineWidth(5 * k)
ctx.setLineCap(.round)
ctx.setLineDash(phase: 0.01, lengths: [0.01, 8 * k]) // first dot one step after home
ctx.strokePath()
ctx.setLineDash(phase: 0, lengths: [])

// Home: an open ring.
ctx.setLineWidth(3.8 * k)
ctx.strokeEllipse(in: CGRect(x: p(16, 86).x - 5.2 * k, y: p(16, 86).y - 5.2 * k, width: 10.4 * k, height: 10.4 * k))

// The place: a pin with its hole cut out.
let pin = CGMutablePath()
pin.move(to: p(66, 4))
pin.addCurve(to: p(49, 20.3), control1: p(56.6, 4), control2: p(49, 11.3))
pin.addCurve(to: p(64.6, 42.7), control1: p(49, 30.9), control2: p(60.4, 39))
pin.addQuadCurve(to: p(67.4, 42.7), control: p(66, 43.8))
pin.addCurve(to: p(83, 20.3), control1: p(71.6, 39), control2: p(83, 30.9))
pin.addCurve(to: p(66, 4), control1: p(83, 11.3), control2: p(75.4, 4))
pin.closeSubpath()
let c = p(66, 20)
pin.addEllipse(in: CGRect(x: c.x - 6.2 * k, y: c.y - 6.2 * k, width: 12.4 * k, height: 12.4 * k))
ctx.addPath(pin)
ctx.setFillColor(rose)
ctx.fillPath(using: .evenOdd)

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")

// Draws the Yalla Netla3 app icon (green pin with an outward arrow on dark ground).
// Usage (macOS): swift tool/make_icon.swift <output.png> [size] [mark]
// Then resize with sips into ios/Runner/Assets.xcassets/AppIcon.appiconset (no alpha).
// With `mark`: the pin alone on a transparent canvas, for the launch screen.
import AppKit

let args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "icon.png"
let size = CGFloat(args.count > 2 ? Double(args[2]) ?? 1024 : 1024)
let markOnly = args.count > 3 && args[3] == "mark"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

if !markOnly {
  ctx.setFillColor(CGColor(red: 0x0E/255, green: 0x10/255, blue: 0x13/255, alpha: 1))
  ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
}

let s = size * (markOnly ? 0.9 : 0.62) / 64
let ox = (size - 64 * s) / 2
let oy = (size - 64 * s) / 2
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: size - (oy + y * s)) }

let pin = CGMutablePath()
pin.move(to: p(32, 4))
pin.addCurve(to: p(9, 26.6), control1: p(19.3, 4), control2: p(9, 14.1))
pin.addCurve(to: p(32, 60), control1: p(9, 43.5), control2: p(32, 60))
pin.addCurve(to: p(55, 26.6), control1: p(32, 60), control2: p(55, 43.5))
pin.addCurve(to: p(32, 4), control1: p(55, 14.1), control2: p(44.7, 4))
pin.closeSubpath()
ctx.addPath(pin)
ctx.setFillColor(CGColor(red: 0x3B/255, green: 0xD6/255, blue: 0x7F/255, alpha: 1))
ctx.fillPath()

let arrow = CGMutablePath()
arrow.move(to: p(25.5, 33.5)); arrow.addLine(to: p(39, 20))
arrow.move(to: p(30, 20)); arrow.addLine(to: p(39, 20)); arrow.addLine(to: p(39, 29))
ctx.addPath(arrow)
ctx.setStrokeColor(CGColor(red: 0x0E/255, green: 0x10/255, blue: 0x13/255, alpha: 1))
ctx.setLineWidth(5 * s)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.strokePath()

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")

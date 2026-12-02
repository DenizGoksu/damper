// Alt sekme çubuğu için logo simgesi (şablon görsel, saydam zemin) çizer.
// Kullanım: swift tools/sekme.swift <boyut-px> <çıktı.png>
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Foundation

let args = CommandLine.arguments
let px = CGFloat(Double(args[1])!)
let out = args[2]
let ctx = CGContext(data: nil, width: Int(px), height: Int(px), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// İşaret x 14–68, y 14–71 arasında; 58 birimlik kareye sığdır ve ortala (y ekseni aşağı doğru)
let s = px / 58
ctx.translateBy(x: 0, y: px)
ctx.scaleBy(x: s, y: -s)
ctx.translateBy(x: 29 - 41, y: 29 - 42.5)

let d = CGMutablePath()
d.move(to: CGPoint(x: 14, y: 14)); d.addLine(to: CGPoint(x: 42, y: 14))
d.addCurve(to: CGPoint(x: 68, y: 38), control1: CGPoint(x: 58, y: 14), control2: CGPoint(x: 68, y: 25))
d.addCurve(to: CGPoint(x: 42, y: 62), control1: CGPoint(x: 68, y: 51), control2: CGPoint(x: 58, y: 62))
d.addLine(to: CGPoint(x: 32, y: 62)); d.addLine(to: CGPoint(x: 20, y: 71)); d.addLine(to: CGPoint(x: 20, y: 62))
d.addLine(to: CGPoint(x: 14, y: 62)); d.closeSubpath()
d.move(to: CGPoint(x: 26, y: 26)); d.addLine(to: CGPoint(x: 41, y: 26))
d.addCurve(to: CGPoint(x: 56, y: 38), control1: CGPoint(x: 50, y: 26), control2: CGPoint(x: 56, y: 31))
d.addCurve(to: CGPoint(x: 41, y: 50), control1: CGPoint(x: 56, y: 45), control2: CGPoint(x: 50, y: 50))
d.addLine(to: CGPoint(x: 26, y: 50)); d.closeSubpath()
ctx.setFillColor(CGColor(gray: 0, alpha: 1))
ctx.addPath(d); ctx.fillPath(using: .evenOdd)
ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
ctx.setLineWidth(6.5); ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: 23, y: 48)); ctx.addLine(to: CGPoint(x: 59, y: 28)); ctx.strokePath()

let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)

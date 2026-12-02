// Uygulama simgesini (Damper logosu, "Kapak") 1024x1024 PNG olarak çizer.
// Kullanım: swift tools/ikon.swift App/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit
import ImageIO
import UniformTypeIdentifiers

let size: CGFloat = 1024
let amber = NSColor(srgbRed: 1.0, green: 0.690, blue: 0.125, alpha: 1)   // #FFB020
let ink = NSColor(srgbRed: 0.043, green: 0.078, blue: 0.141, alpha: 1)   // #0B1424

// Saydamlık kanalı olmayan sRGB tuval (App Store simgede saydamlık kabul etmez)
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// Zemin (iOS köşeleri kendisi yuvarlar; simgede saydamlık olmamalı)
ctx.setFillColor(amber.cgColor)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

// Tasarımın 80x80'lik çizim alanı tüm simgeyi kaplar (y ekseni aşağı doğru)
let s: CGFloat = size / 80
ctx.translateBy(x: 0, y: size)
ctx.scaleBy(x: s, y: -s)

// D harfi biçiminde mesaj balonu (kuyruklu), ortası boş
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
ctx.setFillColor(ink.cgColor)
ctx.addPath(d); ctx.fillPath(using: .evenOdd)

// Kapalı damper kapağı ve menteşesi
ctx.setStrokeColor(ink.cgColor)
ctx.setLineWidth(5.5); ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: 23, y: 48)); ctx.addLine(to: CGPoint(x: 59, y: 28)); ctx.strokePath()
ctx.fillEllipse(in: CGRect(x: 37, y: 34, width: 8, height: 8))

let out = CommandLine.arguments.dropFirst().first ?? "icon-1024.png"
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
print("yazıldı:", out)

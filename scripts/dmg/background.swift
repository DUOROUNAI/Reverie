// 画 DMG 窗口的背景：swift scripts/dmg/background.swift <目录>，得到 bg.png 和 bg@2x.png，再用 tiffutil 合成 background.tiff。
import AppKit

let out = CommandLine.arguments.dropFirst().first ?? "."
let size = CGSize(width: 640, height: 400)
func color(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}
for scale in [1, 2] {
    let ctx = CGContext(data: nil, width: Int(size.width) * scale, height: Int(size.height) * scale, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    // 底：设置窗口同一套奶油色，上浅下深。
    let bg = CGGradient(colorsSpace: nil, colors: [color(0xEFE3C8), color(0xFBF6EA)] as CFArray, locations: nil)!
    ctx.drawLinearGradient(bg, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
    // 中间一个箭头，和图标中心同一条水平线（图标 y=200，从上往下数）。
    let y = size.height - 200, x0: CGFloat = 286, x1: CGFloat = 354
    ctx.setStrokeColor(color(0xD98A4E)); ctx.setLineWidth(7); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: x0, y: y)); ctx.addLine(to: CGPoint(x: x1, y: y))
    ctx.move(to: CGPoint(x: x1 - 18, y: y + 18)); ctx.addLine(to: CGPoint(x: x1, y: y)); ctx.addLine(to: CGPoint(x: x1 - 18, y: y - 18))
    ctx.strokePath()
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    rep.size = size
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/bg\(scale == 2 ? "@2x" : "").png"))
}

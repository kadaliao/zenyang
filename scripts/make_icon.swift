// 生成应用图标：swift scripts/make_icon.swift
//
// 图案取自主界面的「对开曲线」：黛蓝底，一条水平基线，
// 上面是青色的下行起伏，下面是较矮的紫色上行起伏，像倒影。
// 输出 1024×1024、不带透明通道的 PNG（App Store 要求图标不能有 alpha）。

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let side = CGFloat(size)

func rgb(_ hex: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

let background = rgb(0x14212A)  // 黛蓝
let download = rgb(0x4FD1D9)    // 青
let upload = rgb(0xB7A1FF)      // 紫
let baselineColor = rgb(0xE9F0EE)

/// 过给定点的平滑曲线（Catmull-Rom 转三次贝塞尔），点按 x 递增。
func smoothCurve(through points: [CGPoint], in path: CGMutablePath) {
    guard points.count > 1 else { return }
    path.addLine(to: points[0])
    for i in 0..<(points.count - 1) {
        let p0 = points[max(i - 1, 0)]
        let p1 = points[i]
        let p2 = points[i + 1]
        let p3 = points[min(i + 2, points.count - 1)]
        let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
        let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
        path.addCurve(to: p2, control1: c1, control2: c2)
    }
}

/// 从基线向上（sign = +1）或向下（sign = -1）长出的一片面积。
/// heights 是各控制点离基线的距离，横向均匀铺满并出血到画布两边。
func area(baseline: CGFloat, heights: [CGFloat], sign: CGFloat) -> CGPath {
    let bleed: CGFloat = 40
    let step = (side + bleed * 2) / CGFloat(heights.count - 1)
    let points = heights.enumerated().map { index, height in
        CGPoint(x: -bleed + CGFloat(index) * step, y: baseline + sign * height)
    }
    let path = CGMutablePath()
    path.move(to: CGPoint(x: -bleed, y: baseline))
    smoothCurve(through: points, in: path)
    path.addLine(to: CGPoint(x: side + bleed, y: baseline))
    path.closeSubpath()
    return path
}

guard let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else {
    fatalError("建不了画布")
}

// CoreGraphics 的原点在左下，y 向上。
context.setFillColor(background)
context.fill(CGRect(x: 0, y: 0, width: side, height: side))

// 基线偏下一点：上面的下行面积更高，整体重心落在画面中间。
let baseline: CGFloat = 410
// 控制点少而起伏大，缩到 60 像素时仍然看得出「一高一矮、上下对开」。
let downHeights: [CGFloat] = [120, 230, 170, 400, 250, 150, 230]
let upHeights: [CGFloat] = [70, 130, 90, 190, 120, 80, 120]

context.setFillColor(download)
context.addPath(area(baseline: baseline + 10, heights: downHeights, sign: 1))
context.fillPath()

context.setFillColor(upload)
context.addPath(area(baseline: baseline - 10, heights: upHeights, sign: -1))
context.fillPath()

// 基线：两片面积之间留一道缝，缝里一条亮线。
context.setFillColor(baselineColor)
context.fill(CGRect(x: 0, y: baseline - 4, width: side, height: 8))

guard let image = context.makeImage() else { fatalError("出不了图") }

let scriptURL = URL(fileURLWithPath: #filePath).standardizedFileURL
let root = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let output = root.appendingPathComponent("App/Assets.xcassets/AppIcon.appiconset/AppIcon.png")

guard let destination = CGImageDestinationCreateWithURL(
    output as CFURL, UTType.png.identifier as CFString, 1, nil
) else {
    fatalError("写不了 \(output.path)")
}
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("写 PNG 失败") }
print("已生成 \(output.path)")

import SwiftUI
import UIKit

/// 全局配色。设计依据见 docs/DESIGN.md「视觉」。
/// 原则：正常的读数只用墨色；琥珀和朱砂只在指标异常时出现。
enum Palette {
    /// 底色：浅色下是月白，深色下是黛蓝。
    static let paper = Color(light: 0xEEF3F1, dark: 0x14212A)
    /// 比底色高一层的面：分组背景、小组件里的衬底。
    static let raised = Color(light: 0xFAFCFB, dark: 0x1C2C36)
    /// 主文字。
    static let ink = Color(light: 0x17242B, dark: 0xE9F0EE)
    /// 次要文字、单位、说明。
    static let inkSecondary = Color(light: 0x5B6B72, dark: 0x93A4AA)
    /// 分隔线、进度条的槽。
    static let hairline = Color(light: 0xD3DDDA, dark: 0x2B3D48)

    /// 下行（青）。
    static let download = Color(light: 0x0B8F9C, dark: 0x4FD1D9)
    /// 上行（紫）。
    static let upload = Color(light: 0x7453D1, dark: 0xB7A1FF)

    /// 值得留意（琥珀）。
    static let attention = Color(light: 0xB87400, dark: 0xF2B544)
    /// 需要处理（朱砂）。
    static let warning = Color(light: 0xCF3B25, dark: 0xFF6B52)

    /// 某个级别对应的强调色。正常时返回 nil：不上色。
    static func tint(for level: VerdictLevel) -> Color? {
        switch level {
        case .good: nil
        case .attention: attention
        case .warning: warning
        }
    }
}

extension Color {
    /// 随浅色、深色模式切换的颜色，参数是 0xRRGGBB。
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// 字体。中文用系统的苹方；数字用压缩宽度的 SF，高而窄，像仪表读数。
enum Typeface {
    /// 读数用的数字字体：压缩宽度、等宽数字（数值跳动时不会左右抖）。
    static func numeral(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight).width(.compressed).monospacedDigit()
    }
}

import Foundation

/// 数值的显示格式。数字和单位分开返回，界面上数字用大字号、单位用小字号。
enum Format {
    struct Quantity: Sendable, Equatable {
        var value: String
        var unit: String

        /// 拼成一个字符串，如 "12.4 MB/s"。
        var joined: String { "\(value) \(unit)" }
    }

    enum ByteBase: Sendable {
        /// 1024 进位：内存、流量、网速。
        case binary
        /// 1000 进位：存储，和系统设置里的口径一致。
        case decimal

        var factor: Double { self == .binary ? 1024 : 1000 }
    }

    /// 网速，输入字节/秒。输出如 ("12.4", "MB/s")。
    static func rate(_ bytesPerSecond: Double) -> Quantity {
        scaled(max(0, bytesPerSecond), base: 1024, units: ["B/s", "KB/s", "MB/s", "GB/s"])
    }

    /// 字节数。输出如 ("5.12", "GB")。
    static func bytes(_ count: UInt64, base: ByteBase = .binary) -> Quantity {
        scaled(Double(count), base: base.factor, units: ["B", "KB", "MB", "GB", "TB"])
    }

    /// 百分比，输入 0...1。输出如 "82%"。
    static func percent(_ fraction: Double) -> String {
        let clamped = min(1, max(0, fraction))
        return "\(Int((clamped * 100).rounded()))%"
    }

    /// 时长，取最大的两级单位。输出如 "3 天 4 小时"、"5 小时 12 分钟"、"不到 1 分钟"。
    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        if days > 0 { return hours > 0 ? "\(days) 天 \(hours) 小时" : "\(days) 天" }
        if hours > 0 { return minutes > 0 ? "\(hours) 小时 \(minutes) 分钟" : "\(hours) 小时" }
        if minutes > 0 { return "\(minutes) 分钟" }
        return "不到 1 分钟"
    }

    /// 保留三位有效数字；数值到 1000 就进到下一级单位，避免出现四位数。
    private static func scaled(_ input: Double, base: Double, units: [String]) -> Quantity {
        var value = input
        var index = 0
        while value >= 999.5, index < units.count - 1 {
            value /= base
            index += 1
        }
        let text: String
        if index == 0 || value >= 99.95 {
            text = String(Int(value.rounded()))
        } else if value >= 9.995 {
            text = String(format: "%.1f", value)
        } else {
            text = String(format: "%.2f", value)
        }
        return Quantity(value: text, unit: units[index])
    }
}

import Foundation

// 动作、控件、小组件共用的说法和换算。App 也会编译这个目录，App 里已经有同类的 extension
// （DisplayText.swift），这里用独立的命名空间，免得同名成员在主程序里撞车。

/// 手机状态的说法。
enum StatusWording {
    static func connection(_ network: NetworkStatus) -> String {
        switch network.kind {
        case .wifi: "Wi-Fi"
        case .cellular: network.radioTechnology.map { "蜂窝 \($0)" } ?? "蜂窝"
        case .wired: "有线"
        case .other: "其他网络"
        case .none: "未连接"
        }
    }

    static func batteryState(_ battery: BatteryStatus) -> String {
        switch battery.state {
        case .charging: "充电中"
        case .full: "已充满"
        case .unplugged: "用电池"
        case .unknown: battery.level == nil ? "读不到" : "状态不明"
        }
    }

    static func thermal(_ level: ThermalLevel) -> String {
        switch level {
        case .nominal: "正常"
        case .fair: "偏热"
        case .serious: "很热"
        case .critical: "过热"
        }
    }

    /// 和界面上显示的百分比同样的四舍五入，0...1 之外的截掉。
    static func percent(_ fraction: Double) -> Int {
        Int((min(1, max(0, fraction)) * 100).rounded())
    }

    /// 字节/秒 → KB/s，保留一位小数。
    static func kilobytesPerSecond(_ bytesPerSecond: Double) -> Double {
        (max(0, bytesPerSecond) / 1024 * 10).rounded() / 10
    }

    /// 字节 → 十进制 GB，保留一位小数。存储用十进制，和系统设置里的口径一致。
    static func decimalGigabytes(_ bytes: UInt64) -> Double {
        (Double(bytes) / 1_000_000_000 * 10).rounded() / 10
    }
}

/// 套餐流量的说法。
///
/// `isPartial` 时本期开头有一段没记到：已用是偏少的（真实值只会更多），剩余是偏多的（真实值只会更少）。
/// 所以已用前面标「至少 / ≥」，剩余前面标「最多 / ≤」，不能让人把偏少的数当成准数。
enum PlanWording {
    /// 1 MB = 1024 × 1024 字节，和套餐的口径一致。
    static func megabytes(_ bytes: UInt64) -> Int {
        Int((Double(bytes) / 1_048_576).rounded())
    }

    /// 已用占额度的整数百分比。超额时大于 100，不截断：用户拿它比大小时要看得出超了多少。
    static func usedPercent(_ usage: PlanUsage) -> Int {
        Int((usage.usedFraction * 100).rounded())
    }

    /// 今天的数也不全：从今天中途才开始记。
    static func todayIsPartial(_ usage: PlanUsage, calendar: Calendar = .current) -> Bool {
        usage.trackedFrom > calendar.startOfDay(for: usage.updatedAt)
    }

    static func bytes(_ count: UInt64) -> String {
        Format.bytes(count).joined
    }

    /// 「11.4 GB」；不全时「至少 11.4 GB」。
    static func usedText(_ usage: PlanUsage) -> String {
        (usage.isPartial ? "至少 " : "") + bytes(usage.used)
    }

    /// 「18.6 GB」；不全时「最多 18.6 GB」；用完了就写「用完了」。
    static func remainingText(_ usage: PlanUsage) -> String {
        if usage.isOver { return "用完了" }
        return (usage.isPartial ? "最多 " : "") + bytes(usage.remaining)
    }

    static func todayText(_ usage: PlanUsage) -> String {
        (todayIsPartial(usage) ? "至少 " : "") + bytes(usage.usedToday)
    }

    /// 已用百分比的文字，如「38%」；不全时「至少 38%」。
    static func percentText(_ usage: PlanUsage) -> String {
        (usage.isPartial ? "至少 " : "") + "\(usedPercent(usage))%"
    }

    // 下面三个是放进整句话里的说法：数字不全时把「至少」「最多」说进句子，不硬插在数字前面。

    /// 「已用 11.4 GB」；不全时「至少用了 11.4 GB」。
    static func usedPhrase(_ usage: PlanUsage) -> String {
        (usage.isPartial ? "至少用了 " : "已用 ") + bytes(usage.used)
    }

    /// 「还剩 18.6 GB」；不全时「最多还剩 18.6 GB」；用完了就是「用完了」。
    static func remainingPhrase(_ usage: PlanUsage) -> String {
        if usage.isOver { return "用完了" }
        return (usage.isPartial ? "最多还剩 " : "还剩 ") + bytes(usage.remaining)
    }

    /// 「今天用了 463 MB」；今天中途才开始记时「今天至少用了 463 MB」。
    static func todayPhrase(_ usage: PlanUsage) -> String {
        (todayIsPartial(usage) ? "今天至少用了 " : "今天用了 ") + bytes(usage.usedToday)
    }
}

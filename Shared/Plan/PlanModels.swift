import Foundation

// 接口契约：套餐流量用到的数据类型。App、小组件、快捷指令、测试都依赖它。
// 设计见 docs/DESIGN.md「套餐流量」。

/// 用户的流量套餐。
struct DataPlan: Codable, Sendable, Equatable {
    /// 每期的额度，字节。界面上按 1 GB = 1024 MB 输入和显示（运营商的口径）。
    var quotaBytes: UInt64
    /// 每月几号是结算日（1...31）：新的一期从这天 0 点开始。
    /// 当月没有这一天（比如 2 月没有 30 号）就取当月最后一天。
    var billingDay: Int
}

/// 按运营商的数字校准过。只在它所属的那一期有效，到了下一期自动作废。
struct PlanCalibration: Codable, Sendable, Equatable {
    /// 校准时所在那一期的起点。
    var cycleStart: Date
    /// 用户填的「运营商显示已用」减去当时本机记的数，可正可负。
    var offsetBytes: Int64
}

/// 用户设的东西。只有 App 写它；小组件和快捷指令只读。
struct PlanSettings: Codable, Sendable, Equatable {
    var plan: DataPlan?
    var calibration: PlanCalibration?
    /// 用户给卡起的名字，键是 `CellularStatus.dataServiceID`。
    var simNames: [String: String] = [:]
}

/// 本机记的流量账。谁采样谁更新：App、小组件、快捷指令都会写它。
///
/// 两个进程同时写不会算重也不会算漏：账本里「上一次读到的计数器」和「已经记了多少」
/// 总是一起写下去的，后写的一方覆盖先写的，结果仍然自洽。
struct PlanLedger: Codable, Sendable, Equatable {
    /// 从什么时候开始记的。早于它的流量没有记录。
    var trackingSince: Date?
    /// 上一次读到的各个蜂窝接口的计数器。
    var tracks: [String: CounterTrack] = [:]
    /// 上一次读计数器时的开机时间。变了说明重启过，计数器已经清零。
    var bootDate: Date?
    /// 每天用了多少字节（收 + 发）。键是当地日期，如 "2026-12-22"。
    var daily: [String: UInt64] = [:]
    /// 最近一次更新的时间。
    var updatedAt: Date?
}

/// 这一期用了多少。界面直接用它。
struct PlanUsage: Sendable, Equatable {
    /// 额度，字节。
    var quota: UInt64
    /// 本期已用，字节。已经算上校准。
    var used: UInt64
    /// 今天已用，字节。只看本机记的，不受校准影响。
    var usedToday: UInt64
    /// 本期从这天 0 点开始。
    var cycleStart: Date
    /// 本期到这天 0 点结束，也就是下一个结算日。
    var cycleEnd: Date
    /// 含今天在内，本期还剩几天。至少为 1。
    var daysLeft: Int
    /// 本期里从什么时候才开始有记录。等于 `cycleStart` 说明整期都记到了。
    var trackedFrom: Date
    /// 本期是否按运营商的数字校准过。
    var isCalibrated: Bool
    /// 这份数字是什么时候记的。
    var updatedAt: Date

    var remaining: UInt64 { quota > used ? quota - used : 0 }
    var isOver: Bool { used >= quota }
    /// 已用占额度的比例。超额时大于 1；额度为 0 时为 0。
    var usedFraction: Double { quota > 0 ? Double(used) / Double(quota) : 0 }
    /// 剩下的流量平摊到剩下的每一天，每天能用多少。
    var dailyAllowance: UInt64 { remaining / UInt64(max(1, daysLeft)) }
    /// 本期前面有一段没记到（刚装上或刚设置），又没校准过：这时「已用」是偏少的。
    var isPartial: Bool { !isCalibrated && trackedFrom > cycleStart }
}

extension PlanUsage {
    /// 预览、小组件占位用的假数据：30 GB 的套餐，用了 11.4 GB，还剩 9 天。
    static let preview: PlanUsage = {
        let now = SystemSnapshot.preview.date
        let day: TimeInterval = 86_400
        return PlanUsage(
            quota: 30 * 1024 * 1024 * 1024,
            used: 12_240_000_000,
            usedToday: 486_000_000,
            cycleStart: now.addingTimeInterval(-21 * day),
            cycleEnd: now.addingTimeInterval(9 * day),
            daysLeft: 9,
            trackedFrom: now.addingTimeInterval(-21 * day),
            isCalibrated: false,
            updatedAt: now
        )
    }()
}

import Foundation

/// 套餐流量的计算，全部是纯函数。规则见 docs/DESIGN.md「套餐流量」。
///
/// 占位实现：签名是定下来的（界面和小组件已经在调用），算法还没写——
/// 现在 `usage` 永远返回「用了 38%」，`advance` 不记账。
enum PlanMath {
    /// `date` 所在的那一期：从结算日 0 点到下一个结算日 0 点。
    static func cycle(containing date: Date, billingDay: Int, calendar: Calendar = .current) -> DateInterval {
        let start = calendar.dateInterval(of: .month, for: date)?.start ?? date
        let end = calendar.date(byAdding: .month, value: 1, to: start) ?? date
        return DateInterval(start: start, end: end)
    }

    /// 账本里每天那一格的键，当地日期，如 "2026-12-22"。
    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 用这一次读到的计数器推进账本：算出和上一次之间的增量，记到 `now` 所在的那一天。
    static func advance(
        _ ledger: PlanLedger,
        readings: [InterfaceCounter],
        bootDate: Date?,
        now: Date,
        calendar: Calendar = .current
    ) -> PlanLedger {
        ledger
    }

    /// 本期用量。
    static func usage(
        plan: DataPlan,
        calibration: PlanCalibration?,
        ledger: PlanLedger,
        now: Date,
        calendar: Calendar = .current
    ) -> PlanUsage {
        let cycle = cycle(containing: now, billingDay: plan.billingDay, calendar: calendar)
        return PlanUsage(
            quota: plan.quotaBytes,
            used: plan.quotaBytes / 100 * 38,
            usedToday: plan.quotaBytes / 100,
            cycleStart: cycle.start,
            cycleEnd: cycle.end,
            daysLeft: max(1, Int(cycle.end.timeIntervalSince(now) / 86_400) + 1),
            trackedFrom: cycle.start,
            isCalibrated: calibration != nil,
            updatedAt: now
        )
    }

    /// 用户说「运营商显示本期已用这么多」：算出要存下来的校准值。
    static func calibration(
        reportedUsed: UInt64,
        plan: DataPlan,
        ledger: PlanLedger,
        now: Date,
        calendar: Calendar = .current
    ) -> PlanCalibration {
        let cycle = cycle(containing: now, billingDay: plan.billingDay, calendar: calendar)
        return PlanCalibration(cycleStart: cycle.start, offsetBytes: 0)
    }
}

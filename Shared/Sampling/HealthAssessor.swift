import Foundation

/// 把一份快照变成「怎样？」的答案。纯函数，规则见 docs/DESIGN.md「结论规则」一节。
enum HealthAssessor {
    /// 可用存储低于它（十进制 2 GB）就算快满了，不管占比。
    static let criticalStorageBytes: UInt64 = 2_000_000_000

    /// 同级说法的先后。
    private static let subjectOrder: [Remark.Subject] = [.network, .battery, .thermal, .storage, .memory, .cpu]

    static func assess(_ snapshot: SystemSnapshot) -> Verdict {
        assess(snapshot, plan: nil)
    }

    /// 带上本期套餐用量一起判断。`plan` 为 nil 表示没设置套餐。
    static func assess(_ snapshot: SystemSnapshot, plan: PlanUsage?) -> Verdict {
        var remarks: [Remark] = []
        if let remark = networkRemark(snapshot.network) { remarks.append(remark) }
        if let remark = batteryRemark(snapshot.battery) { remarks.append(remark) }
        if let remark = thermalRemark(snapshot.device.thermal) { remarks.append(remark) }
        if let remark = storageRemark(snapshot.storage) { remarks.append(remark) }

        remarks.sort { lhs, rhs in
            if lhs.level != rhs.level { return lhs.level > rhs.level }
            return order(of: lhs.subject) < order(of: rhs.subject)
        }

        let level = remarks.map(\.level).max() ?? .good
        return Verdict(level: level, headline: headline(for: level), remarks: remarks)
    }

    static func headline(for level: VerdictLevel) -> String {
        switch level {
        case .good: "挺好"
        case .attention: "还行"
        case .warning: "不太好"
        }
    }

    private static func order(of subject: Remark.Subject) -> Int {
        subjectOrder.firstIndex(of: subject) ?? subjectOrder.count
    }

    private static func networkRemark(_ network: NetworkStatus) -> Remark? {
        guard network.kind == .none else { return nil }
        return Remark(subject: .network, level: .warning, text: "没有网络")
    }

    /// 按界面上显示的整数百分比判断（和 Format.percent 一样四舍五入），免得说「电量只剩 20%」却又在提醒低于 20%。
    private static func batteryRemark(_ battery: BatteryStatus) -> Remark? {
        guard let level = battery.level, battery.state != .charging, battery.state != .full else { return nil }
        let percent = Int((min(1, max(0, level)) * 100).rounded())
        let text = "电量只剩 \(percent)%"
        if percent < 10 { return Remark(subject: .battery, level: .warning, text: text) }
        if percent < 20 { return Remark(subject: .battery, level: .attention, text: text) }
        return nil
    }

    private static func thermalRemark(_ thermal: ThermalLevel) -> Remark? {
        switch thermal {
        case .critical: Remark(subject: .thermal, level: .warning, text: "机身过热")
        case .serious: Remark(subject: .thermal, level: .attention, text: "机身有点烫")
        case .nominal, .fair: nil
        }
    }

    /// 总量为 0 说明没读到，不下结论。
    private static func storageRemark(_ storage: StorageStatus) -> Remark? {
        guard storage.total > 0 else { return nil }
        let available = min(storage.available, storage.total)
        let fraction = Double(available) / Double(storage.total)
        if available < criticalStorageBytes || fraction < 0.03 {
            return Remark(subject: .storage, level: .warning, text: "存储快满了")
        }
        if fraction < 0.10 {
            return Remark(subject: .storage, level: .attention, text: "存储空间不多了")
        }
        return nil
    }
}

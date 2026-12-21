import Foundation

// 界面上的说法集中在这里，免得同一个状态在不同地方叫法不一。

extension Verdict {
    /// 结论词后面断行：「挺好，」一行，后半句另起一行。
    var displaySentence: String {
        let text = sentence
        guard let comma = text.firstIndex(of: "，") else { return text }
        let next = text.index(after: comma)
        return String(text[..<next]) + "\n" + String(text[next...])
    }
}

extension NetworkStatus {
    /// 「Wi-Fi」「蜂窝 5G」「未连接」。
    var kindName: String {
        switch kind {
        case .wifi: "Wi-Fi"
        case .cellular: radioTechnology.map { "蜂窝 \($0)" } ?? "蜂窝"
        case .wired: "有线"
        case .other: "其他网络"
        case .none: "未连接"
        }
    }
}

extension BatteryStatus {
    var stateWord: String {
        let base: String
        switch state {
        case .charging: base = "充电中"
        case .full: base = "已充满"
        case .unplugged: base = "用电池"
        case .unknown: base = level == nil ? "读不到" : "状态不明"
        }
        guard isLowPowerMode else { return base }
        return base == "用电池" ? "低电量模式" : "\(base)，低电量模式"
    }
}

extension ThermalLevel {
    var word: String {
        switch self {
        case .nominal: "正常"
        case .fair: "偏热"
        case .serious: "很热"
        case .critical: "过热"
        }
    }
}

extension Bool {
    /// 开关类状态的说法。
    var onOffWord: String { self ? "开着" : "没开" }
}

extension Format {
    /// 去掉小数末尾的 0：「8.00」→「8」，「5.10」→「5.1」。用在「5.1 / 8 GB」这种并列的地方。
    static func trimmed(_ value: String) -> String {
        guard value.contains(".") else { return value }
        var text = value
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    /// 「8 GB」：整数量（比如内存总量）不写成「8.00 GB」。
    static func trimmedJoined(_ quantity: Quantity) -> String {
        "\(trimmed(quantity.value)) \(quantity.unit)"
    }

    /// 「5.1 / 8 GB」；单位不同时写成「900 MB / 8 GB」。
    static func usedOfTotal(_ used: UInt64, _ total: UInt64, base: ByteBase) -> String {
        let u = bytes(used, base: base)
        let t = bytes(total, base: base)
        if u.unit == t.unit {
            return "\(trimmed(u.value)) / \(trimmed(t.value)) \(t.unit)"
        }
        return "\(trimmed(u.value)) \(u.unit) / \(trimmed(t.value)) \(t.unit)"
    }

    /// 曲线刻度：取不小于峰值的「好看」的数（1、2、5 系列），并给出标签。
    /// 不用 `rate(_:)`：它会把 1000 KB/s 写成「0.98 MB/s」，刻度要整数。
    static func chartScale(for peak: Double) -> (value: Double, label: String) {
        let units = ["B/s", "KB/s", "MB/s", "GB/s"]
        var value = max(peak, 1)
        var index = 0
        while value > 500, index < units.count - 1 {
            value /= 1024
            index += 1
        }
        let steps: [Double] = [1, 2, 5, 10, 20, 50, 100, 200, 500]
        var nice = steps.first { $0 >= value } ?? 500
        // 比 500 还大只能是最后一级单位，直接用原值取整。
        if value > 500 { nice = value.rounded(.up) }
        return (nice * pow(1024, Double(index)), "\(Int(nice)) \(units[index])")
    }
}

extension FiveGMode {
    /// 连接那一行用的短说法。
    var word: String {
        switch self {
        case .standalone: "独立组网"
        case .nonStandalone: "非独立组网"
        }
    }

    /// 明细里用的完整说法，带上大家常说的缩写。
    var detailWord: String {
        switch self {
        case .standalone: "独立组网（SA）"
        case .nonStandalone: "非独立组网（NSA）"
        }
    }
}

extension CellularStatus {
    /// 上网用的这张卡叫什么：用户起的名字，没起就叫「卡 2」。单卡时为 nil，不必提。
    func dataCardName(names: [String: String]) -> String? {
        guard serviceCount > 1, let index = dataServiceIndex else { return nil }
        if let id = dataServiceID, let name = names[id], !name.isEmpty { return name }
        return "卡 \(index)"
    }
}

extension NetworkStatus {
    /// 蜂窝时才有的细节，只在读得到时给。
    var fiveGMode: FiveGMode? { kind == .cellular ? cellular?.fiveGMode : nil }

    func dataCardName(names: [String: String]) -> String? {
        guard kind == .cellular else { return nil }
        return cellular?.dataCardName(names: names)
    }

    /// 明细里的写法：起了名字时带上编号，「工作卡（卡 2）」。
    func dataCardDetail(names: [String: String]) -> String? {
        guard let name = dataCardName(names: names), let index = cellular?.dataServiceIndex else { return nil }
        let plain = "卡 \(index)"
        return name == plain ? plain : "\(name)（\(plain)）"
    }
}

extension Format {
    static let bytesPerGB: Double = 1024 * 1024 * 1024

    /// 套餐用的 GB 数，最多两位小数：「30」「2.5」。用来回填输入框。
    static func gigabytesInput(_ bytes: UInt64) -> String {
        trimmed(String(format: "%.2f", Double(bytes) / bytesPerGB))
    }

    /// 「12月10日」。不跟系统语言走：界面只有中文。
    static func monthDay(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)月\(parts.day ?? 0)日"
    }
}

extension PlanUsage {
    /// 本期最后一天。`cycleEnd` 是下一期的 0 点，往前退一秒就落在最后一天。
    var lastDay: Date { cycleEnd.addingTimeInterval(-1) }

    /// 超出额度多少。
    var overage: UInt64 { used > quota ? used - quota : 0 }

    /// 主界面「流量」一行的状态词。
    var statusWord: String {
        if isOver {
            return overage > 0 ? "超出 \(Format.bytes(overage).joined)" : "用完了"
        }
        let left = Format.bytes(remaining).joined
        // 前面有一段没记到：已用偏少，剩的只会更少。
        return isPartial ? "没记全，剩不到 \(left)" : "剩 \(left)"
    }
}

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

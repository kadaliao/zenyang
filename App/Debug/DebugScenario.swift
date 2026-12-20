#if DEBUG
import Foundation

/// 调试用的固定场景，方便在模拟器上截异常状态的图。
/// 用法：启动参数加 `-scenario <名字>`，比如
/// `xcrun simctl launch zenyang com.kadaliao.zenyang -scenario lowBattery`。
enum DebugScenario: String, CaseIterable {
    case noNetwork
    case lowBattery
    case hot
    case storageFull
    case unreadable
    /// 蜂窝 5G，开着 VPN 和低数据模式。
    case cellular

    /// 启动参数 `-scenario x` 会被 UserDefaults 的参数域收进来。
    static var current: DebugScenario? {
        UserDefaults.standard.string(forKey: "scenario").flatMap(DebugScenario.init(rawValue:))
    }

    var sampler: any SystemSampling { ScenarioSampler(scenario: self) }

    /// 场景对应的结论直接写死，不依赖 HealthAssessor 当时实现到哪一步。
    var verdict: Verdict {
        switch self {
        case .noNetwork:
            Verdict(level: .warning, headline: "不太好", remarks: [
                Remark(subject: .network, level: .warning, text: "没有网络"),
            ])
        case .lowBattery:
            Verdict(level: .warning, headline: "不太好", remarks: [
                Remark(subject: .battery, level: .warning, text: "电量只剩 8%"),
            ])
        case .hot:
            Verdict(level: .attention, headline: "还行", remarks: [
                Remark(subject: .thermal, level: .attention, text: "机身有点烫"),
            ])
        case .storageFull:
            Verdict(level: .warning, headline: "不太好", remarks: [
                Remark(subject: .storage, level: .warning, text: "存储快满了"),
            ])
        case .unreadable, .cellular:
            Verdict(level: .good, headline: "挺好", remarks: [])
        }
    }

    fileprivate func apply(to snapshot: inout SystemSnapshot) {
        switch self {
        case .noNetwork:
            snapshot.network = NetworkStatus(
                kind: .none, radioTechnology: nil, ipv4Address: nil, ipv6Address: nil,
                isExpensive: false, isConstrained: false, isVPNActive: false
            )
            snapshot.traffic.rate = .zero
            snapshot.traffic.deltaSinceLastSample = .zero
        case .lowBattery:
            snapshot.battery = BatteryStatus(level: 0.08, state: .unplugged, isLowPowerMode: false)
        case .hot:
            snapshot.device.thermal = .serious
        case .storageFull:
            snapshot.storage = StorageStatus(total: 256_000_000_000, available: 2_560_000_000)
        case .unreadable:
            snapshot.battery = BatteryStatus(level: nil, state: .unknown, isLowPowerMode: false)
            snapshot.cpu = CPUStatus(usage: nil, perCoreUsage: [], coreCount: 6)
        case .cellular:
            snapshot.network = NetworkStatus(
                kind: .cellular, radioTechnology: "5G", ipv4Address: "10.142.18.7",
                ipv6Address: "2409:8a55:3c1:9e20:4d1b:7a2f:1c08:9b3e",
                isExpensive: true, isConstrained: true, isVPNActive: true
            )
            snapshot.battery = BatteryStatus(level: 0.46, state: .unplugged, isLowPowerMode: true)
        }
    }
}

private struct ScenarioSampler: SystemSampling {
    let scenario: DebugScenario

    func sample() -> SystemSnapshot {
        var snapshot = PreviewSampler().sample()
        snapshot.device.bootDate = snapshot.date.addingTimeInterval(-273_600)
        scenario.apply(to: &snapshot)
        return snapshot
    }
}
#endif

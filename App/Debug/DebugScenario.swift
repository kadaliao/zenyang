#if DEBUG
import Foundation
import os

/// 调试用的固定场景，方便在模拟器上截异常状态的图。
/// 用法：启动参数加 `-scenario <名字>`，比如
/// `xcrun simctl launch zenyang com.kadaliao.zenyang -scenario lowBattery`。
enum DebugScenario: String, CaseIterable {
    case noNetwork
    case lowBattery
    case hot
    case storageFull
    case unreadable
    /// 蜂窝 5G 独立组网，双卡、上网用的是卡 2，开着 VPN 和低数据模式。
    case cellular
    /// 设了 30 GB 的套餐，用了 38%。
    case planFresh
    /// 用了 93%。
    case planLow
    /// 用完了，还超了一点。
    case planOver
    /// 本期过了一半才开始记，没校准。
    case planPartial
    /// 按运营商的数字校准过。
    case planCalibrated
    /// 没设置套餐。
    case noPlan

    /// 启动参数 `-scenario x` 会被 UserDefaults 的参数域收进来。
    static var current: DebugScenario? {
        UserDefaults.standard.string(forKey: "scenario").flatMap(DebugScenario.init(rawValue:))
    }

    var sampler: any SystemSampling { ScenarioSampler(scenario: self) }

    /// 场景里的套餐是假的，放在内存里：在套餐页里改设置能看到效果，但不碰真的存储。
    var planSource: any PlanSource {
        let thirtyGB: UInt64 = 30 * 1024 * 1024 * 1024
        let plan = DataPlan(quotaBytes: thirtyGB, billingDay: 10)
        switch self {
        case .noPlan, .noNetwork, .lowBattery, .hot, .storageFull, .unreadable:
            return ScenarioPlanSource(plan: nil, usedFraction: 0.38)
        case .planFresh, .cellular:
            return ScenarioPlanSource(plan: plan, usedFraction: 0.38)
        case .planLow:
            return ScenarioPlanSource(plan: plan, usedFraction: 0.93)
        case .planOver:
            return ScenarioPlanSource(plan: plan, usedFraction: 1.04)
        case .planPartial:
            return ScenarioPlanSource(plan: plan, usedFraction: 0.21, trackedDays: 4)
        case .planCalibrated:
            return ScenarioPlanSource(plan: plan, usedFraction: 0.38, calibratedUsed: thirtyGB / 100 * 45)
        }
    }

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
        case .planLow:
            Verdict(level: .attention, headline: "还行", remarks: [
                Remark(subject: .dataPlan, level: .attention, text: "流量只剩 7%"),
            ])
        case .planOver:
            Verdict(level: .warning, headline: "不太好", remarks: [
                Remark(subject: .dataPlan, level: .warning, text: "流量用完了"),
            ])
        case .unreadable, .cellular, .planFresh, .planPartial, .planCalibrated, .noPlan:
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
                isExpensive: true, isConstrained: true, isVPNActive: true,
                cellular: CellularStatus(
                    fiveGMode: .standalone, serviceCount: 2,
                    dataServiceIndex: 2, dataServiceID: "0000000100000002"
                )
            )
            snapshot.battery = BatteryStatus(level: 0.46, state: .unplugged, isLowPowerMode: true)
        case .planFresh, .planLow, .planOver, .planPartial, .planCalibrated, .noPlan:
            snapshot.network = NetworkStatus(
                kind: .cellular, radioTechnology: "4G", ipv4Address: "10.37.204.91",
                ipv6Address: nil, isExpensive: true, isConstrained: false, isVPNActive: false,
                cellular: CellularStatus(fiveGMode: nil, serviceCount: 1, dataServiceIndex: nil, dataServiceID: nil)
            )
            snapshot.battery = BatteryStatus(level: 0.67, state: .unplugged, isLowPowerMode: false)
        }
    }
}

/// 内存里的假套餐。已用按额度的比例给，改了额度比例不变；校准后已用就是填的那个数。
private final class ScenarioPlanSource: PlanSource {
    private struct State: Sendable {
        var settings: PlanSettings
        var calibratedUsed: UInt64?
    }

    private let state: OSAllocatedUnfairLock<State>
    private let usedFraction: Double
    /// 本期最近几天才开始记。nil 表示整期都记到了。
    private let trackedDays: Int?

    init(plan: DataPlan?, usedFraction: Double, trackedDays: Int? = nil, calibratedUsed: UInt64? = nil) {
        var settings = PlanSettings(plan: plan)
        if let plan, calibratedUsed != nil {
            let cycle = PlanMath.cycle(containing: Date(), billingDay: plan.billingDay)
            settings.calibration = PlanCalibration(cycleStart: cycle.start, offsetBytes: 0)
        }
        state = OSAllocatedUnfairLock(initialState: State(settings: settings, calibratedUsed: calibratedUsed))
        self.usedFraction = usedFraction
        self.trackedDays = trackedDays
    }

    func refresh() -> PlanUsage? { currentUsage() }

    func currentUsage() -> PlanUsage? {
        let current = state.withLock { $0 }
        guard let plan = current.settings.plan else { return nil }
        let now = Date()
        let calendar = Calendar.current
        let cycle = PlanMath.cycle(containing: now, billingDay: plan.billingDay)
        let today = calendar.startOfDay(for: now)
        let daysLeft = max(1, calendar.dateComponents([.day], from: today, to: cycle.end).day ?? 1)
        var trackedFrom = cycle.start
        if let trackedDays, let since = calendar.date(byAdding: .day, value: -(trackedDays - 1), to: today) {
            trackedFrom = max(cycle.start, since)
        }
        let isCalibrated = current.settings.calibration != nil
        let used = isCalibrated
            ? (current.calibratedUsed ?? 0)
            : UInt64(Double(plan.quotaBytes) * usedFraction)
        return PlanUsage(
            quota: plan.quotaBytes,
            used: used,
            usedToday: 486_000_000,
            cycleStart: cycle.start,
            cycleEnd: cycle.end,
            daysLeft: daysLeft,
            trackedFrom: trackedFrom,
            isCalibrated: isCalibrated,
            updatedAt: now
        )
    }

    var settings: PlanSettings { state.withLock { $0.settings } }

    func setPlan(_ plan: DataPlan?) {
        state.withLock {
            $0.settings.plan = plan
            if plan == nil {
                $0.settings.calibration = nil
                $0.calibratedUsed = nil
            }
        }
    }

    func calibrate(reportedUsed: UInt64) {
        state.withLock {
            guard let plan = $0.settings.plan else { return }
            let cycle = PlanMath.cycle(containing: Date(), billingDay: plan.billingDay)
            $0.settings.calibration = PlanCalibration(cycleStart: cycle.start, offsetBytes: 0)
            $0.calibratedUsed = reportedUsed
        }
    }

    func clearCalibration() {
        state.withLock {
            $0.settings.calibration = nil
            $0.calibratedUsed = nil
        }
    }

    func setSIMName(_ name: String?, for serviceID: String) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        state.withLock { $0.settings.simNames[serviceID] = trimmed.isEmpty ? nil : trimmed }
    }
}

/// 假的出口，地址用文档专用网段。没有网络的场景里全都连不上。
struct ScenarioExitChecker: ExitChecking {
    let scenario: DebugScenario

    func check(_ route: ExitRoute) async -> ExitResult {
        if scenario == .noNetwork { return .failed(at: .now) }
        let reading = switch route {
        case .claude: ExitReading(ip: "203.0.113.24", countryCode: "US", region: "加利福尼亚州", city: "圣何塞", network: "Example Hosting", checkedAt: .now)
        case .abroad: ExitReading(ip: "2001:db8:85a3:8d3:1319:8a2e:370:7348", countryCode: "JP", region: "东京都", city: "东京", network: "Example Transit", checkedAt: .now)
        case .domestic: ExitReading(ip: "198.51.100.7", countryCode: "CN", region: "北京", city: "北京", network: "电信", checkedAt: .now)
        }
        return .found(reading)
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

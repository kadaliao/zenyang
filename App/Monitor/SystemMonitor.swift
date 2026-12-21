import Foundation
import Observation
import WidgetKit

/// 主界面的数据源：前台时每秒采一次样，攒下最近一分钟的网速。
@MainActor
@Observable
final class SystemMonitor {
    /// 曲线要画满 60 秒，再多留一个点：曲线平移时最左边那一段还要有东西可画。
    static let historyCapacity = 61

    private(set) var snapshot: SystemSnapshot
    private(set) var verdict: Verdict
    /// 最近的网速，旧的在前。最多 `historyCapacity` 个。
    private(set) var history: [NetworkRate] = []
    /// 最新一个点进入 `history` 的时刻（单调时钟秒数），曲线据此算平移进度。
    private(set) var lastPlotTime: TimeInterval = 0
    /// 本次打开以来收发的字节数。
    private(set) var sessionTraffic: ByteCounts = .zero
    /// 已经采过不止一次：此时 CPU 占用仍是 nil，说明真的读不到，而不是还没算出来。
    private(set) var hasBaseline = false
    /// 本期套餐用量。没设置套餐时为 nil。
    private(set) var planUsage: PlanUsage?
    /// 套餐设置，套餐页和卡的名字用。
    private(set) var planSettings: PlanSettings

    /// 套餐用量多久记一次账。要读写文件，不必跟着每秒的采样走。
    static let planRefreshInterval: Duration = .seconds(5)

    @ObservationIgnored private let sampler: any SystemSampling
    @ObservationIgnored private let planSource: any PlanSource
    @ObservationIgnored private let assess: @Sendable (SystemSnapshot, PlanUsage?) -> Verdict
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var planTask: Task<Void, Never>?
    /// 每改一次设置加一。定时记账的结果回来时如果代数变了，说明期间改过设置，那份结果作废，
    /// 免得旧的用量盖掉刚改完的。
    @ObservationIgnored private var planGeneration = 0
    /// 从后台回来时，上一次采样已经是很久以前，第一次的差值是整段后台时间的平均，不能画进曲线。
    @ObservationIgnored private var needsPriming = false

    init(
        sampler: any SystemSampling = LiveSystemSampler(),
        planSource: any PlanSource = PlanTracker.shared,
        assess: @escaping @Sendable (SystemSnapshot, PlanUsage?) -> Verdict = HealthAssessor.assess(_:plan:)
    ) {
        self.sampler = sampler
        self.planSource = planSource
        self.assess = assess
        // 打开时先按账本现有的内容算一次（只读两个小文件），免得「流量」一行先闪一下「设置套餐」。
        // 真正记账（读计数器、写文件）放到 start() 之后的后台任务里。
        let usage = planSource.currentUsage()
        planUsage = usage
        planSettings = planSource.settings
        let first = sampler.sample()
        snapshot = first
        verdict = assess(first, usage)
    }

    func start() {
        guard task == nil else { return }
        let priming = needsPriming
        needsPriming = false
        task = Task { [weak self] in
            await self?.run(priming: priming)
        }
        planTask = Task { [weak self] in
            await self?.runPlan()
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        planTask?.cancel()
        planTask = nil
        needsPriming = true
    }

    /// 记一笔账，更新用量和结论。退到后台前也调一次，让小组件读到最新的账。
    func refreshPlan() async {
        let generation = planGeneration
        let source = planSource
        let result = await Task.detached(priority: .utility) { (source.refresh(), source.settings) }.value
        guard generation == planGeneration else { return }
        applyPlan(usage: result.0, settings: result.1)
    }

    /// 改套餐设置：改完马上重算一次，再让小组件和控制中心的控件跟上。
    func changePlan(_ change: @escaping @Sendable (any PlanSource) -> Void) async {
        planGeneration += 1
        let source = planSource
        let result = await Task.detached(priority: .userInitiated) {
            change(source)
            return (source.refresh(), source.settings)
        }.value
        applyPlan(usage: result.0, settings: result.1)
        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
    }

    private func applyPlan(usage: PlanUsage?, settings: PlanSettings) {
        if planUsage != usage { planUsage = usage }
        if planSettings != settings { planSettings = settings }
        verdict = assess(snapshot, usage)
    }

    private func runPlan() async {
        while !Task.isCancelled {
            await refreshPlan()
            do { try await Task.sleep(for: Self.planRefreshInterval) } catch { return }
        }
    }

    private func run(priming: Bool) async {
        if priming {
            let primer = await takeSample()
            guard !Task.isCancelled else { return }
            // 后台期间的流量也算「本次打开以来」，但速率不展示、不入曲线。
            if let delta = primer.traffic.deltaSinceLastSample {
                sessionTraffic = sessionTraffic + delta
            }
            history.removeAll()
        }

        // 第一次有效读数不必等满 1 秒：隔一小会儿就能算出速率，打开即见数字。
        let clock = ContinuousClock()
        var next = clock.now.advanced(by: .milliseconds(300))
        while !Task.isCancelled {
            do { try await Task.sleep(until: next, clock: clock) } catch { return }
            let snapshot = await takeSample()
            guard !Task.isCancelled else { return }
            ingest(snapshot)
            next = next.advanced(by: .seconds(1))
            // 被系统挂起过（比如锁屏一瞬）就别连补好几次。
            if next < clock.now { next = clock.now.advanced(by: .seconds(1)) }
        }
    }

    /// 采样放到主线程之外：真采样器要调好几个系统接口，别让界面跟着卡。
    private func takeSample() async -> SystemSnapshot {
        let sampler = self.sampler
        return await Task.detached(priority: .userInitiated) { sampler.sample() }.value
    }

    private func ingest(_ new: SystemSnapshot) {
        snapshot = new
        verdict = assess(new, planUsage)
        hasBaseline = true
        if let delta = new.traffic.deltaSinceLastSample {
            sessionTraffic = sessionTraffic + delta
        }
        if let rate = new.traffic.rate {
            history.append(rate)
            if history.count > Self.historyCapacity {
                history.removeFirst(history.count - Self.historyCapacity)
            }
            lastPlotTime = ProcessInfo.processInfo.systemUptime
        }
    }
}

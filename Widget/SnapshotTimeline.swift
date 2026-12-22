import AppIntents
import SwiftUI
import WidgetKit

/// 小组件的一条记录：某一刻测得的快照、本期套餐用量，加上据此得出的结论。
struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: SystemSnapshot
    /// 本期套餐用量。没设置套餐时为 nil。
    let plan: PlanUsage?
    let verdict: Verdict

    /// 现场测一秒，得到带网速的读数；顺带记一笔流量账。
    static func measureNow() async -> SnapshotEntry {
        // 每次新建采样器：几个小组件可能同时刷新，共用一个采样器时
        // 两边的 sample() 会交错，其中一边的间隔会短到几毫秒，网速和 CPU 都失真。
        let snapshot = await LiveSystemSampler().measure(over: .seconds(1))
        // 小组件刷新是系统定期给的、少有的后台运行机会，借它记账，账才记得勤。
        let plan = PlanTracker.shared.refresh()
        LatestSpeed.record(snapshot)
        return SnapshotEntry(
            date: .now, snapshot: snapshot, plan: plan,
            verdict: HealthAssessor.assess(snapshot, plan: plan)
        )
    }

    /// 占位、小组件库预览用的固定数据，不碰系统接口和存储。
    static let preview = SnapshotEntry(
        date: SystemSnapshot.preview.date,
        snapshot: .preview,
        plan: .preview,
        verdict: Verdict(level: .good, headline: "挺好", remarks: [])
    )
}

/// 三个小组件共用的时间线：每次刷新现场测一秒、记一笔账，只给一条记录，过 `interval` 再要。
struct SnapshotProvider: TimelineProvider {
    /// 希望多久刷新一次。只是申请：系统按每天 40～70 次的额度放行，5 分钟是文档建议的下限。
    var interval: TimeInterval = 15 * 60

    func placeholder(in context: Context) -> SnapshotEntry { .preview }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (SnapshotEntry) -> Void) {
        if context.isPreview {
            completion(.preview)
            return
        }
        Task { completion(await SnapshotEntry.measureNow()) }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<SnapshotEntry>) -> Void) {
        Task {
            let entry = await SnapshotEntry.measureNow()
            completion(Timeline(entries: [entry], policy: .after(entry.date.addingTimeInterval(interval))))
        }
    }
}

/// 小组件上的刷新按钮。perform 什么都不用做：交互式小组件的按钮执行完，
/// 系统会自动重新拿时间线，也就是重测一次。
struct RefreshIntent: AppIntent {
    static let title: LocalizedStringResource = "重新测量"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        .result()
    }
}

// MARK: - 预览数据

extension SnapshotEntry {
    /// 出问题时的样子：没有网络、电量低、存储快满，用来在预览里检查上色。
    /// 结论是手写的而不是现算的：预览要的是固定的画面，不该跟着规则的调整而变。
    static let previewTrouble: SnapshotEntry = {
        var snapshot = SystemSnapshot.preview
        snapshot.network.kind = .none
        snapshot.network.ipv4Address = nil
        snapshot.network.ipv6Address = nil
        snapshot.traffic.rate = .zero
        snapshot.battery = BatteryStatus(level: 0.08, state: .unplugged, isLowPowerMode: true)
        snapshot.storage.available = 1_500_000_000
        snapshot.cpu.usage = 1
        return SnapshotEntry(
            date: snapshot.date,
            snapshot: snapshot,
            plan: .preview,
            verdict: Verdict(level: .warning, headline: "不太好", remarks: [
                Remark(subject: .network, level: .warning, text: "没有网络"),
                Remark(subject: .battery, level: .warning, text: "电量只剩 8%"),
                Remark(subject: .storage, level: .warning, text: "存储快满了"),
            ])
        )
    }()

    /// 最长的读数和需要留意的状态，用来检查会不会截断。
    static let previewLongest: SnapshotEntry = {
        var snapshot = SystemSnapshot.preview
        snapshot.network.kind = .cellular
        snapshot.network.radioTechnology = "5G"
        snapshot.traffic.rate = NetworkRate(download: 0.98 * 1024 * 1024, upload: 999 * 1024)
        snapshot.battery = BatteryStatus(level: 0.15, state: .unplugged, isLowPowerMode: false)
        snapshot.cpu.usage = nil
        snapshot.storage.available = 20_000_000_000
        return SnapshotEntry(
            date: snapshot.date,
            snapshot: snapshot,
            plan: .preview,
            verdict: Verdict(level: .attention, headline: "还行", remarks: [
                Remark(subject: .battery, level: .attention, text: "电量只剩 15%"),
                Remark(subject: .storage, level: .attention, text: "存储空间不多了"),
            ])
        )
    }()
}

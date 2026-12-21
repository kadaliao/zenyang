import AppIntents
import SwiftUI
import WidgetKit

// 控制中心控件（iOS 18 起）。和小组件一样，显示的是某一刻的读数，不会自己跳：
// 控件只在系统来取值时更新（按完之后、或有人调了 ControlCenter.reloadControls）。

// MARK: - 网速

/// 「网速」控件：显示最近一次测得的下行速度，点一下重测。
@available(iOS 18.0, *)
struct NetSpeedControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: ControlKind.netSpeed, provider: NetSpeedControlProvider()) { reading in
            ControlWidgetButton(action: MeasureSpeedIntent()) {
                Label {
                    Text("网速")
                    Text(reading.map { "↓ \(Format.rate($0.download).joined)" } ?? "点一下测")
                } icon: {
                    Image(systemName: "arrow.down.circle")
                }
            } actionLabel: { isActive in
                if isActive {
                    Text("正在测")
                }
            }
        }
        .displayName("网速")
        .description("显示最近一次测得的下载速度，点一下重测。")
    }
}

/// 网速控件的值：共享容器里最近一次的读数。
///
/// 太旧（超过一刻钟，比小组件的刷新间隔还久）就现场测一秒再显示，免得一直挂着几小时前的数。
/// 读数是 nil 只在拿不到共享容器、现场测又没测出网速时出现。
@available(iOS 18.0, *)
struct NetSpeedControlProvider: ControlValueProvider {
    private static let freshness: TimeInterval = 15 * 60

    var previewValue: LatestSpeed? { .preview }

    func currentValue() async throws -> LatestSpeed? {
        if let stored = LatestSpeed.load(), Date.now.timeIntervalSince(stored.measuredAt) < Self.freshness {
            return stored
        }
        let snapshot = await LiveSystemSampler().measure(over: .seconds(1))
        // 正在给控件取值，不用再让它重新取一次。
        LatestSpeed.record(snapshot, reloadControl: false)
        return snapshot.traffic.rate.map {
            LatestSpeed(download: $0.download, upload: $0.upload, measuredAt: snapshot.date)
        } ?? LatestSpeed.load()
    }
}

// MARK: - 本期流量

/// 「本期流量」控件：显示剩余流量，点一下打开 App。
@available(iOS 18.0, *)
struct DataPlanControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: ControlKind.dataPlan, provider: DataPlanControlProvider()) { usage in
            ControlWidgetButton(action: OpenZenyangIntent(target: .dataPlan)) {
                Label {
                    Text("本期流量")
                    Text(Self.valueText(usage))
                } icon: {
                    Image(systemName: "cellularbars")
                }
            }
        }
        .displayName("本期流量")
        .description("显示这一期的套餐流量还剩多少，点一下打开「怎样」。")
    }

    /// 「剩 18.6 GB」；记录不全时「最多剩 18.6 GB」；「用完了」；「未设置」。
    private static func valueText(_ usage: PlanUsage?) -> String {
        guard let usage else { return "未设置" }
        if usage.isOver { return "用完了" }
        return (usage.isPartial ? "最多剩 " : "剩 ") + Format.bytes(usage.remaining).joined
    }
}

/// 流量控件的值：顺带记一笔账再算。控件很少被取值，读写一次文件不算贵。
@available(iOS 18.0, *)
struct DataPlanControlProvider: ControlValueProvider {
    var previewValue: PlanUsage? { .preview }

    func currentValue() async throws -> PlanUsage? {
        PlanTracker.shared.refresh()
    }
}

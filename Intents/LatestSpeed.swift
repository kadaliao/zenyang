import Foundation
import WidgetKit

/// App 要单独刷新的小组件的 kind。
enum WidgetKind {
    static let netSpeed = "zenyang.netspeed"
}

/// 控制中心控件的 kind。小组件扩展里定义控件，App 和动作里要按它刷新控件，所以放在两边都编译的目录。
enum ControlKind {
    static let netSpeed = "zenyang.control.netspeed"
    static let dataPlan = "zenyang.control.dataplan"
}

/// 最近一次测得的网速，存在 App Group 里。
///
/// 「网速」控件只显示它。谁测了谁写：小组件的时间线、控件上的重测、「查看手机状态」动作。
/// 控件的值和点按的动作可能跑在不同的进程里（扩展或主程序），存在共享容器里两边都读得到。
struct LatestSpeed: Codable, Sendable, Equatable {
    /// 字节/秒。
    var download: Double
    var upload: Double
    var measuredAt: Date

    private static let key = "latestSpeed"

    /// 拿不到共享容器（没配 App Group）时为 nil，那样就只能每次现场测。
    private static var defaults: UserDefaults? { UserDefaults(suiteName: AppGroup.identifier) }

    static func load() -> LatestSpeed? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(LatestSpeed.self, from: data)
    }

    /// 把一份带网速的快照记下来。没测出网速（第一次采样）时什么都不做。
    /// `reloadControl` 为 true 时顺便让「网速」控件重新取值。
    static func record(_ snapshot: SystemSnapshot, reloadControl: Bool = true) {
        guard let rate = snapshot.traffic.rate else { return }
        let reading = LatestSpeed(download: rate.download, upload: rate.upload, measuredAt: snapshot.date)
        guard let data = try? JSONEncoder().encode(reading) else { return }
        defaults?.set(data, forKey: key)
        if reloadControl, #available(iOS 18.0, *) {
            ControlCenter.shared.reloadControls(ofKind: ControlKind.netSpeed)
        }
    }

    /// 控件库预览用。
    static let preview = LatestSpeed(download: 12.4 * 1024 * 1024, upload: 320 * 1024, measuredAt: SystemSnapshot.preview.date)
}

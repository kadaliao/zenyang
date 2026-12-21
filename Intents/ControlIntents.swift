import AppIntents
import Foundation
import WidgetKit

// 控制中心控件点按时执行的动作。控件定义在小组件扩展里，但动作必须同时编进主程序和扩展：
// 系统可能在任一边执行它（打开 App 的那个一定要在主程序里有）。这个目录两个目标都编译。

/// 「网速」控件：重测一次，记下读数，让控件重新取值。
///
/// 控件按完之后系统本来就会重新取值；这里另外记进共享容器、再主动刷新一次，
/// 是因为动作和控件取值可能不在同一个进程里跑，读数要经共享容器传过去。
struct MeasureSpeedIntent: AppIntent {
    static let title: LocalizedStringResource = "重测网速"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let snapshot = await LiveSystemSampler().measure(over: .seconds(1))
        LatestSpeed.record(snapshot)
        PlanTracker.shared.refresh()
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadControls(ofKind: ControlKind.dataPlan)
        }
        return .result()
    }
}

/// App 里可以直接打开的地方。现在只有一个。
enum ZenyangPage: String, AppEnum {
    case dataPlan

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "页面"
    static let caseDisplayRepresentations: [ZenyangPage: DisplayRepresentation] = [
        .dataPlan: "本期流量",
    ]
}

/// 「本期流量」控件：打开 App。
///
/// 用 OpenIntent 而不是普通动作：控件对 OpenIntent 有专门的处理（动作按钮的提示写成「打开 …」）。
/// OpenIntent 自带 openAppWhenRun = true，iOS 18–25 靠它把 App 拉到前台；
/// iOS 26 起这个属性废弃，改看 supportedModes，所以另外声明 `.foreground(.immediate)`。
struct OpenZenyangIntent: OpenIntent {
    static let title: LocalizedStringResource = "打开「怎样」"
    static let isDiscoverable = false

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground(.immediate) }

    @Parameter(title: "打开到")
    var target: ZenyangPage

    init() {}

    init(target: ZenyangPage) {
        self.target = target
    }

    /// 系统已经把 App 拉到前台了，这里只告诉界面要打开哪一页。
    @MainActor
    func perform() async throws -> some IntentResult {
        PageRequest.post(target)
        return .result()
    }
}

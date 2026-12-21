import Foundation

/// 「打开到某一页」的请求。打开 App 的动作在主程序进程里执行时把它记下，界面出现或收到通知时取走。
///
/// 两手准备是因为动作可能比界面先到（冷启动时界面还没建好，通知没人收）也可能后到（App 已经开着）。
@MainActor
enum PageRequest {
    static let didChange = Notification.Name("com.kadaliao.zenyang.pageRequest")

    private static var pending: ZenyangPage?

    static func post(_ page: ZenyangPage) {
        pending = page
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    /// 取走并清空；没有请求时为 nil。
    static func take() -> ZenyangPage? {
        defer { pending = nil }
        return pending
    }
}

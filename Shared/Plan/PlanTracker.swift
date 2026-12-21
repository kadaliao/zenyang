import Foundation

/// 接口契约：套餐流量的入口。界面、小组件、快捷指令都只和它打交道。
///
/// 占位实现：设置的读写是真的；`refresh()` 还不读计数器、不记账。
final class PlanTracker: Sendable {
    static let shared = PlanTracker(store: .shared)

    /// 记哪一类接口的流量。真机上只记蜂窝；模拟器没有蜂窝接口，拿 Wi-Fi（也就是 Mac 的网卡）顶替，
    /// 这样在模拟器上也能看到数字在走。
    static let trackedCategory: InterfaceCategory = InterfaceCategory.isSimulator ? .wifi : .cellular

    private let store: PlanStore

    init(store: PlanStore) {
        self.store = store
    }

    /// 读一次计数器，把和上一次之间的增量记进账本并存盘，返回本期用量。
    /// 没设置套餐时返回 nil，但账照记——这样用户哪天设置了套餐，之前的用量已经在账上。
    /// 可以在任意线程调用；会读写文件，不要每秒都调（App 里几秒一次就够）。
    @discardableResult
    func refresh() -> PlanUsage? {
        currentUsage()
    }

    /// 不读计数器，只按账本现有的内容算。
    func currentUsage() -> PlanUsage? {
        let settings = store.loadSettings()
        guard let plan = settings.plan else { return nil }
        return PlanMath.usage(plan: plan, calibration: settings.calibration, ledger: store.loadLedger(), now: Date())
    }

    var settings: PlanSettings { store.loadSettings() }

    /// 设置或改掉套餐；传 nil 表示不再跟踪套餐（账本留着）。
    func setPlan(_ plan: DataPlan?) {
        var settings = store.loadSettings()
        settings.plan = plan
        // 结算日变了，原来那一期的校准就对不上了。
        if plan == nil { settings.calibration = nil }
        store.saveSettings(settings)
    }

    /// 按运营商的数字校准：「本期已用 reportedUsed 字节」。没设置套餐时什么都不做。
    func calibrate(reportedUsed: UInt64) {
        var settings = store.loadSettings()
        guard let plan = settings.plan else { return }
        settings.calibration = PlanMath.calibration(
            reportedUsed: reportedUsed, plan: plan, ledger: store.loadLedger(), now: Date()
        )
        store.saveSettings(settings)
    }

    /// 取消校准，回到本机记的数。
    func clearCalibration() {
        var settings = store.loadSettings()
        settings.calibration = nil
        store.saveSettings(settings)
    }

    /// 给卡起名字；传 nil 或空串表示去掉名字。
    func setSIMName(_ name: String?, for serviceID: String) {
        var settings = store.loadSettings()
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        settings.simNames[serviceID] = trimmed.isEmpty ? nil : trimmed
        store.saveSettings(settings)
    }
}

import Foundation

/// 接口契约：套餐流量的入口。界面、小组件、快捷指令都只和它打交道。
final class PlanTracker: Sendable {
    static let shared = PlanTracker(store: .shared)

    /// 记哪一类接口的流量。真机上只记蜂窝；模拟器没有蜂窝接口，拿 Wi-Fi（也就是 Mac 的网卡）顶替，
    /// 这样在模拟器上也能看到数字在走。
    static let trackedCategory: InterfaceCategory = InterfaceCategory.isSimulator ? .wifi : .cellular

    private let store: PlanStore
    private let readCounters: @Sendable () -> [InterfaceCounter]
    private let readBootDate: @Sendable () -> Date?
    private let clock: @Sendable () -> Date
    /// 每次现取：用户换了时区，日期和结算日 0 点要跟着变。
    private let calendarProvider: @Sendable () -> Calendar
    /// 同一进程里的「读账本 - 算 - 写账本」和「读设置 - 改 - 写设置」不能交错，否则后写的会把先写的增量盖掉又重算。
    /// 跨进程靠账本自洽（见 `PlanLedger` 的说明），不需要锁。
    private let lock = NSLock()

    /// 后几个参数是给测试注入的，平时用默认值。
    init(
        store: PlanStore,
        readCounters: @escaping @Sendable () -> [InterfaceCounter] = { PlanTracker.readTrackedCounters() },
        bootDate: @escaping @Sendable () -> Date? = { DeviceInfo.bootDate() },
        now: @escaping @Sendable () -> Date = { Date() },
        calendar: @escaping @Sendable () -> Calendar = { PlanMath.defaultCalendar }
    ) {
        self.store = store
        self.readCounters = readCounters
        self.readBootDate = bootDate
        self.clock = now
        self.calendarProvider = calendar
    }

    /// 只读 `trackedCategory` 那一类接口；每个接口优先 64 位计数器。
    static func readTrackedCounters() -> [InterfaceCounter] {
        InterfaceReader.counters(fallback: InterfaceReader.scan()) { InterfaceCategory.of($0) == trackedCategory }
    }

    /// 读一次计数器，把和上一次之间的增量记进账本并存盘，返回本期用量。
    /// 没设置套餐时返回 nil，但账照记——这样用户哪天设置了套餐，之前的用量已经在账上。
    /// 可以在任意线程调用；会读写文件，不要每秒都调（App 里几秒一次就够）。
    @discardableResult
    func refresh() -> PlanUsage? {
        lock.withLock {
            let now = clock()
            let calendar = calendarProvider()
            let ledger = recordLocked(now: now, calendar: calendar)
            let settings = store.loadSettings()
            guard let plan = settings.plan else { return nil }
            return PlanMath.usage(plan: plan, calibration: settings.calibration, ledger: ledger, now: now, calendar: calendar)
        }
    }

    /// 不读计数器，只按账本现有的内容算。
    func currentUsage() -> PlanUsage? {
        let settings = store.loadSettings()
        guard let plan = settings.plan else { return nil }
        let ledger: PlanLedger
        if case .loaded(let loaded) = store.loadLedgerChecked() { ledger = loaded } else { ledger = PlanLedger() }
        return PlanMath.usage(
            plan: plan, calibration: settings.calibration, ledger: ledger, now: clock(), calendar: calendarProvider()
        )
    }

    var settings: PlanSettings { store.loadSettings() }

    /// 设置或改掉套餐；传 nil 表示不再跟踪套餐（账本留着）。
    /// 结算日变了，一期的起止跟着变，用户报的「本期已用」对不上新的一期，校准作废；只改额度时校准保留。
    func setPlan(_ plan: DataPlan?) {
        lock.withLock {
            var settings = store.loadSettings()
            let previous = settings.plan
            settings.plan = plan
            if plan == nil || previous?.billingDay != plan?.billingDay { settings.calibration = nil }
            store.saveSettings(settings)
        }
    }

    /// 按运营商的数字校准：「本期已用 reportedUsed 字节」。没设置套餐时什么都不做。
    /// 先记一笔账，让「本机记的数」尽量是此刻的，差值才准。
    func calibrate(reportedUsed: UInt64) {
        lock.withLock {
            var settings = store.loadSettings()
            guard let plan = settings.plan else { return }
            let now = clock()
            let calendar = calendarProvider()
            let ledger = recordLocked(now: now, calendar: calendar)
            settings.calibration = PlanMath.calibration(
                reportedUsed: reportedUsed, plan: plan, ledger: ledger, now: now, calendar: calendar
            )
            store.saveSettings(settings)
        }
    }

    /// 取消校准，回到本机记的数。
    func clearCalibration() {
        lock.withLock {
            var settings = store.loadSettings()
            settings.calibration = nil
            store.saveSettings(settings)
        }
    }

    /// 给卡起名字；传 nil 或空串表示去掉名字。
    func setSIMName(_ name: String?, for serviceID: String) {
        lock.withLock {
            var settings = store.loadSettings()
            let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            settings.simNames[serviceID] = trimmed.isEmpty ? nil : trimmed
            store.saveSettings(settings)
        }
    }

    /// 读账本、读计数器、推进、存盘，返回推进后的账本。只在 lock 里调用。
    private func recordLocked(now: Date, calendar: Calendar) -> PlanLedger {
        let previous: PlanLedger
        switch store.loadLedgerChecked() {
        case .loaded(let ledger):
            previous = ledger
        case .missing, .corrupt:
            previous = PlanLedger()
        case .unreadable:
            // 暂时读不了就这次不记：计数器还在涨，下次读得到账本时差值会一起记上。
            return PlanLedger()
        }
        let next = PlanMath.advance(
            previous, readings: readCounters(), bootDate: readBootDate(), now: now, calendar: calendar
        )
        store.saveLedger(next)
        return next
    }
}

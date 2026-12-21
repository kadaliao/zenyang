import Foundation
import os

/// 套餐相关测试共用的小工具。
enum PlanFixture {
    static let gigabyte: UInt64 = 1024 * 1024 * 1024

    static func calendar(_ identifier: String = "Asia/Shanghai") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    /// 某个时区里的当地时刻。
    static func date(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0,
        in calendar: Calendar = calendar()
    ) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    static func reading(_ name: String, _ received: UInt64, _ sent: UInt64 = 0, _ width: CounterWidth = .bits64) -> InterfaceCounter {
        InterfaceCounter(name: name, bytes: ByteCounts(received: received, sent: sent), width: width)
    }

    /// 账本里记到的全部字节数。
    static func total(_ ledger: PlanLedger) -> UInt64 {
        ledger.daily.values.reduce(0, +)
    }

    static func temporaryStore() -> PlanStore {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("zenyang-plan-tests-\(UUID().uuidString)", isDirectory: true)
        return PlanStore(directory: directory)
    }
}

/// 可以在测试里随时改的计数器和时钟，供注入 PlanTracker。
final class FakeSystem: Sendable {
    private struct State {
        var counters: [InterfaceCounter] = []
        var bootDate: Date?
        var now: Date
        var reads = 0
        /// 每读一次，所有接口的收字节数自动加这么多（并发测试用）。
        var stepPerRead: UInt64 = 0
    }

    private let state: OSAllocatedUnfairLock<State>

    init(now: Date, bootDate: Date?) {
        state = OSAllocatedUnfairLock(initialState: State(bootDate: bootDate, now: now))
    }

    var counters: [InterfaceCounter] {
        get { state.withLock { $0.counters } }
        set { state.withLock { $0.counters = newValue } }
    }

    var now: Date {
        get { state.withLock { $0.now } }
        set { state.withLock { $0.now = newValue } }
    }

    var bootDate: Date? {
        get { state.withLock { $0.bootDate } }
        set { state.withLock { $0.bootDate = newValue } }
    }

    var reads: Int { state.withLock { $0.reads } }

    func setStepPerRead(_ step: UInt64) {
        state.withLock { $0.stepPerRead = step }
    }

    func read() -> [InterfaceCounter] {
        state.withLock { state in
            state.reads += 1
            if state.stepPerRead > 0 {
                for index in state.counters.indices { state.counters[index].bytes.received += state.stepPerRead }
            }
            return state.counters
        }
    }

    func tracker(store: PlanStore, calendar: Calendar = PlanFixture.calendar()) -> PlanTracker {
        PlanTracker(
            store: store,
            readCounters: { self.read() },
            bootDate: { self.bootDate },
            now: { self.now },
            calendar: { calendar }
        )
    }
}

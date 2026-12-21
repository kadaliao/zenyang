import Foundation
import Testing

struct PlanLedgerTests {
    private let calendar = PlanFixture.calendar()
    private let t0 = PlanFixture.date(2026, 12, 22, 10)
    private var boot: Date { t0.addingTimeInterval(-3_600) }

    private func reading(_ name: String, _ received: UInt64, _ sent: UInt64 = 0, _ width: CounterWidth = .bits64) -> InterfaceCounter {
        PlanFixture.reading(name, received, sent, width)
    }

    private func advance(_ ledger: PlanLedger, _ readings: [InterfaceCounter], at now: Date, boot: Date?) -> PlanLedger {
        PlanMath.advance(ledger, readings: readings, bootDate: boot, now: now, calendar: calendar)
    }

    /// 从空账本记下起点。
    private func started(_ readings: [InterfaceCounter]) -> PlanLedger {
        advance(PlanLedger(), readings, at: t0, boot: boot)
    }

    @Test func firstReadingOnlyRecordsStartingPoint() {
        let ledger = started([reading("pdp_ip0", 1_000, 500)])
        #expect(ledger.trackingSince == t0)
        #expect(ledger.updatedAt == t0)
        #expect(ledger.bootDate == boot)
        #expect(ledger.daily.isEmpty)
        #expect(ledger.tracks["pdp_ip0"]?.raw == ByteCounts(received: 1_000, sent: 500))
    }

    @Test func normalIncrementAddsReceivedAndSent() {
        let first = started([reading("pdp_ip0", 1_000, 500)])
        let second = advance(first, [reading("pdp_ip0", 4_000, 1_500)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(second.daily == ["2026-12-22": 4_000])
        #expect(second.trackingSince == t0)
        #expect(second.updatedAt == t0.addingTimeInterval(60))
        let third = advance(second, [reading("pdp_ip0", 5_000, 1_600)], at: t0.addingTimeInterval(120), boot: boot)
        #expect(third.daily == ["2026-12-22": 5_100])
    }

    @Test func incrementGoesToTheDayItIsRecordedOn() {
        let first = started([reading("pdp_ip0", 0)])
        let lateNight = advance(first, [reading("pdp_ip0", 700)], at: PlanFixture.date(2026, 12, 22, 23, 59), boot: boot)
        let nextDay = advance(lateNight, [reading("pdp_ip0", 1_000)], at: PlanFixture.date(2026, 12, 23, 0, 1), boot: boot)
        #expect(nextDay.daily == ["2026-12-22": 700, "2026-12-23": 300])
    }

    @Test func rebootCountsCurrentReadingAsIncrement() {
        let first = started([reading("pdp_ip0", 9_000_000)])
        let newBoot = t0.addingTimeInterval(1_800)
        let now = t0.addingTimeInterval(3_600)
        let after = advance(first, [reading("pdp_ip0", 2_000, 300)], at: now, boot: newBoot)
        #expect(after.daily == ["2026-12-22": 2_300])
        #expect(after.bootDate == newBoot)
        #expect(after.tracks["pdp_ip0"]?.raw == ByteCounts(received: 2_000, sent: 300))
    }

    @Test func rebootWithLargerCounterStillCountsOnlyTheReading() {
        let first = started([reading("pdp_ip0", 1_000)])
        let after = advance(first, [reading("pdp_ip0", 5_000)], at: t0.addingTimeInterval(7_200), boot: t0.addingTimeInterval(3_600))
        #expect(after.daily == ["2026-12-22": 5_000])
    }

    @Test func rebootDropsTracksOfInterfacesFromBeforeTheReboot() {
        let first = started([reading("pdp_ip0", 1_000), reading("pdp_ip1", 2_000)])
        let after = advance(first, [reading("pdp_ip0", 100)], at: t0.addingTimeInterval(7_200), boot: t0.addingTimeInterval(3_600))
        #expect(after.tracks.keys.sorted() == ["pdp_ip0"])
    }

    @Test func bootDateDriftWithinToleranceIsNotAReboot() {
        let first = started([reading("pdp_ip0", 1_000)])
        let drifted = boot.addingTimeInterval(90)
        let after = advance(first, [reading("pdp_ip0", 1_500)], at: t0.addingTimeInterval(60), boot: drifted)
        #expect(after.daily == ["2026-12-22": 500])
        #expect(!PlanMath.didReboot(ledger: first, bootDate: boot.addingTimeInterval(-119)))
        // 开机时间变了，而且上一次记账（t0）在这次开机之前：重启过。
        #expect(PlanMath.didReboot(ledger: first, bootDate: t0.addingTimeInterval(1)))
    }

    /// 改了系统时间，开机时间跟着整体平移，但上一次记账明明是这次开机之后的事：不是重启。
    /// 要是当成重启，开机以来的 9 MB 会被整个再记一遍。
    @Test func clockChangeThatShiftsBootDateIsNotAReboot() {
        let first = started([reading("pdp_ip0", 9_000_000)])

        // 时钟往后拨了 10 分钟。
        let forward = advance(
            first, [reading("pdp_ip0", 9_000_500)], at: t0.addingTimeInterval(660), boot: boot.addingTimeInterval(600)
        )
        #expect(PlanFixture.total(forward) == 500)
        #expect(forward.bootDate == boot.addingTimeInterval(600))
        // 之后开机时间不再变，照常记。
        let next = advance(
            forward, [reading("pdp_ip0", 9_000_800)], at: t0.addingTimeInterval(720), boot: boot.addingTimeInterval(600)
        )
        #expect(PlanFixture.total(next) == 800)

        // 时钟往回拨了 10 分钟。
        let backward = advance(
            first, [reading("pdp_ip0", 9_000_500)], at: t0.addingTimeInterval(-540), boot: boot.addingTimeInterval(-600)
        )
        #expect(PlanFixture.total(backward) == 500)
        #expect(!PlanMath.didReboot(ledger: first, bootDate: boot.addingTimeInterval(121)))
    }

    /// 关机前几秒刚记过账，重启只花了几十秒：照样要认出来。
    @Test func rebootRightAfterTheLastRecordIsStillAReboot() {
        let first = started([reading("pdp_ip0", 9_000_000)])
        let after = advance(first, [reading("pdp_ip0", 1_200)], at: t0.addingTimeInterval(300), boot: t0.addingTimeInterval(40))
        #expect(PlanFixture.total(after) == 1_200)
    }

    @Test func missingBootDateInLedgerUsesLastUpdateTime() {
        var ledger = started([reading("pdp_ip0", 1_000)])
        ledger.bootDate = nil
        // 上一次记账在这次开机之前：重启过。
        #expect(PlanMath.didReboot(ledger: ledger, bootDate: t0.addingTimeInterval(600)))
        // 上一次记账在这次开机之后：没重启。
        #expect(!PlanMath.didReboot(ledger: ledger, bootDate: boot))
        let after = advance(ledger, [reading("pdp_ip0", 300)], at: t0.addingTimeInterval(1_200), boot: t0.addingTimeInterval(600))
        #expect(after.daily == ["2026-12-22": 300])
    }

    @Test func unreadableBootDateAssumesNoRebootAndKeepsOldBootDate() {
        let first = started([reading("pdp_ip0", 1_000)])
        let after = advance(first, [reading("pdp_ip0", 1_400)], at: t0.addingTimeInterval(60), boot: nil)
        #expect(after.daily == ["2026-12-22": 400])
        #expect(after.bootDate == boot)
    }

    @Test func shrinking64BitCounterMeansResetAndCountsCurrentReading() {
        let first = started([reading("pdp_ip0", 8_000_000)])
        let after = advance(first, [reading("pdp_ip0", 2_500)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(after.daily == ["2026-12-22": 2_500])
    }

    @Test func shrinking32BitCounterMeansOneWrap() {
        let top: UInt64 = 1 << 32
        let first = started([reading("pdp_ip0", top - 100, 10, .bits32)])
        let after = advance(first, [reading("pdp_ip0", 50, 20, .bits32)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(after.daily == ["2026-12-22": 160])
    }

    @Test func switchingBetween64And32BitComparesLow32Bits() {
        let wide: UInt64 = 5_000_000_000
        let first = started([reading("pdp_ip0", wide)])
        let narrow = (wide + 1_000) & 0xFFFF_FFFF
        let second = advance(first, [reading("pdp_ip0", narrow, 0, .bits32)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(second.daily == ["2026-12-22": 1_000])
        let third = advance(second, [reading("pdp_ip0", wide + 3_000)], at: t0.addingTimeInterval(120), boot: boot)
        #expect(third.daily == ["2026-12-22": 3_000])
    }

    @Test func newInterfaceStartsFromZero() {
        let first = started([reading("pdp_ip0", 1_000)])
        let after = advance(
            first,
            [reading("pdp_ip0", 1_200), reading("pdp_ip1", 900_000_000)],
            at: t0.addingTimeInterval(60), boot: boot
        )
        #expect(after.daily == ["2026-12-22": 200])
        #expect(after.tracks["pdp_ip1"]?.raw.received == 900_000_000)
        let later = advance(
            after,
            [reading("pdp_ip0", 1_200), reading("pdp_ip1", 900_000_500)],
            at: t0.addingTimeInterval(120), boot: boot
        )
        #expect(later.daily == ["2026-12-22": 700])
    }

    @Test func vanishedInterfaceResumesWhenItComesBack() {
        let first = started([reading("pdp_ip0", 1_000), reading("pdp_ip1", 5_000)])
        let gone = advance(first, [reading("pdp_ip0", 1_100)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(gone.tracks["pdp_ip1"]?.raw.received == 5_000)
        let back = advance(gone, [reading("pdp_ip0", 1_100), reading("pdp_ip1", 5_800)], at: t0.addingTimeInterval(120), boot: boot)
        #expect(back.daily == ["2026-12-22": 900])
    }

    @Test func implausibleIncrementIsDropped() {
        let first = started([reading("pdp_ip0", 1_000)])
        // 1 分钟里多出 1 PB：只能是读错了。
        let bogus = advance(first, [reading("pdp_ip0", 1_000_000_000_000_000)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(PlanFixture.total(bogus) == 0)
        // 读数照样更新，下一次从它接着算。
        let next = advance(bogus, [reading("pdp_ip0", 1_000_000_000_000_500)], at: t0.addingTimeInterval(120), boot: boot)
        #expect(next.daily == ["2026-12-22": 500])
    }

    @Test func clockGoingBackwardsDoesNotDropOrdinaryTraffic() {
        let first = started([reading("pdp_ip0", 1_000)])
        let after = advance(first, [reading("pdp_ip0", 51_000)], at: t0.addingTimeInterval(-300), boot: boot)
        #expect(PlanFixture.total(after) == 50_000)
    }

    @Test func emptyReadingsChangeNothingButTime() {
        let first = started([reading("pdp_ip0", 1_000)])
        let after = advance(first, [], at: t0.addingTimeInterval(60), boot: boot)
        #expect(PlanFixture.total(after) == 0)
        #expect(after.tracks == first.tracks)
        #expect(after.updatedAt == t0.addingTimeInterval(60))
    }

    @Test func keepsOnlyTheLatest100Days() {
        var ledger = started([reading("pdp_ip0", 0)])
        for offset in 0..<150 {
            let day = calendar.date(byAdding: .day, value: -offset, to: t0)!
            ledger.daily[PlanMath.dayKey(for: day, calendar: calendar)] = 1
        }
        ledger.daily["garbage"] = 7
        let after = advance(ledger, [reading("pdp_ip0", 10)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(after.daily.count == 100)
        #expect(after.daily["garbage"] == nil)
        let oldest = calendar.date(byAdding: .day, value: -99, to: t0)!
        #expect(after.daily.keys.min() == PlanMath.dayKey(for: oldest, calendar: calendar))
        #expect(after.daily["2026-12-22"] == 11)
    }

    @Test func noWrapAroundWhenDailyValueIsHuge() {
        var ledger = started([reading("pdp_ip0", 0)])
        ledger.daily["2026-12-22"] = .max - 5
        let after = advance(ledger, [reading("pdp_ip0", 100)], at: t0.addingTimeInterval(60), boot: boot)
        #expect(after.daily["2026-12-22"] == .max)
    }

    /// App 和小组件各自读到同一份旧账本、各算一次，后写的覆盖先写的，再接着记：总数还是对的。
    @Test func twoProcessesInterleavingNeitherDoubleCountNorLose() {
        let base = started([reading("pdp_ip0", 1_000)])
        let tA = t0.addingTimeInterval(10)
        let tB = t0.addingTimeInterval(20)
        let tC = t0.addingTimeInterval(30)
        let processA = advance(base, [reading("pdp_ip0", 4_000)], at: tA, boot: boot)
        let processB = advance(base, [reading("pdp_ip0", 6_000)], at: tB, boot: boot)

        // B 后写：盘上是 B 的。
        let afterB = advance(processB, [reading("pdp_ip0", 9_000)], at: tC, boot: boot)
        #expect(PlanFixture.total(afterB) == 8_000)

        // A 后写（A 的读数更旧）：盘上是 A 的，接着记也对。
        let afterA = advance(processA, [reading("pdp_ip0", 9_000)], at: tC, boot: boot)
        #expect(PlanFixture.total(afterA) == 8_000)
    }

    @Test func deltaRules() {
        #expect(PlanMath.delta(from: 100, .bits64, to: 150, .bits64, window: 1) == 50)
        #expect(PlanMath.delta(from: 100, .bits64, to: 40, .bits64, window: 1) == 40)
        #expect(PlanMath.delta(from: 0xFFFF_FFF0, .bits32, to: 0x10, .bits32, window: 1) == 0x20)
        #expect(PlanMath.delta(from: 100, .bits32, to: 150, .bits64, window: 1) == 50)
        #expect(PlanMath.delta(from: 0, .bits64, to: 50_000_000_000, .bits64, window: 1) == 0)
        #expect(PlanMath.delta(from: 0, .bits64, to: 50_000_000_000, .bits64, window: 3_600) == 50_000_000_000)
    }
}

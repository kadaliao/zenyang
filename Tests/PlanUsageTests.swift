import Foundation
import Testing

struct PlanUsageTests {
    private let calendar = PlanFixture.calendar()
    private let gb = PlanFixture.gigabyte
    /// 每月 1 号结算，30 GB。
    private var plan: DataPlan { DataPlan(quotaBytes: 30 * gb, billingDay: 1) }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        PlanFixture.date(y, m, d, h, min, in: calendar)
    }

    private func ledger(_ daily: [String: UInt64], since: Date? = nil, updatedAt: Date? = nil) -> PlanLedger {
        PlanLedger(trackingSince: since ?? date(2026, 10, 1), tracks: [:], bootDate: nil, daily: daily, updatedAt: updatedAt)
    }

    private func usage(_ ledger: PlanLedger, calibration: PlanCalibration? = nil, at now: Date, plan: DataPlan? = nil) -> PlanUsage {
        PlanMath.usage(plan: plan ?? self.plan, calibration: calibration, ledger: ledger, now: now, calendar: calendar)
    }

    @Test func sumsOnlyDaysInTheCurrentCycle() {
        let book = ledger([
            "2026-11-30": 1_000,  // 上一期
            "2026-12-01": 10,
            "2026-12-15": 20,
            "2026-12-22": 30,
            "2027-01-01": 5_000,  // 下一期（时钟被拨过才会有）
        ])
        let result = usage(book, at: date(2026, 12, 22, 15))
        #expect(result.used == 60)
        #expect(result.usedToday == 30)
        #expect(result.cycleStart == date(2026, 12, 1))
        #expect(result.cycleEnd == date(2027, 1, 1))
        #expect(result.quota == 30 * gb)
        #expect(!result.isCalibrated)
    }

    @Test func garbageKeysAreIgnored() {
        let result = usage(ledger(["2026-12-05": 10, "2026-12-5": 99, "zzz": 99]), at: date(2026, 12, 22))
        #expect(result.used == 10)
    }

    @Test func usedTodayIsZeroWhenNothingRecordedToday() {
        #expect(usage(ledger(["2026-12-05": 10]), at: date(2026, 12, 22)).usedToday == 0)
    }

    @Test func daysLeftIncludesToday() {
        #expect(usage(ledger([:]), at: date(2026, 12, 22, 15)).daysLeft == 10)
        #expect(usage(ledger([:]), at: date(2026, 12, 31, 23, 59)).daysLeft == 1)
        #expect(usage(ledger([:]), at: date(2026, 12, 1)).daysLeft == 31)
        let feb = DataPlan(quotaBytes: gb, billingDay: 31)
        #expect(usage(ledger([:]), at: date(2027, 2, 28), plan: feb).daysLeft == 31)
    }

    @Test func daysLeftAcrossDaylightSaving() {
        let newYork = PlanFixture.calendar("America/New_York")
        let now = PlanFixture.date(2027, 3, 5, 12, in: newYork)
        let result = PlanMath.usage(plan: plan, calibration: nil, ledger: ledger([:]), now: now, calendar: newYork)
        // 3 月 5 日到 31 日。
        #expect(result.daysLeft == 27)
    }

    @Test func dailyAllowanceSpreadsRemainingOverDaysLeft() {
        let result = usage(ledger(["2026-12-02": 10 * gb]), at: date(2026, 12, 22))
        #expect(result.remaining == 20 * gb)
        #expect(result.dailyAllowance == 2 * gb)
    }

    @Test func calibrationAppliesWithinItsCycle() {
        let book = ledger(["2026-12-02": 3 * gb, "2026-12-10": 1 * gb])
        let now = date(2026, 12, 22)
        let calibration = PlanMath.calibration(reportedUsed: 6 * gb, plan: plan, ledger: book, now: now, calendar: calendar)
        #expect(calibration.cycleStart == date(2026, 12, 1))
        #expect(calibration.offsetBytes == Int64(2 * gb))

        let result = usage(book, calibration: calibration, at: now)
        #expect(result.used == 6 * gb)
        #expect(result.isCalibrated)
        // 校准不影响今日已用。
        var more = book
        more.daily["2026-12-22"] = 500
        let later = usage(more, calibration: calibration, at: now.addingTimeInterval(3_600))
        #expect(later.used == 6 * gb + 500)
        #expect(later.usedToday == 500)
    }

    @Test func calibrationExpiresInTheNextCycle() {
        let calibration = PlanCalibration(cycleStart: date(2026, 11, 1), offsetBytes: Int64(5 * gb))
        let result = usage(ledger(["2026-12-03": 100]), calibration: calibration, at: date(2026, 12, 3))
        #expect(result.used == 100)
        #expect(!result.isCalibrated)
    }

    @Test func calibrationSurvivesATimeZoneChange() {
        let book = ledger(["2026-12-02": 100])
        let calibration = PlanMath.calibration(reportedUsed: 1_000, plan: plan, ledger: book, now: date(2026, 12, 10), calendar: calendar)
        let london = PlanFixture.calendar("Europe/London")
        let now = PlanFixture.date(2026, 12, 12, 12, in: london)
        let result = PlanMath.usage(plan: plan, calibration: calibration, ledger: book, now: now, calendar: london)
        #expect(result.isCalibrated)
        #expect(result.used == 1_000)
    }

    @Test func negativeCalibrationNeverGoesBelowZero() {
        let calibration = PlanCalibration(cycleStart: date(2026, 12, 1), offsetBytes: -Int64(10 * gb))
        let result = usage(ledger(["2026-12-05": gb]), calibration: calibration, at: date(2026, 12, 22))
        #expect(result.used == 0)
        #expect(result.remaining == 30 * gb)
        #expect(!result.isOver)
    }

    @Test func calibrationToZeroAndFromHugeValues() {
        let book = ledger(["2026-12-05": 7 * gb])
        let now = date(2026, 12, 22)
        let zero = PlanMath.calibration(reportedUsed: 0, plan: plan, ledger: book, now: now, calendar: calendar)
        #expect(zero.offsetBytes == -Int64(7 * gb))
        #expect(usage(book, calibration: zero, at: now).used == 0)
        let huge = PlanMath.calibration(reportedUsed: .max, plan: plan, ledger: book, now: now, calendar: calendar)
        #expect(usage(book, calibration: huge, at: now).used >= UInt64(Int64.max))
        #expect(usage(book, calibration: huge, at: now).isOver)
    }

    @Test func trackedFromIsLaterOfCycleStartAndTrackingSince() {
        let now = date(2026, 12, 22)
        let wholeCycle = usage(ledger([:], since: date(2026, 11, 20)), at: now)
        #expect(wholeCycle.trackedFrom == date(2026, 12, 1))
        #expect(!wholeCycle.isPartial)

        let midCycle = usage(ledger([:], since: date(2026, 12, 9, 8)), at: now)
        #expect(midCycle.trackedFrom == date(2026, 12, 9, 8))
        #expect(midCycle.isPartial)

        let calibrated = usage(
            ledger([:], since: date(2026, 12, 9, 8)),
            calibration: PlanCalibration(cycleStart: date(2026, 12, 1), offsetBytes: 0),
            at: now
        )
        #expect(!calibrated.isPartial)
    }

    @Test func emptyLedgerIsPartialFromNow() {
        let now = date(2026, 12, 22, 9)
        let result = usage(PlanLedger(), at: now)
        #expect(result.used == 0)
        #expect(result.trackedFrom == now)
        #expect(result.isPartial)
        #expect(result.updatedAt == now)
    }

    @Test func updatedAtComesFromTheLedger() {
        let recorded = date(2026, 12, 22, 8)
        #expect(usage(ledger([:], updatedAt: recorded), at: date(2026, 12, 22, 9)).updatedAt == recorded)
    }

    @Test func overQuota() {
        let result = usage(ledger(["2026-12-05": 31 * gb]), at: date(2026, 12, 22))
        #expect(result.isOver)
        #expect(result.remaining == 0)
        #expect(result.dailyAllowance == 0)
        #expect(result.usedFraction > 1)
    }
}

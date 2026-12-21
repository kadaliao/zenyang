import Foundation
import Testing

struct PlanCycleTests {
    private let calendar = PlanFixture.calendar()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0, _ s: Int = 0) -> Date {
        PlanFixture.date(y, m, d, h, min, s, in: calendar)
    }

    private func cycle(_ date: Date, _ billingDay: Int, calendar: Calendar? = nil) -> DateInterval {
        PlanMath.cycle(containing: date, billingDay: billingDay, calendar: calendar ?? self.calendar)
    }

    @Test func ordinaryDayAfterBillingDay() {
        #expect(cycle(date(2026, 12, 22, 10), 15) == DateInterval(start: date(2026, 12, 15), end: date(2027, 1, 15)))
    }

    @Test func ordinaryDayBeforeBillingDay() {
        #expect(cycle(date(2026, 12, 10, 10), 15) == DateInterval(start: date(2026, 11, 15), end: date(2026, 12, 15)))
    }

    @Test func billingDayItselfStartsTheNewCycle() {
        #expect(cycle(date(2026, 12, 15), 15).start == date(2026, 12, 15))
        #expect(cycle(date(2026, 12, 15, 23, 59), 15).start == date(2026, 12, 15))
        // 前一秒还在上一期。
        #expect(cycle(date(2026, 12, 14, 23, 59, 59), 15) == DateInterval(start: date(2026, 11, 15), end: date(2026, 12, 15)))
    }

    @Test func crossesYearBoundary() {
        #expect(cycle(date(2027, 1, 3), 15) == DateInterval(start: date(2026, 12, 15), end: date(2027, 1, 15)))
        #expect(cycle(date(2026, 12, 31, 23), 1) == DateInterval(start: date(2026, 12, 1), end: date(2027, 1, 1)))
        #expect(cycle(date(2027, 1, 1), 1) == DateInterval(start: date(2027, 1, 1), end: date(2027, 2, 1)))
    }

    @Test func billingDay31FallsBackToLastDayOfShortMonths() {
        #expect(cycle(date(2027, 2, 10), 31) == DateInterval(start: date(2027, 1, 31), end: date(2027, 2, 28)))
        #expect(cycle(date(2027, 2, 28), 31) == DateInterval(start: date(2027, 2, 28), end: date(2027, 3, 31)))
        #expect(cycle(date(2027, 3, 15), 31) == DateInterval(start: date(2027, 2, 28), end: date(2027, 3, 31)))
        #expect(cycle(date(2027, 4, 29), 31) == DateInterval(start: date(2027, 3, 31), end: date(2027, 4, 30)))
        #expect(cycle(date(2027, 4, 30), 31) == DateInterval(start: date(2027, 4, 30), end: date(2027, 5, 31)))
    }

    @Test func billingDay29And30InFebruary() {
        // 平年 2 月只有 28 天。
        #expect(cycle(date(2027, 2, 28), 30) == DateInterval(start: date(2027, 2, 28), end: date(2027, 3, 30)))
        #expect(cycle(date(2027, 2, 27), 30) == DateInterval(start: date(2027, 1, 30), end: date(2027, 2, 28)))
        #expect(cycle(date(2027, 2, 28), 29) == DateInterval(start: date(2027, 2, 28), end: date(2027, 3, 29)))
    }

    @Test func leapYearFebruary() {
        #expect(cycle(date(2028, 2, 29), 30) == DateInterval(start: date(2028, 2, 29), end: date(2028, 3, 30)))
        #expect(cycle(date(2028, 2, 28), 30) == DateInterval(start: date(2028, 1, 30), end: date(2028, 2, 29)))
        #expect(cycle(date(2028, 2, 29), 29) == DateInterval(start: date(2028, 2, 29), end: date(2028, 3, 29)))
        #expect(cycle(date(2028, 2, 28), 29) == DateInterval(start: date(2028, 1, 29), end: date(2028, 2, 29)))
        #expect(cycle(date(2028, 2, 29), 31) == DateInterval(start: date(2028, 2, 29), end: date(2028, 3, 31)))
    }

    @Test func outOfRangeBillingDayIsClamped() {
        #expect(cycle(date(2026, 12, 22), 0) == cycle(date(2026, 12, 22), 1))
        #expect(cycle(date(2026, 12, 22), -5) == cycle(date(2026, 12, 22), 1))
        #expect(cycle(date(2027, 2, 10), 40) == cycle(date(2027, 2, 10), 31))
    }

    @Test func usesTheInjectedTimeZone() {
        let utc = PlanFixture.calendar("UTC")
        // 北京时间 12 月 15 日 4 点，在 UTC 还是 14 日 20 点。
        let instant = date(2026, 12, 15, 4)
        let beijing = cycle(instant, 15)
        let london = cycle(instant, 15, calendar: utc)
        #expect(beijing.start == date(2026, 12, 15))
        #expect(beijing.start == PlanFixture.date(2026, 12, 14, 16, in: utc))
        #expect(london.start == PlanFixture.date(2026, 11, 15, in: utc))
        #expect(london.end == PlanFixture.date(2026, 12, 15, in: utc))
    }

    @Test func daylightSavingInsideTheCycle() {
        let newYork = PlanFixture.calendar("America/New_York")
        let result = cycle(PlanFixture.date(2027, 3, 20, 12, in: newYork), 1, calendar: newYork)
        #expect(result.start == PlanFixture.date(2027, 3, 1, in: newYork))
        #expect(result.end == PlanFixture.date(2027, 4, 1, in: newYork))
        // 3 月拨快了一小时。
        #expect(result.duration == 31 * 86_400 - 3_600)
    }

    @Test func midnightDaylightSavingStartsAtFirstMomentOfTheDay() {
        // 2018-11-04 圣保罗 0 点直接跳到 1 点，这一天没有 0 点。
        let saoPaulo = PlanFixture.calendar("America/Sao_Paulo")
        let result = cycle(PlanFixture.date(2018, 11, 10, 12, in: saoPaulo), 4, calendar: saoPaulo)
        let expectedStart = saoPaulo.startOfDay(for: PlanFixture.date(2018, 11, 4, 12, in: saoPaulo))
        #expect(result.start == expectedStart)
        #expect(saoPaulo.component(.day, from: result.start) == 4)
        #expect(result.end == PlanFixture.date(2018, 12, 4, in: saoPaulo))
    }

    @Test func dayKeyUsesTheInjectedTimeZone() {
        let instant = date(2026, 12, 22, 3)
        #expect(PlanMath.dayKey(for: instant, calendar: calendar) == "2026-12-22")
        #expect(PlanMath.dayKey(for: instant, calendar: PlanFixture.calendar("UTC")) == "2026-12-21")
    }

    @Test func dayKeyValidation() {
        #expect(PlanMath.isValidDayKey("2026-12-22"))
        #expect(!PlanMath.isValidDayKey("2026-1-22"))
        #expect(!PlanMath.isValidDayKey("abcd-ef-gh"))
        #expect(!PlanMath.isValidDayKey("2026/12/22"))
        #expect(!PlanMath.isValidDayKey(""))
    }

    @Test func defaultCalendarIsGregorian() {
        #expect(PlanMath.defaultCalendar.identifier == .gregorian)
        #expect(PlanMath.defaultCalendar.timeZone == TimeZone.current)
    }
}

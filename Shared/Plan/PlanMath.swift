import Foundation

/// 套餐流量的计算，全部是纯函数。规则见 docs/DESIGN.md「套餐流量」。
///
/// 这些数字关系到用户会不会被多收钱，所以拿不准的地方一律往少里算（增量当 0），
/// 宁可漏记一点，也不让已用量凭空暴涨或变成负数。
enum PlanMath {
    /// 判断「重启过」时开机时间允许的漂移。系统校时会让 kern.boottime 小幅移动。
    static let rebootTolerance: TimeInterval = 120
    /// 账本里每天那一格最多留多少天（含今天）。
    static let retainedDays = 100
    /// 校准所属的那一期和现在这一期的起点差在这个范围内就算同一期。
    /// 留余量是因为换了时区以后，同一个结算日 0 点对应的时刻会挪动（最多 26 小时），
    /// 而相邻两期的起点至少差 28 天，不会认错。
    static let calibrationMatchTolerance: TimeInterval = 36 * 3_600

    /// 默认用的日历：公历 + 当前时区。
    /// 不用 `Calendar.current`：用户把系统日历设成农历、伊斯兰历等时，「每月几号」就不是运营商说的那一天了。
    static var defaultCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    // MARK: - 结算周期

    /// `date` 所在的那一期：从结算日 0 点到下一个结算日 0 点。
    static func cycle(containing date: Date, billingDay: Int, calendar: Calendar = defaultCalendar) -> DateInterval {
        let day = min(max(billingDay, 1), 31)
        let today = calendar.startOfDay(for: date)
        // 取当月 1 号中午做锚点，按月加减时不会碰上「当月没有这一天」或夏令时的 0 点。
        let parts = calendar.dateComponents([.year, .month], from: date)
        guard let anchor = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: 1, hour: 12)),
              let thisStart = billingStart(monthsFrom: 0, anchor: anchor, day: day, calendar: calendar)
        else {
            return DateInterval(start: today, duration: 86_400)
        }
        if date >= thisStart {
            guard let next = billingStart(monthsFrom: 1, anchor: anchor, day: day, calendar: calendar), next > thisStart else {
                return DateInterval(start: thisStart, duration: 86_400)
            }
            return DateInterval(start: thisStart, end: next)
        }
        guard let previous = billingStart(monthsFrom: -1, anchor: anchor, day: day, calendar: calendar), previous < thisStart else {
            return DateInterval(start: today, duration: 86_400)
        }
        return DateInterval(start: previous, end: thisStart)
    }

    /// 锚点所在月往后（或往前）若干个月的结算日 0 点。当月没有这一天就取当月最后一天。
    private static func billingStart(monthsFrom offset: Int, anchor: Date, day: Int, calendar: Calendar) -> Date? {
        guard let firstNoon = calendar.date(byAdding: .month, value: offset, to: anchor),
              let days = calendar.range(of: .day, in: .month, for: firstNoon),
              let noon = calendar.date(byAdding: .day, value: min(day, days.count) - 1, to: firstNoon)
        else { return nil }
        return calendar.startOfDay(for: noon)
    }

    // MARK: - 日期键

    /// 账本里每天那一格的键，当地日期，如 "2026-12-22"。
    static func dayKey(for date: Date, calendar: Calendar = defaultCalendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 只认 dayKey 写出来的样子。键要按字符串比大小，混进别的东西会被算进错的那一期。
    static func isValidDayKey(_ key: String) -> Bool {
        let bytes = Array(key.utf8)
        guard bytes.count == 10, bytes[4] == UInt8(ascii: "-"), bytes[7] == UInt8(ascii: "-") else { return false }
        return bytes.enumerated().allSatisfy { index, byte in
            index == 4 || index == 7 || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
        }
    }

    // MARK: - 记账

    /// 用这一次读到的计数器推进账本：算出和上一次之间的增量，记到 `now` 所在的那一天。
    ///
    /// `readings` 应当只含要记的那一类接口（见 `PlanTracker.trackedCategory`）。
    /// `bootDate` 读不到时传 nil：这时无法判断是否重启过，按没重启处理。
    static func advance(
        _ ledger: PlanLedger,
        readings: [InterfaceCounter],
        bootDate: Date?,
        now: Date,
        calendar: Calendar = defaultCalendar
    ) -> PlanLedger {
        var current: [String: InterfaceCounter] = [:]
        for reading in readings { current[reading.name] = reading }

        var next = ledger
        next.updatedAt = now
        next.bootDate = bootDate ?? ledger.bootDate

        // 第一次：只把读数记成起点。
        guard ledger.trackingSince != nil else {
            next.trackingSince = now
            next.tracks = current.mapValues(track(of:))
            next.daily = pruned(ledger.daily, now: now, calendar: calendar)
            return next
        }

        var added: UInt64 = 0
        if didReboot(ledger: ledger, bootDate: bootDate) {
            // 计数器从开机时清零，现在的读数就是开机以来的全部。重启前最后一段没记到的丢了。
            // 开机前留下的接口读数已经没有意义，整个换掉。
            let window = bootDate.map { now.timeIntervalSince($0) } ?? 0
            for reading in current.values {
                added = added.addingClamped(plausible(reading.bytes.received, window: window))
                added = added.addingClamped(plausible(reading.bytes.sent, window: window))
            }
            next.tracks = current.mapValues(track(of:))
        } else {
            let window = plausibilityWindow(ledger: ledger, bootDate: bootDate, now: now)
            // 暂时不见了的接口不删，回来时接着算。
            var tracks = ledger.tracks
            for reading in current.values {
                if let prior = ledger.tracks[reading.name] {
                    added = added.addingClamped(
                        delta(from: prior.raw.received, prior.width, to: reading.bytes.received, reading.width, window: window)
                    )
                    added = added.addingClamped(
                        delta(from: prior.raw.sent, prior.width, to: reading.bytes.sent, reading.width, window: window)
                    )
                }
                // 没见过的接口只记成起点：它开机以来的流量里有多少是我们没记过的，分不清。
                tracks[reading.name] = track(of: reading)
            }
            next.tracks = tracks
        }

        var daily = ledger.daily
        let key = dayKey(for: now, calendar: calendar)
        daily[key] = (daily[key] ?? 0).addingClamped(added)
        next.daily = pruned(daily, now: now, calendar: calendar)
        return next
    }

    /// 和账本里记的开机时间差出容差以上就是重启过。账本里没有开机时间时（之前读不到），
    /// 上一次记账早于这次开机也说明重启过。
    ///
    /// 只看开机时间变没变不够：系统是用「现在 − 已开机多久」算开机时间的，手动改时间或一次大幅校时
    /// 会让它整体平移，看起来就像重启过，于是把开机以来的流量整个再记一遍。
    /// 真的重启过，上一次记账一定发生在这次开机之前；不满足这一条就不算重启。
    static func didReboot(ledger: PlanLedger, bootDate: Date?) -> Bool {
        guard let bootDate else { return false }
        if let updatedAt = ledger.updatedAt, updatedAt >= bootDate.addingTimeInterval(rebootTolerance) {
            return false
        }
        if let previous = ledger.bootDate {
            return abs(bootDate.timeIntervalSince(previous)) > rebootTolerance
        }
        if let updatedAt = ledger.updatedAt {
            return updatedAt < bootDate.addingTimeInterval(-rebootTolerance)
        }
        return false
    }

    /// 单个方向的增量。
    /// - 两次都是 64 位：变小只能是接口被重置过，增量取当前读数。
    /// - 有一次是 32 位（包括 64 位和 32 位两种读法互相切换）：只比低 32 位，变小按回绕一次算。
    ///   两种读法的低 32 位是同一个数，这样 App 和小组件即使一个读得到 64 位、一个读不到，也能接着算。
    /// - 结果超过间隔内物理上可能的量（10 Gbit/s）就当 0。
    static func delta(
        from previous: UInt64, _ previousWidth: CounterWidth,
        to current: UInt64, _ currentWidth: CounterWidth,
        window: TimeInterval
    ) -> UInt64 {
        let raw: UInt64
        if previousWidth == .bits64, currentWidth == .bits64 {
            raw = current >= previous ? current - previous : current
        } else {
            raw = TrafficMath.counterDelta(from: previous, to: current, width: .bits32) ?? 0
        }
        return plausible(raw, window: window)
    }

    /// 上一次记账到现在的秒数，用来判断增量离不离谱。
    /// 墙上时钟被往回拨过时这个数是负的，退回到「开机以来」；都不行就按 0（放宽到 1 秒的量）。
    private static func plausibilityWindow(ledger: PlanLedger, bootDate: Date?, now: Date) -> TimeInterval {
        if let since = ledger.updatedAt ?? ledger.trackingSince {
            let window = now.timeIntervalSince(since)
            if window > 0 { return window }
        }
        if let bootDate {
            let window = now.timeIntervalSince(bootDate)
            if window > 0 { return window }
        }
        return 0
    }

    private static func plausible(_ bytes: UInt64, window: TimeInterval) -> UInt64 {
        TrafficMath.isPlausible(bytes, interval: max(0, window)) ? bytes : 0
    }

    private static func track(of reading: InterfaceCounter) -> CounterTrack {
        CounterTrack(width: reading.width, raw: reading.bytes, accumulated: reading.bytes)
    }

    /// 只留最近 `retainedDays` 天（含今天），顺便扔掉认不出的键。
    static func pruned(_ daily: [String: UInt64], now: Date, calendar: Calendar = defaultCalendar) -> [String: UInt64] {
        let today = calendar.startOfDay(for: now)
        guard let oldest = calendar.date(byAdding: .day, value: -(retainedDays - 1), to: today) else { return daily }
        let cutoff = dayKey(for: oldest, calendar: calendar)
        return daily.filter { isValidDayKey($0.key) && $0.key >= cutoff }
    }

    // MARK: - 本期用量

    /// 本期用量。
    static func usage(
        plan: DataPlan,
        calibration: PlanCalibration?,
        ledger: PlanLedger,
        now: Date,
        calendar: Calendar = defaultCalendar
    ) -> PlanUsage {
        let cycle = cycle(containing: now, billingDay: plan.billingDay, calendar: calendar)
        let recorded = recordedBytes(in: cycle, ledger: ledger, calendar: calendar)
        let activeCalibration = calibration.flatMap { isValid($0, for: cycle) ? $0 : nil }

        let used: UInt64
        if let activeCalibration {
            used = applying(offset: activeCalibration.offsetBytes, to: recorded)
        } else {
            used = recorded
        }

        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: today, to: cycle.end).day ?? 1
        // 还没开始记账时，本期一点都没记到，从现在算起。
        let trackedFrom = max(cycle.start, ledger.trackingSince ?? now)

        return PlanUsage(
            quota: plan.quotaBytes,
            used: used,
            usedToday: ledger.daily[dayKey(for: now, calendar: calendar)] ?? 0,
            cycleStart: cycle.start,
            cycleEnd: cycle.end,
            daysLeft: max(1, days),
            trackedFrom: trackedFrom,
            isCalibrated: activeCalibration != nil,
            updatedAt: ledger.updatedAt ?? now
        )
    }

    /// 用户说「运营商显示本期已用这么多」：算出要存下来的校准值。
    static func calibration(
        reportedUsed: UInt64,
        plan: DataPlan,
        ledger: PlanLedger,
        now: Date,
        calendar: Calendar = defaultCalendar
    ) -> PlanCalibration {
        let cycle = cycle(containing: now, billingDay: plan.billingDay, calendar: calendar)
        let recorded = recordedBytes(in: cycle, ledger: ledger, calendar: calendar)
        // 两边都不小于 0、都夹在 Int64 范围内，相减不会溢出。
        let offset = Int64(clamping: reportedUsed) - Int64(clamping: recorded)
        return PlanCalibration(cycleStart: cycle.start, offsetBytes: offset)
    }

    /// 校准是否属于这一期。
    static func isValid(_ calibration: PlanCalibration, for cycle: DateInterval) -> Bool {
        abs(calibration.cycleStart.timeIntervalSince(cycle.start)) < calibrationMatchTolerance
    }

    /// 本机在这一期里记到的字节数，不含校准。
    static func recordedBytes(in cycle: DateInterval, ledger: PlanLedger, calendar: Calendar = defaultCalendar) -> UInt64 {
        let startKey = dayKey(for: cycle.start, calendar: calendar)
        let endKey = dayKey(for: cycle.end, calendar: calendar)
        return ledger.daily.reduce(into: UInt64(0)) { sum, entry in
            guard isValidDayKey(entry.key), entry.key >= startKey, entry.key < endKey else { return }
            sum = sum.addingClamped(entry.value)
        }
    }

    /// 本机记的数加上校准值，不小于 0。
    private static func applying(offset: Int64, to recorded: UInt64) -> UInt64 {
        if offset >= 0 { return recorded.addingClamped(UInt64(offset)) }
        let magnitude = offset.magnitude
        return recorded > magnitude ? recorded - magnitude : 0
    }
}

fileprivate extension UInt64 {
    /// 加到顶就停在最大值，不回绕成小数字。
    func addingClamped(_ other: UInt64) -> UInt64 {
        let (sum, overflow) = addingReportingOverflow(other)
        return overflow ? .max : sum
    }
}

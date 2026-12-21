import Foundation
import Testing

struct PlanTrackerTests {
    private let calendar = PlanFixture.calendar()
    private let gb = PlanFixture.gigabyte
    private let t0 = PlanFixture.date(2026, 12, 22, 10)

    private func setUp() -> (store: PlanStore, system: FakeSystem, tracker: PlanTracker) {
        let store = PlanFixture.temporaryStore()
        let system = FakeSystem(now: t0, bootDate: t0.addingTimeInterval(-3_600))
        system.counters = [PlanFixture.reading("pdp_ip0", 1_000, 100)]
        return (store, system, system.tracker(store: store, calendar: calendar))
    }

    private func tearDown(_ store: PlanStore) {
        try? FileManager.default.removeItem(at: store.directory)
    }

    @Test func recordsEvenWithoutAPlan() throws {
        let (store, system, tracker) = setUp()
        defer { tearDown(store) }

        #expect(tracker.refresh() == nil)
        let first = store.loadLedger()
        #expect(first.trackingSince == t0)
        #expect(first.daily.isEmpty)

        system.now = t0.addingTimeInterval(60)
        system.counters = [PlanFixture.reading("pdp_ip0", 3_000, 600)]
        #expect(tracker.refresh() == nil)
        #expect(store.loadLedger().daily == ["2026-12-22": 2_500])
        #expect(tracker.currentUsage() == nil)
    }

    @Test func fullFlow() throws {
        let (store, system, tracker) = setUp()
        defer { tearDown(store) }

        tracker.refresh()
        system.now = t0.addingTimeInterval(60)
        system.counters = [PlanFixture.reading("pdp_ip0", 2_000, 100)]
        tracker.refresh()

        tracker.setPlan(DataPlan(quotaBytes: 30 * gb, billingDay: 1))
        #expect(tracker.settings.plan == DataPlan(quotaBytes: 30 * gb, billingDay: 1))

        system.now = t0.addingTimeInterval(120)
        system.counters = [PlanFixture.reading("pdp_ip0", 2_500, 100)]
        let usage = try #require(tracker.refresh())
        #expect(usage.used == 1_500)
        #expect(usage.usedToday == 1_500)
        #expect(usage.cycleStart == PlanFixture.date(2026, 12, 1))
        #expect(usage.trackedFrom == t0)
        #expect(usage.isPartial)
        #expect(usage.updatedAt == t0.addingTimeInterval(120))

        // currentUsage 不读计数器。
        let reads = system.reads
        #expect(tracker.currentUsage() == usage)
        #expect(system.reads == reads)

        // 校准时先记一笔账，再拿此刻的数算差值。
        system.counters = [PlanFixture.reading("pdp_ip0", 3_500, 100)]
        tracker.calibrate(reportedUsed: 10 * gb)
        let calibration = try #require(tracker.settings.calibration)
        #expect(calibration.offsetBytes == Int64(10 * gb) - 2_500)
        let calibrated = try #require(tracker.currentUsage())
        #expect(calibrated.used == 10 * gb)
        #expect(calibrated.isCalibrated)
        #expect(!calibrated.isPartial)

        system.now = t0.addingTimeInterval(180)
        system.counters = [PlanFixture.reading("pdp_ip0", 4_500, 100)]
        #expect(tracker.refresh()?.used == 10 * gb + 1_000)

        // 只改额度：校准保留。
        tracker.setPlan(DataPlan(quotaBytes: 40 * gb, billingDay: 1))
        #expect(tracker.settings.calibration == calibration)
        #expect(tracker.currentUsage()?.quota == 40 * gb)

        tracker.clearCalibration()
        #expect(tracker.settings.calibration == nil)
        #expect(tracker.currentUsage()?.used == 3_500)

        // 改结算日：校准作废。
        tracker.calibrate(reportedUsed: 5 * gb)
        #expect(tracker.settings.calibration != nil)
        tracker.setPlan(DataPlan(quotaBytes: 40 * gb, billingDay: 15))
        #expect(tracker.settings.calibration == nil)
        #expect(tracker.currentUsage()?.cycleStart == PlanFixture.date(2026, 12, 15))

        // 不再跟踪套餐：设置清掉，账本留着、照记。
        tracker.calibrate(reportedUsed: 5 * gb)
        tracker.setPlan(nil)
        #expect(tracker.settings.plan == nil)
        #expect(tracker.settings.calibration == nil)
        system.now = t0.addingTimeInterval(240)
        system.counters = [PlanFixture.reading("pdp_ip0", 5_000, 100)]
        #expect(tracker.refresh() == nil)
        #expect(store.loadLedger().daily == ["2026-12-22": 4_000])
    }

    @Test func calibrateWithoutPlanDoesNothing() {
        let (store, _, tracker) = setUp()
        defer { tearDown(store) }
        tracker.calibrate(reportedUsed: gb)
        #expect(tracker.settings == PlanSettings())
    }

    @Test func simNames() {
        let (store, _, tracker) = setUp()
        defer { tearDown(store) }
        tracker.setSIMName("  工作卡 ", for: "0000000100000001")
        #expect(tracker.settings.simNames == ["0000000100000001": "工作卡"])
        tracker.setSIMName("   ", for: "0000000100000001")
        #expect(tracker.settings.simNames.isEmpty)
    }

    @Test func survivesRebootBetweenRefreshes() throws {
        let (store, system, tracker) = setUp()
        defer { tearDown(store) }
        tracker.setPlan(DataPlan(quotaBytes: gb, billingDay: 1))
        tracker.refresh()
        system.now = t0.addingTimeInterval(600)
        system.bootDate = t0.addingTimeInterval(300)
        system.counters = [PlanFixture.reading("pdp_ip0", 200, 50)]
        #expect(tracker.refresh()?.used == 250)
    }

    @Test func corruptLedgerStartsOver() throws {
        let (store, system, tracker) = setUp()
        defer { tearDown(store) }
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.directory.appendingPathComponent("ledger.json"))
        #expect(store.loadLedgerChecked() == .corrupt)

        tracker.refresh()
        #expect(store.loadLedger().trackingSince == t0)
        system.now = t0.addingTimeInterval(60)
        system.counters = [PlanFixture.reading("pdp_ip0", 1_500, 100)]
        tracker.refresh()
        #expect(store.loadLedger().daily == ["2026-12-22": 500])
    }

    @Test func unreadableLedgerIsNotOverwritten() throws {
        let (store, _, tracker) = setUp()
        defer { tearDown(store) }
        // 用一个同名目录模拟「文件在、但读不出来」。
        let path = store.directory.appendingPathComponent("ledger.json", isDirectory: true)
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
        #expect(store.loadLedgerChecked() == .unreadable)

        tracker.setPlan(DataPlan(quotaBytes: gb, billingDay: 1))
        let usage = try #require(tracker.refresh())
        #expect(usage.used == 0)
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: path.path, isDirectory: &isDirectory))
        #expect(isDirectory.boolValue)
    }

    @Test func missingLedger() {
        let store = PlanFixture.temporaryStore()
        #expect(store.loadLedgerChecked() == .missing)
    }

    /// 同一进程里多个线程同时记账，每一次读数之间的增量都只记一次。
    @Test func concurrentRefreshesInOneProcessAddUpExactly() async {
        let (store, system, tracker) = setUp()
        defer { tearDown(store) }
        system.counters = [PlanFixture.reading("pdp_ip0", 0)]
        system.setStepPerRead(100)

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<8 {
                group.addTask {
                    for _ in 0..<25 { tracker.refresh() }
                }
            }
        }

        #expect(system.reads == 200)
        // 第一次只记起点，读数是 100；最后一次是 200 × 100。
        #expect(PlanFixture.total(store.loadLedger()) == 199 * 100)
    }

    /// 两个进程（两个各自加锁的 PlanTracker）共用一份文件交替记账。
    @Test func twoTrackersSharingAStoreAddUpExactly() {
        let store = PlanFixture.temporaryStore()
        defer { tearDown(store) }
        let system = FakeSystem(now: t0, bootDate: t0.addingTimeInterval(-3_600))
        system.counters = [PlanFixture.reading("pdp_ip0", 1_000)]
        let app = system.tracker(store: store, calendar: calendar)
        let widget = system.tracker(store: store, calendar: calendar)

        app.refresh()
        for step in 1...10 {
            system.now = t0.addingTimeInterval(Double(step) * 30)
            system.counters = [PlanFixture.reading("pdp_ip0", 1_000 + UInt64(step) * 700)]
            (step.isMultiple(of: 2) ? app : widget).refresh()
        }
        #expect(PlanFixture.total(store.loadLedger()) == 7_000)
    }

    @Test func realCountersOnlyIncludeTrackedCategory() {
        let readings = PlanTracker.readTrackedCounters()
        for reading in readings {
            #expect(InterfaceCategory.of(reading.name) == PlanTracker.trackedCategory, "\(reading.name)")
        }
        if InterfaceCategory.isSimulator {
            #expect(PlanTracker.trackedCategory == .wifi)
            // 模拟器拿 Mac 的网卡顶替，应当读得到、并且收过东西。
            #expect(readings.contains { $0.bytes.received > 0 })
        } else {
            #expect(PlanTracker.trackedCategory == .cellular)
        }
    }

    /// 用真的计数器和开机时间走一遍，只检查不崩、账本自洽。
    @Test func smokeWithRealReaders() throws {
        let store = PlanFixture.temporaryStore()
        defer { tearDown(store) }
        let tracker = PlanTracker(store: store)
        tracker.setPlan(DataPlan(quotaBytes: gb, billingDay: 1))
        _ = tracker.refresh()
        let usage = try #require(tracker.refresh())
        let ledger = store.loadLedger()
        #expect(ledger.trackingSince != nil)
        #expect(ledger.bootDate != nil)
        // 两次 refresh 挨着，增量不可能超过几秒的上限。
        #expect(usage.used <= UInt64(TrafficMath.maxPlausibleBytesPerSecond) * 10)
        if InterfaceCategory.isSimulator { #expect(!ledger.tracks.isEmpty) }
    }
}

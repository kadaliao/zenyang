import Foundation
import Testing

struct PlanAssessorTests {
    private func fine() -> SystemSnapshot {
        var snapshot = SystemSnapshot.preview
        snapshot.battery = BatteryStatus(level: 0.82, state: .unplugged, isLowPowerMode: false)
        return snapshot
    }

    /// 额度 10000 字节，方便按万分比构造。
    private func plan(used: UInt64, quota: UInt64 = 10_000) -> PlanUsage {
        var usage = PlanUsage.preview
        usage.quota = quota
        usage.used = used
        return usage
    }

    private func remarks(used: UInt64, quota: UInt64 = 10_000) -> [Remark] {
        HealthAssessor.assess(fine(), plan: plan(used: used, quota: quota)).remarks
    }

    @Test func noPlanNoRemark() {
        #expect(HealthAssessor.assess(fine(), plan: nil).remarks.isEmpty)
        #expect(HealthAssessor.assess(fine()) == HealthAssessor.assess(fine(), plan: nil))
    }

    @Test func belowNinetyPercentIsFine() {
        #expect(remarks(used: 0).isEmpty)
        #expect(remarks(used: 8_949).isEmpty)
        #expect(HealthAssessor.assess(fine(), plan: .preview).remarks.isEmpty)
    }

    @Test func ninetyPercentIsAttention() {
        // 89.5% 显示成 90%，按显示的数提醒。
        #expect(remarks(used: 8_950) == [Remark(subject: .dataPlan, level: .attention, text: "流量只剩 10%")])
        #expect(remarks(used: 9_000) == [Remark(subject: .dataPlan, level: .attention, text: "流量只剩 10%")])
        #expect(remarks(used: 9_500) == [Remark(subject: .dataPlan, level: .attention, text: "流量只剩 5%")])
        #expect(remarks(used: 9_949) == [Remark(subject: .dataPlan, level: .attention, text: "流量只剩 1%")])
        let verdict = HealthAssessor.assess(fine(), plan: plan(used: 9_200))
        #expect(verdict.level == .attention)
        #expect(verdict.sentence == "还行，流量只剩 8%。")
        #expect(verdict.level(for: .dataPlan) == .attention)
    }

    @Test func hundredPercentIsWarning() {
        // 99.5% 显示成 100%。
        #expect(remarks(used: 9_950) == [Remark(subject: .dataPlan, level: .warning, text: "流量用完了")])
        #expect(remarks(used: 10_000) == [Remark(subject: .dataPlan, level: .warning, text: "流量用完了")])
        #expect(remarks(used: 25_000) == [Remark(subject: .dataPlan, level: .warning, text: "流量用完了")])
        #expect(HealthAssessor.assess(fine(), plan: plan(used: 10_000)).sentence == "不太好，流量用完了。")
    }

    @Test func zeroQuotaSaysNothing() {
        #expect(remarks(used: 0, quota: 0).isEmpty)
        #expect(remarks(used: 5, quota: 0).isEmpty)
    }

    @Test func dataPlanComesAfterOthersOfTheSameLevel() {
        var snapshot = fine()
        snapshot.network.kind = .none
        snapshot.storage = StorageStatus(total: 128_000_000_000, available: 1_000_000_000)
        snapshot.battery = BatteryStatus(level: 0.15, state: .unplugged, isLowPowerMode: false)
        snapshot.device.thermal = .serious
        let verdict = HealthAssessor.assess(snapshot, plan: plan(used: 10_000))
        #expect(verdict.remarks.map(\.subject) == [.network, .storage, .dataPlan, .battery, .thermal])

        let attention = HealthAssessor.assess(snapshot, plan: plan(used: 9_100))
        #expect(attention.remarks.map(\.subject) == [.network, .storage, .battery, .thermal, .dataPlan])
    }

    @Test func dataPlanWarningOutranksBatteryAttention() {
        var snapshot = fine()
        snapshot.battery = BatteryStatus(level: 0.15, state: .unplugged, isLowPowerMode: false)
        let verdict = HealthAssessor.assess(snapshot, plan: plan(used: 10_000))
        #expect(verdict.remarks.map(\.subject) == [.dataPlan, .battery])
        #expect(verdict.sentence == "不太好，流量用完了，电量只剩 15%。")
    }
}

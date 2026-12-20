import Foundation
import Testing

struct HealthAssessorTests {
    /// 从一切正常的预览数据出发，只改要测的那一项。
    private func snapshot(_ change: (inout SystemSnapshot) -> Void = { _ in }) -> SystemSnapshot {
        var snapshot = SystemSnapshot.preview
        snapshot.battery = BatteryStatus(level: 0.82, state: .unplugged, isLowPowerMode: false)
        change(&snapshot)
        return snapshot
    }

    private func battery(_ level: Double?, _ state: BatteryState = .unplugged) -> SystemSnapshot {
        snapshot { $0.battery = BatteryStatus(level: level, state: state, isLowPowerMode: false) }
    }

    private func storage(total: UInt64, available: UInt64) -> SystemSnapshot {
        snapshot { $0.storage = StorageStatus(total: total, available: available) }
    }

    @Test func everythingFineSaysGood() {
        let verdict = HealthAssessor.assess(snapshot())
        #expect(verdict == Verdict(level: .good, headline: "挺好", remarks: []))
        #expect(verdict.sentence == "挺好，没什么要操心的。")
        #expect(HealthAssessor.assess(.preview).level == .good)
    }

    @Test func noNetworkIsWarning() {
        let verdict = HealthAssessor.assess(snapshot { $0.network.kind = .none })
        #expect(verdict.level == .warning)
        #expect(verdict.headline == "不太好")
        #expect(verdict.remarks == [Remark(subject: .network, level: .warning, text: "没有网络")])
        #expect(verdict.sentence == "不太好，没有网络。")
    }

    @Test func otherConnectionKindsAreFine() {
        for kind in [ConnectionKind.wifi, .cellular, .wired, .other] {
            #expect(HealthAssessor.assess(snapshot { $0.network.kind = kind }).remarks.isEmpty, "\(kind)")
        }
    }

    @Test func batteryBelowTenPercentIsWarning() {
        #expect(HealthAssessor.assess(battery(0.09)).remarks == [Remark(subject: .battery, level: .warning, text: "电量只剩 9%")])
        #expect(HealthAssessor.assess(battery(0)).remarks == [Remark(subject: .battery, level: .warning, text: "电量只剩 0%")])
        #expect(HealthAssessor.assess(battery(0.09, .unknown)).level == .warning)
    }

    @Test func batteryBelowTwentyPercentIsAttention() {
        let verdict = HealthAssessor.assess(battery(0.10))
        #expect(verdict.remarks == [Remark(subject: .battery, level: .attention, text: "电量只剩 10%")])
        #expect(verdict.headline == "还行")
        #expect(verdict.sentence == "还行，电量只剩 10%。")
        #expect(HealthAssessor.assess(battery(0.19)).remarks.first?.text == "电量只剩 19%")
    }

    @Test func batteryAtTwentyPercentIsFine() {
        #expect(HealthAssessor.assess(battery(0.20)).remarks.isEmpty)
        // 按显示的整数百分比判断：19.6% 显示成 20%，不提醒。
        #expect(HealthAssessor.assess(battery(0.196)).remarks.isEmpty)
        #expect(HealthAssessor.assess(battery(0.094)).remarks.first?.text == "电量只剩 9%")
    }

    @Test func chargingOrUnknownBatteryIsFine() {
        #expect(HealthAssessor.assess(battery(0.05, .charging)).remarks.isEmpty)
        #expect(HealthAssessor.assess(battery(0.05, .full)).remarks.isEmpty)
        #expect(HealthAssessor.assess(battery(nil)).remarks.isEmpty)
        #expect(HealthAssessor.assess(battery(nil, .unknown)).remarks.isEmpty)
    }

    @Test func thermalLevels() {
        #expect(HealthAssessor.assess(snapshot { $0.device.thermal = .critical }).remarks == [Remark(subject: .thermal, level: .warning, text: "机身过热")])
        #expect(HealthAssessor.assess(snapshot { $0.device.thermal = .serious }).remarks == [Remark(subject: .thermal, level: .attention, text: "机身有点烫")])
        #expect(HealthAssessor.assess(snapshot { $0.device.thermal = .fair }).remarks.isEmpty)
        #expect(HealthAssessor.assess(snapshot { $0.device.thermal = .nominal }).remarks.isEmpty)
    }

    @Test func storageUnderTwoGigabytesIsWarning() {
        let full = Remark(subject: .storage, level: .warning, text: "存储快满了")
        #expect(HealthAssessor.assess(storage(total: 256_000_000_000, available: 1_999_999_999)).remarks == [full])
        // 1 TB 的机器剩 25 GB：超过 2 GB，但不到 3%。
        #expect(HealthAssessor.assess(storage(total: 1_000_000_000_000, available: 25_000_000_000)).remarks == [full])
        #expect(HealthAssessor.assess(storage(total: 64_000_000_000, available: 0)).remarks == [full])
    }

    @Test func storageUnderTenPercentIsAttention() {
        let low = Remark(subject: .storage, level: .attention, text: "存储空间不多了")
        #expect(HealthAssessor.assess(storage(total: 256_000_000_000, available: 12_800_000_000)).remarks == [low])
        #expect(HealthAssessor.assess(storage(total: 1_000_000_000_000, available: 30_000_000_000)).remarks == [low])
        // 刚好 2 GB、刚好 10% 都不算。
        #expect(HealthAssessor.assess(storage(total: 64_000_000_000, available: 2_000_000_000)).remarks == [low])
        #expect(HealthAssessor.assess(storage(total: 256_000_000_000, available: 25_600_000_000)).remarks.isEmpty)
    }

    @Test func unreadableStorageIsIgnored() {
        #expect(HealthAssessor.assess(storage(total: 0, available: 0)).remarks.isEmpty)
    }

    @Test func modesAreNotProblems() {
        let verdict = HealthAssessor.assess(snapshot {
            $0.battery.isLowPowerMode = true
            $0.network.isVPNActive = true
            $0.network.isConstrained = true
            $0.network.isExpensive = true
            $0.memory = MemoryStatus(total: 8_000_000_000, active: 4_000_000_000, wired: 3_000_000_000, compressed: 1_000_000_000)
            $0.cpu.usage = 1
        })
        #expect(verdict.level == .good)
        #expect(verdict.remarks.isEmpty)
    }

    @Test func remarksSortByLevelThenSubject() {
        let verdict = HealthAssessor.assess(snapshot {
            $0.device.thermal = .serious
            $0.battery = BatteryStatus(level: 0.15, state: .unplugged, isLowPowerMode: false)
            $0.storage = StorageStatus(total: 256_000_000_000, available: 1_000_000_000)
            $0.network.kind = .none
        })
        #expect(verdict.remarks.map(\.subject) == [.network, .storage, .battery, .thermal])
        #expect(verdict.remarks.map(\.level) == [.warning, .warning, .attention, .attention])
        #expect(verdict.level == .warning)
        #expect(verdict.sentence == "不太好，没有网络，存储快满了。")
    }

    @Test func sameLevelKeepsSubjectOrder() {
        let verdict = HealthAssessor.assess(snapshot {
            $0.storage = StorageStatus(total: 256_000_000_000, available: 20_000_000_000)
            $0.device.thermal = .serious
            $0.battery = BatteryStatus(level: 0.18, state: .unplugged, isLowPowerMode: false)
        })
        #expect(verdict.remarks.map(\.subject) == [.battery, .thermal, .storage])
        #expect(verdict.headline == "还行")
        #expect(verdict.sentence == "还行，电量只剩 18%，机身有点烫。")
    }

    @Test func warningOutranksEarlierSubjectAttention() {
        let verdict = HealthAssessor.assess(snapshot {
            $0.battery = BatteryStatus(level: 0.15, state: .unplugged, isLowPowerMode: false)
            $0.device.thermal = .critical
        })
        #expect(verdict.remarks.map(\.subject) == [.thermal, .battery])
    }
}

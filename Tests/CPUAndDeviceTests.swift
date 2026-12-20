import Foundation
import Testing
import UIKit

struct CPUMathTests {
    @Test func usageFromTickDifference() throws {
        let before = [CoreTicks(user: 100, system: 50, idle: 800, nice: 0), CoreTicks(user: 0, system: 0, idle: 0, nice: 0)]
        let after = [CoreTicks(user: 160, system: 70, idle: 820, nice: 20), CoreTicks(user: 0, system: 0, idle: 100, nice: 0)]
        let usage = try #require(CPUMath.usage(from: before, to: after))
        // 核心 0：忙 100 / 共 120；核心 1：忙 0 / 共 100；整机 100 / 220。
        #expect(abs(usage.perCore[0] - 100.0 / 120.0) < 1e-9)
        #expect(usage.perCore[1] == 0)
        #expect(abs(usage.overall - 100.0 / 220.0) < 1e-9)
    }

    @Test func tickCounterWrapIsHandled() throws {
        let before = [CoreTicks(user: UInt32.max - 9, system: 0, idle: UInt32.max - 9, nice: 0)]
        let after = [CoreTicks(user: 10, system: 0, idle: 10, nice: 0)]
        let usage = try #require(CPUMath.usage(from: before, to: after))
        #expect(usage.overall == 0.5)
        #expect(usage.perCore == [0.5])
    }

    @Test func mismatchedOrEmptyOrIdleGivesNil() {
        let one = [CoreTicks(user: 1, system: 1, idle: 1, nice: 1)]
        #expect(CPUMath.usage(from: one, to: one + one) == nil)
        #expect(CPUMath.usage(from: [], to: []) == nil)
        #expect(CPUMath.usage(from: one, to: one) == nil)
    }

    @Test func coreWithNoTicksCountsAsIdle() throws {
        let before = [CoreTicks(user: 0, system: 0, idle: 0, nice: 0), CoreTicks(user: 0, system: 0, idle: 0, nice: 0)]
        let after = [CoreTicks(user: 50, system: 0, idle: 50, nice: 0), CoreTicks(user: 0, system: 0, idle: 0, nice: 0)]
        let usage = try #require(CPUMath.usage(from: before, to: after))
        #expect(usage.perCore == [0.5, 0])
        #expect(usage.overall == 0.5)
    }
}

struct DeviceInfoTests {
    @Test func modelTableCoversRecentPhones() {
        #expect(DeviceModelTable.name(for: "iPhone12,1") == "iPhone 11")
        #expect(DeviceModelTable.name(for: "iPhone12,8") == "iPhone SE（第二代）")
        #expect(DeviceModelTable.name(for: "iPhone14,6") == "iPhone SE（第三代）")
        #expect(DeviceModelTable.name(for: "iPhone15,2") == "iPhone 14 Pro")
        #expect(DeviceModelTable.name(for: "iPhone16,2") == "iPhone 15 Pro Max")
        #expect(DeviceModelTable.name(for: "iPhone17,1") == "iPhone 16 Pro")
        #expect(DeviceModelTable.name(for: "iPhone17,5") == "iPhone 16e")
        #expect(DeviceModelTable.name(for: "iPhone18,4") == "iPhone Air")
        #expect(DeviceModelTable.name(for: "iPhone19,2") == "iPhone 18 Pro")
        #expect(DeviceModelTable.name(for: "iPhone19,4") == "iPhone Duo")
    }

    @Test func modelTableHasNoDuplicateNames() {
        let names = Array(DeviceModelTable.names.values)
        #expect(Set(names).count == names.count)
        #expect(DeviceModelTable.names.keys.allSatisfy { $0.hasPrefix("iPhone") })
    }

    @Test func unknownIdentifierFallsBackToItself() {
        #expect(DeviceModelTable.name(for: "iPhone99,9") == "iPhone99,9")
        #expect(DeviceModelTable.name(for: "arm64") == "arm64")
    }

    @Test func simulatorReadsIdentifierFromEnvironment() {
        #expect(DeviceInfo.modelIdentifier(simulator: true, environment: ["SIMULATOR_MODEL_IDENTIFIER": "iPhone17,3"]) == "iPhone17,3")
        // 环境变量缺失时退回 hw.machine，至少不是空的。
        #expect(!DeviceInfo.modelIdentifier(simulator: true, environment: [:]).isEmpty)
    }

    @Test func systemVersionText() {
        #expect(DeviceInfo.systemVersion(OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 0)) == "iOS 27.2")
        #expect(DeviceInfo.systemVersion(OperatingSystemVersion(majorVersion: 18, minorVersion: 0, patchVersion: 1)) == "iOS 18.0.1")
    }

    @Test func bootDateFromTimeval() {
        #expect(DeviceInfo.bootDate(seconds: 1_797_526_400, microseconds: 500_000) == Date(timeIntervalSince1970: 1_797_526_400.5))
        #expect(DeviceInfo.bootDate(seconds: 0, microseconds: 0) == nil)
        #expect(DeviceInfo.bootDate(seconds: -5, microseconds: 0) == nil)
        #expect(DeviceInfo.bootDate(seconds: 100, microseconds: 2_000_000) == nil)
    }

    @Test func thermalMapping() {
        #expect(DeviceInfo.thermal(.nominal) == .nominal)
        #expect(DeviceInfo.thermal(.fair) == .fair)
        #expect(DeviceInfo.thermal(.serious) == .serious)
        #expect(DeviceInfo.thermal(.critical) == .critical)
    }
}

struct BatteryMappingTests {
    @Test func levelMapping() {
        #expect(BatteryMapping.level(fromRaw: -1) == nil)
        #expect(BatteryMapping.level(fromRaw: .nan) == nil)
        #expect(BatteryMapping.level(fromRaw: 0) == 0)
        #expect(BatteryMapping.level(fromRaw: 0.5) == 0.5)
        #expect(BatteryMapping.level(fromRaw: 1.2) == 1)
    }

    @Test func stateMapping() {
        #expect(BatteryMapping.state(from: .unknown) == .unknown)
        #expect(BatteryMapping.state(from: .unplugged) == .unplugged)
        #expect(BatteryMapping.state(from: .charging) == .charging)
        #expect(BatteryMapping.state(from: .full) == .full)
    }
}

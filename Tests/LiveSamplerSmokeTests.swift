import Darwin
import Foundation
import Testing

/// 直接读系统的部分。在模拟器上跑，看到的多是这台 Mac 的数据，只检查「读得到、不离谱」。
@Suite(.serialized)
struct LiveSamplerSmokeTests {
    private func expectSane(_ rate: NetworkRate?) {
        guard let rate else {
            Issue.record("速率为 nil")
            return
        }
        for value in [rate.download, rate.upload] {
            #expect(value.isFinite)
            #expect(value >= 0)
            #expect(value <= TrafficMath.maxPlausibleBytesPerSecond)
        }
    }

    @Test func firstSampleHasNoRates() {
        let snapshot = LiveSystemSampler().sample()
        #expect(snapshot.traffic.rate == nil)
        #expect(snapshot.traffic.deltaSinceLastSample == nil)
        #expect(snapshot.cpu.usage == nil)
        #expect(snapshot.cpu.perCoreUsage.isEmpty)
        #expect(snapshot.cpu.coreCount > 0)
    }

    @Test func secondSampleHasRatesAndSaneValues() async throws {
        let sampler = LiveSystemSampler()
        _ = sampler.sample()
        try await Task.sleep(for: .seconds(1))
        let snapshot = sampler.sample()

        expectSane(snapshot.traffic.rate)
        #expect(snapshot.traffic.deltaSinceLastSample != nil)
        // 模拟器把 Mac 的 en* 算进 Wi-Fi，开机以来肯定收过东西。
        #expect(snapshot.traffic.wifiSinceBoot.received > 0)

        let usage = try #require(snapshot.cpu.usage)
        #expect((0...1).contains(usage))
        #expect(snapshot.cpu.perCoreUsage.count == snapshot.cpu.coreCount)
        #expect(snapshot.cpu.perCoreUsage.allSatisfy { (0...1).contains($0) })

        #expect(snapshot.memory.total > 0)
        #expect(snapshot.memory.used > 0)
        #expect(snapshot.memory.used <= snapshot.memory.total)

        #expect(snapshot.storage.total > 0)
        #expect(snapshot.storage.total >= snapshot.storage.available)

        #expect(!snapshot.device.modelIdentifier.isEmpty)
        #expect(snapshot.device.modelIdentifier != "arm64")
        #expect(!snapshot.device.modelName.isEmpty)
        #expect(snapshot.device.systemVersion.hasPrefix("iOS "))
        let boot = try #require(snapshot.device.bootDate)
        #expect(boot < Date())

        // 这台 Mac 是联网的。
        #expect(snapshot.network.kind != .none)
        #expect(snapshot.network.ipv4Address != nil || snapshot.network.ipv6Address != nil)
        if let ipv6 = snapshot.network.ipv6Address { #expect(!ipv6.lowercased().hasPrefix("fe80")) }
        #expect(snapshot.network.radioTechnology == nil || snapshot.network.kind == .cellular)

        if let level = snapshot.battery.level { #expect((0...1).contains(level)) }

        // 结论规则在真数据上也能跑。
        _ = HealthAssessor.assess(snapshot)
    }

    @Test func widgetFlowOffMainThread() async throws {
        // 小组件的用法：新建 → 立刻采样 → 等 1 秒 → 再采样。在后台线程上做。
        let snapshot = await Task.detached {
            await LiveSystemSampler().measure(over: .seconds(1))
        }.value
        expectSane(snapshot.traffic.rate)
        #expect(snapshot.cpu.usage != nil)
        #expect(snapshot.network.kind != .none)
        if let level = snapshot.battery.level { #expect((0...1).contains(level)) }
    }

    @Test func rapidSamplesKeepPreviousRate() {
        let sampler = LiveSystemSampler()
        _ = sampler.sample()
        usleep(200_000)
        let second = sampler.sample()
        let third = sampler.sample()
        expectSane(second.traffic.rate)
        // 间隔不到 50 毫秒，沿用上一次的速率。
        #expect(third.traffic.rate == second.traffic.rate)
        #expect(third.traffic.deltaSinceLastSample != nil)
        #expect(third.cpu.usage == second.cpu.usage)
    }

    @Test func concurrentSamplingIsSafe() async {
        let sampler = LiveSystemSampler()
        _ = sampler.sample()
        let rates = await withTaskGroup(of: NetworkRate?.self) { group in
            for _ in 0..<16 {
                group.addTask {
                    try? await Task.sleep(for: .milliseconds(Int.random(in: 0...300)))
                    return sampler.sample().traffic.rate
                }
            }
            var all: [NetworkRate?] = []
            for await rate in group { all.append(rate) }
            return all
        }
        #expect(rates.count == 16)
        for rate in rates { expectSane(rate) }
    }

    @Test func sixtyFourBitCountersAgreeWithGetifaddrs() throws {
        // 校验手写的 ifmibdata 偏移：64 位读数的低 32 位应当和 getifaddrs 的读数几乎一样（两次读之间还在收发）。
        let scan = InterfaceReader.scan()
        var compared = 0
        for (name, narrow) in scan.counters32 where InterfaceCategory.of(name) != .ignored && narrow.received > 0 {
            let wide = try #require(InterfaceReader.counter64(for: name), "\(name)")
            let low = wide.received & 0xFFFF_FFFF
            let drift = min(
                TrafficMath.counterDelta(from: narrow.received, to: low, width: .bits32) ?? .max,
                TrafficMath.counterDelta(from: low, to: narrow.received, width: .bits32) ?? .max
            )
            #expect(drift < 50_000_000, "\(name)")
            #expect(wide.received >= narrow.received, "\(name)")
            compared += 1
        }
        #expect(compared > 0)
        #expect(InterfaceReader.counter64(for: "no_such_if0") == nil)
    }

    @Test func countersOnlyCoverIncludedInterfaces() {
        let scan = InterfaceReader.scan()
        let readings = InterfaceReader.counters(fallback: scan) { InterfaceCategory.of($0) != .ignored }
        #expect(!readings.isEmpty)
        #expect(readings.allSatisfy { InterfaceCategory.of($0.name) != .ignored })
        // 模拟器上 sysctl 能读到，应当全是 64 位。
        #expect(readings.allSatisfy { $0.width == .bits64 })
    }

    @Test func memoryAndStorageReaders() throws {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let memory = MemoryReader.read(host: host)
        #expect(memory.total == ProcessInfo.processInfo.physicalMemory)
        #expect(memory.active > 0)
        #expect(memory.wired > 0)
        let ticks = try #require(CPUReader.readTicks(host: host))
        #expect(!ticks.isEmpty)
        let storage = try #require(StorageReader.read())
        #expect(storage.total >= storage.available)
        #expect(storage.available > 0)
    }

    @Test func vpnProbeDoesNotCrash() {
        // 模拟器上反映的是 Mac 的代理设置，开没开 VPN 都可能，只要能读出来。
        _ = VPNDetection.isActive(scopedInterfaceNames: VPNDetection.scopedInterfaceNames())
    }
}

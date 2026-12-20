import Foundation
import Testing

struct InterfaceCategoryTests {
    @Test func deviceCountsOnlyEn0AndPdpIp() {
        #expect(InterfaceCategory.of("en0", simulator: false) == .wifi)
        #expect(InterfaceCategory.of("pdp_ip0", simulator: false) == .cellular)
        #expect(InterfaceCategory.of("pdp_ip3", simulator: false) == .cellular)
        for name in ["en1", "en2", "lo0", "utun0", "utun4", "ipsec0", "awdl0", "llw0", "bridge100", "ap1", "anpi0", "gif0", "stf0"] {
            #expect(InterfaceCategory.of(name, simulator: false) == .ignored, "\(name)")
        }
    }

    @Test func simulatorCountsEveryEthernetAsWiFi() {
        #expect(InterfaceCategory.of("en0", simulator: true) == .wifi)
        #expect(InterfaceCategory.of("en1", simulator: true) == .wifi)
        #expect(InterfaceCategory.of("en10", simulator: true) == .wifi)
        #expect(InterfaceCategory.of("pdp_ip0", simulator: true) == .cellular)
        for name in ["lo0", "utun3", "bridge0", "awdl0", "llw0", "ap1"] {
            #expect(InterfaceCategory.of(name, simulator: true) == .ignored, "\(name)")
        }
    }
}

struct CounterDeltaTests {
    @Test func sixtyFourBitCounterNeverWraps() {
        #expect(TrafficMath.counterDelta(from: 100, to: 350, width: .bits64) == 250)
        #expect(TrafficMath.counterDelta(from: 7, to: 7, width: .bits64) == 0)
        #expect(TrafficMath.counterDelta(from: 5_000_000_000, to: 9_000_000_000, width: .bits64) == 4_000_000_000)
        // 变小只能是被重置。
        #expect(TrafficMath.counterDelta(from: 9_000_000_000, to: 1_000, width: .bits64) == nil)
    }

    @Test func thirtyTwoBitCounterWrapsAt4GB() {
        #expect(TrafficMath.counterDelta(from: 100, to: 350, width: .bits32) == 250)
        #expect(TrafficMath.counterDelta(from: 0xFFFF_FF00, to: 0x100, width: .bits32) == 0x200)
        #expect(TrafficMath.counterDelta(from: 0xFFFF_FFFF, to: 0, width: .bits32) == 1)
        // 超出 32 位的部分不参与计算。
        #expect(TrafficMath.counterDelta(from: 0x1_0000_0010, to: 0x20, width: .bits32) == 0x10)
    }

    @Test func plausibilityAllowsUpTo10GbitPerSecond() {
        #expect(TrafficMath.isPlausible(1_250_000_000, interval: 1))
        #expect(!TrafficMath.isPlausible(1_250_000_001, interval: 1))
        #expect(TrafficMath.isPlausible(2_400_000_000, interval: 2))
        // 不足 1 秒按 1 秒算上限。
        #expect(TrafficMath.isPlausible(1_000_000_000, interval: 0.1))
        #expect(!TrafficMath.isPlausible(1, interval: -1))
        #expect(!TrafficMath.isPlausible(1, interval: .nan))
        #expect(!TrafficMath.isPlausible(1, interval: .infinity))
    }

    @Test func resetThirtyTwoBitCounterCountsAsZero() {
        // 从 100 MB 掉到 1 MB：按回绕算是约 4.1 GB/秒，不可能，当成计数器被重置。
        #expect(TrafficMath.sanitizedDelta(from: 100_000_000, to: 1_000_000, width: .bits32, interval: 1) == 0)
        #expect(TrafficMath.sanitizedDelta(from: 0xFFFF_FF00, to: 0x100, width: .bits32, interval: 1) == 0x200)
        #expect(TrafficMath.sanitizedDelta(from: 9_000, to: 1_000, width: .bits64, interval: 1) == 0)
        #expect(TrafficMath.sanitizedDelta(from: 0, to: 5_000_000_000, width: .bits64, interval: 1) == 0)
    }
}

struct CounterAdvanceTests {
    private func counter(_ name: String, _ received: UInt64, _ sent: UInt64, _ width: CounterWidth = .bits64) -> InterfaceCounter {
        InterfaceCounter(name: name, bytes: ByteCounts(received: received, sent: sent), width: width)
    }

    @Test func newInterfaceContributesNoDelta() {
        let result = TrafficMath.advance([:], with: [counter("en0", 5_000, 700)], interval: 1)
        #expect(result.deltas["en0"] == .zero)
        #expect(result.tracks["en0"]?.accumulated == ByteCounts(received: 5_000, sent: 700))
    }

    @Test func normalAdvance() {
        let first = TrafficMath.advance([:], with: [counter("en0", 1_000, 100), counter("pdp_ip0", 50, 5)], interval: 0)
        let second = TrafficMath.advance(first.tracks, with: [counter("en0", 4_000, 600), counter("pdp_ip0", 50, 5)], interval: 1)
        #expect(second.deltas["en0"] == ByteCounts(received: 3_000, sent: 500))
        #expect(second.deltas["pdp_ip0"] == .zero)
        #expect(second.tracks["en0"]?.accumulated == ByteCounts(received: 4_000, sent: 600))
    }

    @Test func thirtyTwoBitWrapKeepsSinceBootGrowing() {
        let tracks = ["en0": CounterTrack(
            width: .bits32,
            raw: ByteCounts(received: 0xFFFF_FFF0, sent: 10),
            accumulated: ByteCounts(received: 0xFFFF_FFF0, sent: 10)
        )]
        let result = TrafficMath.advance(tracks, with: [counter("en0", 0x10, 20, .bits32)], interval: 1)
        #expect(result.deltas["en0"] == ByteCounts(received: 0x20, sent: 10))
        #expect(result.tracks["en0"]?.accumulated == ByteCounts(received: 0x1_0000_0010, sent: 20))
        #expect(result.tracks["en0"]?.raw == ByteCounts(received: 0x10, sent: 20))
    }

    @Test func resetSixtyFourBitCounterGivesZeroDelta() {
        let first = TrafficMath.advance([:], with: [counter("pdp_ip0", 9_000_000, 1_000_000)], interval: 0)
        let second = TrafficMath.advance(first.tracks, with: [counter("pdp_ip0", 300, 200)], interval: 1)
        #expect(second.deltas["pdp_ip0"] == .zero)
        #expect(second.tracks["pdp_ip0"]?.accumulated == ByteCounts(received: 300, sent: 200))
        let third = TrafficMath.advance(second.tracks, with: [counter("pdp_ip0", 1_300, 400)], interval: 1)
        #expect(third.deltas["pdp_ip0"] == ByteCounts(received: 1_000, sent: 200))
    }

    @Test func widthSwitchGivesZeroDeltaAndKeepsTotals() {
        let first = TrafficMath.advance([:], with: [counter("en0", 6_000_000_000, 1_000)], interval: 0)
        let narrowed = TrafficMath.advance(first.tracks, with: [counter("en0", 1_705_032_704, 1_000, .bits32)], interval: 1)
        #expect(narrowed.deltas["en0"] == .zero)
        // 退回 32 位后「开机以来」不倒退。
        #expect(narrowed.tracks["en0"]?.accumulated == ByteCounts(received: 6_000_000_000, sent: 1_000))
        let widened = TrafficMath.advance(narrowed.tracks, with: [counter("en0", 6_000_000_500, 1_000)], interval: 1)
        #expect(widened.deltas["en0"] == .zero)
        #expect(widened.tracks["en0"]?.accumulated == ByteCounts(received: 6_000_000_500, sent: 1_000))
    }

    @Test func vanishedInterfaceIsDropped() {
        let first = TrafficMath.advance([:], with: [counter("en0", 1, 1), counter("pdp_ip1", 2, 2)], interval: 0)
        let second = TrafficMath.advance(first.tracks, with: [counter("en0", 1, 1)], interval: 1)
        #expect(second.tracks["pdp_ip1"] == nil)
        #expect(second.deltas.keys.sorted() == ["en0"])
    }
}

struct RateTests {
    @Test func rateIsBytesOverSeconds() {
        let rate = TrafficMath.rate(ByteCounts(received: 2_000_000, sent: 30_000), interval: 2)
        #expect(rate == NetworkRate(download: 1_000_000, upload: 15_000))
    }

    @Test func tooShortOrBrokenIntervalGivesNil() {
        #expect(TrafficMath.rate(ByteCounts(received: 1_000, sent: 1_000), interval: 0.049) == nil)
        #expect(TrafficMath.rate(ByteCounts(received: 1_000, sent: 1_000), interval: 0) == nil)
        #expect(TrafficMath.rate(ByteCounts(received: 1_000, sent: 1_000), interval: -1) == nil)
        #expect(TrafficMath.rate(ByteCounts(received: 1_000, sent: 1_000), interval: .nan) == nil)
        #expect(TrafficMath.rate(ByteCounts(received: 1_000, sent: 1_000), interval: 0.05) != nil)
    }

    @Test func totalsGroupByCategory() {
        let values: [String: ByteCounts] = [
            "en0": ByteCounts(received: 10, sent: 1),
            "en1": ByteCounts(received: 20, sent: 2),
            "pdp_ip0": ByteCounts(received: 100, sent: 10),
            "pdp_ip1": ByteCounts(received: 200, sent: 20),
            "utun3": ByteCounts(received: 999, sent: 999),
        ]
        #expect(TrafficMath.total(values, in: .wifi, simulator: false) == ByteCounts(received: 10, sent: 1))
        #expect(TrafficMath.total(values, in: .wifi, simulator: true) == ByteCounts(received: 30, sent: 3))
        #expect(TrafficMath.total(values, in: .cellular, simulator: false) == ByteCounts(received: 300, sent: 30))
    }
}

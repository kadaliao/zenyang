import Foundation
import Testing

struct FormatTests {
    @Test func rateKeepsThreeSignificantDigits() {
        #expect(Format.rate(0) == .init(value: "0", unit: "B/s"))
        #expect(Format.rate(512) == .init(value: "512", unit: "B/s"))
        #expect(Format.rate(1536) == .init(value: "1.50", unit: "KB/s"))
        #expect(Format.rate(12.4 * 1024 * 1024) == .init(value: "12.4", unit: "MB/s"))
        #expect(Format.rate(320 * 1024) == .init(value: "320", unit: "KB/s"))
    }

    @Test func rateNeverShowsFourDigits() {
        // 1000 KB/s 进到 MB/s，而不是显示成四位数。
        #expect(Format.rate(1000 * 1024) == .init(value: "0.98", unit: "MB/s"))
        #expect(Format.rate(999.4) == .init(value: "999", unit: "B/s"))
        #expect(Format.rate(999.6) == .init(value: "0.98", unit: "KB/s"))
    }

    @Test func rateClampsNegativeInput() {
        #expect(Format.rate(-5) == .init(value: "0", unit: "B/s"))
    }

    @Test func bytesUsesRequestedBase() {
        #expect(Format.bytes(8 * 1024 * 1024 * 1024) == .init(value: "8.00", unit: "GB"))
        #expect(Format.bytes(256_000_000_000, base: .decimal) == .init(value: "256", unit: "GB"))
        #expect(Format.bytes(68_400_000_000, base: .decimal) == .init(value: "68.4", unit: "GB"))
    }

    @Test func percentRoundsAndClamps() {
        #expect(Format.percent(0.824) == "82%")
        #expect(Format.percent(1.4) == "100%")
        #expect(Format.percent(-0.2) == "0%")
    }

    @Test func durationUsesTwoLargestUnits() {
        #expect(Format.duration(273_600) == "3 天 4 小时")
        #expect(Format.duration(86_400) == "1 天")
        #expect(Format.duration(5 * 3600 + 12 * 60) == "5 小时 12 分钟")
        #expect(Format.duration(125) == "2 分钟")
        #expect(Format.duration(20) == "不到 1 分钟")
    }
}

struct VerdictTests {
    @Test func sentenceWithoutRemarks() {
        let verdict = Verdict(level: .good, headline: "挺好", remarks: [])
        #expect(verdict.sentence == "挺好，没什么要操心的。")
        #expect(verdict.level(for: .battery) == .good)
    }

    @Test func sentenceCarriesAtMostTwoRemarks() {
        let verdict = Verdict(
            level: .warning,
            headline: "不太好",
            remarks: [
                Remark(subject: .network, level: .warning, text: "没有网络"),
                Remark(subject: .battery, level: .attention, text: "电量只剩 18%"),
                Remark(subject: .storage, level: .attention, text: "存储空间不多了"),
            ]
        )
        #expect(verdict.sentence == "不太好，没有网络，电量只剩 18%。")
        #expect(verdict.level(for: .network) == .warning)
        #expect(verdict.level(for: .storage) == .attention)
        #expect(verdict.level(for: .cpu) == .good)
    }
}

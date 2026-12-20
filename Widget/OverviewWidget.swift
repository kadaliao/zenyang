import SwiftUI
import WidgetKit

/// 「状态总览」小组件：中号。左边是结论和网速，右边是四项读数。
struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "zenyang.overview", provider: SnapshotProvider()) { entry in
            OverviewView(entry: entry)
        }
        .configurationDisplayName("状态总览")
        .description("手机现在怎样：一句结论，加上网速、电量、处理器、内存和存储。点刷新可以马上重测。")
        .supportedFamilies([.systemMedium])
    }
}

// 中号内容区最小约 306 × 126 pt（338 × 158 减去两边各 16 pt 边距）。
//
// 左栏定宽 132 pt：最宽的是页脚「蜂窝 5G 14:32 测得」11 pt 约 98 pt + 刷新按钮 24 pt；
// 下行「0.98 MB/s」30 pt 约 90 pt。放不下页脚时退成只写时间（ViewThatFits）。
// 纵向：结论 28 + 下行 35 + 上行 20 + 页脚 24，约 107 pt。
//
// 右栏拿剩下的约 149–175 pt：名称定宽 38、百分比定宽 36、两段间距 12，比例条至少 63 pt。
// 名称和百分比列定宽，四根比例条起点和长度都一样，上下一比就知道谁高。
struct OverviewView: View {
    let entry: SnapshotEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let tone = Tone(mode: renderingMode)
        HStack(spacing: 0) {
            summary(tone: tone)
                .frame(width: 132, alignment: .leading)
            Rectangle()
                .fill(tone.track)
                .frame(width: 1)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            gauges(tone: tone)
        }
        .zenyangBackground(for: family)
    }

    // MARK: 左栏

    private func summary(tone: Tone) -> some View {
        let snapshot = entry.snapshot
        let verdict = entry.verdict
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                // 结论词永远是墨色，不随级别变色。
                Text(verdict.headline)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(tone.ink)
                    .lineLimit(1)
                    .fixedSize()
                // 结论词旁边带上最要紧的一条说法，不然「不太好」却看不出哪里不好
                // （比如过热，右栏没有对应的行）。
                if let remark = verdict.remarks.first {
                    Text(remark.text)
                        .font(.system(size: 11))
                        .foregroundStyle(tone.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 2)
            RateLine(direction: .down, bytesPerSecond: snapshot.traffic.rate?.download,
                     numberSize: 30, unitSize: 12, arrowSize: 12, tone: tone)
            RateLine(direction: .up, bytesPerSecond: snapshot.traffic.rate?.upload,
                     numberSize: 17, unitSize: 11, arrowSize: 10, tone: tone)
                .padding(.top, 1)
            Spacer(minLength: 2)
            HStack(spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    footer(tone: tone, withSuffix: true)
                    footer(tone: tone, withSuffix: false)
                }
                Spacer(minLength: 0)
                RefreshButton(tone: tone)
                    .padding(.trailing, -6)
            }
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
    }

    private func footer(tone: Tone, withSuffix: Bool) -> some View {
        let snapshot = entry.snapshot
        let networkLevel = entry.verdict.level(for: .network)
        return HStack(spacing: 6) {
            Text(snapshot.network.widgetLabel)
                .foregroundStyle(tone.emphasis(networkLevel, else: tone.inkSecondary))
                .widgetAccentable(networkLevel > .good)
            Text(withSuffix ? "\(snapshot.measuredClock) 测得" : snapshot.measuredClock)
                .foregroundStyle(tone.inkSecondary)
        }
        .font(.system(size: 11))
        .lineLimit(1)
        .fixedSize()
    }

    // MARK: 右栏

    private struct Gauge {
        let subject: Remark.Subject
        let name: String
        let fraction: Double?
    }

    private func gauges(tone: Tone) -> some View {
        let snapshot = entry.snapshot
        let rows = [
            Gauge(subject: .battery, name: "电量", fraction: snapshot.battery.level),
            Gauge(subject: .cpu, name: "处理器", fraction: snapshot.cpu.usage),
            Gauge(subject: .memory, name: "内存",
                  fraction: snapshot.memory.total > 0 ? snapshot.memory.usedFraction : nil),
            Gauge(subject: .storage, name: "存储",
                  fraction: snapshot.storage.total > 0 ? snapshot.storage.usedFraction : nil),
        ]
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, gauge in
                if index > 0 { Spacer(minLength: 0) }
                gaugeRow(gauge, tone: tone)
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func gaugeRow(_ gauge: Gauge, tone: Tone) -> some View {
        let level = entry.verdict.level(for: gauge.subject)
        let percent = gauge.fraction.map(Format.percent) ?? "—"
        return HStack(spacing: 6) {
            Text(gauge.name)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tone.emphasis(level, else: tone.inkSecondary))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 38, alignment: .leading)
            Text(percent)
                .font(Typeface.numeral(17))
                .foregroundStyle(tone.emphasis(level, else: tone.ink))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 36, alignment: .trailing)
                .invalidatableContent()
            RatioBar(
                fraction: gauge.fraction,
                fill: tone.emphasis(level, else: tone.ink),
                track: tone.track
            )
        }
        // 着色模式下，有问题的整行进强调色那一组，和正常行区分开。
        .widgetAccentable(level > .good)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(gauge.name)，\(gauge.fraction == nil ? "读不到" : percent)")
    }
}

#Preview("中号", as: .systemMedium) {
    OverviewWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewLongest
    SnapshotEntry.previewTrouble
}

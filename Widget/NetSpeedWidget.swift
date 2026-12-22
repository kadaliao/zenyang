import SwiftUI
import WidgetKit

/// 「网速」小组件：主屏小号，锁屏矩形、圆形、单行。
struct NetSpeedWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.netSpeed, provider: SnapshotProvider(interval: 5 * 60)) { entry in
            NetSpeedView(entry: entry)
        }
        .configurationDisplayName("网速")
        .description("看一眼现在的下载和上传速度，连的是哪种网络。会自动更新，多久一次由系统决定，点刷新可以马上重测。")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct NetSpeedView: View {
    let entry: SnapshotEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let tone = Tone(mode: renderingMode)
        Group {
            switch family {
            case .accessoryRectangular: NetSpeedRectangular(entry: entry, tone: tone)
            case .accessoryCircular: NetSpeedCircular(entry: entry, tone: tone)
            case .accessoryInline: NetSpeedInline(entry: entry)
            default: NetSpeedSmall(entry: entry, tone: tone)
            }
        }
        .zenyangBackground(for: family)
    }
}

// MARK: - 小号

// 小号内容区最窄约 126 pt 见方（158 pt 的小组件减去两边各 16 pt 边距）。
// 横向最长一行是下行：箭头约 13 + 「0.98」40 pt 压缩体约 58 + 「MB/s」13 pt 约 30，加间距约 110 pt。
// 纵向：标题行 24 + 下行 47 + 上行 20 + 时间 13 + 间距 8，约 112 pt。
// 两个方向都有余量，数字另有 minimumScaleFactor 兜底。
private struct NetSpeedSmall: View {
    let entry: SnapshotEntry
    let tone: Tone

    var body: some View {
        let snapshot = entry.snapshot
        let networkLevel = entry.verdict.level(for: .network)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(snapshot.network.widgetLabel)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tone.emphasis(networkLevel, else: tone.inkSecondary))
                    .widgetAccentable(networkLevel > .good)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                RefreshButton(tone: tone)
                    // 让图标的右上角贴着内容边缘，视觉上和左边的文字对齐。
                    .padding(.trailing, -6)
            }
            Spacer(minLength: 0)
            RateLine(direction: .down, bytesPerSecond: snapshot.traffic.rate?.download,
                     numberSize: 40, unitSize: 13, arrowSize: 14, tone: tone)
            RateLine(direction: .up, bytesPerSecond: snapshot.traffic.rate?.upload,
                     numberSize: 17, unitSize: 11, arrowSize: 10, tone: tone)
                .padding(.top, 2)
            Text("\(snapshot.measuredClock) 测得")
                .font(.system(size: 11))
                .foregroundStyle(tone.inkSecondary)
                .lineLimit(1)
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - 锁屏矩形

// 锁屏矩形最小约 150 × 58 pt。三行高 22 + 17 + 15 = 54 pt；
// 最宽的第三行「蜂窝 5G  14:32 测得」12 pt 约 115 pt。
private struct NetSpeedRectangular: View {
    let entry: SnapshotEntry
    let tone: Tone

    var body: some View {
        let snapshot = entry.snapshot
        let networkLevel = entry.verdict.level(for: .network)
        VStack(alignment: .leading, spacing: 0) {
            RateLine(direction: .down, bytesPerSecond: snapshot.traffic.rate?.download,
                     numberSize: 19, unitSize: 12, arrowSize: 11, tone: tone)
            RateLine(direction: .up, bytesPerSecond: snapshot.traffic.rate?.upload,
                     numberSize: 15, unitSize: 11, arrowSize: 9, tone: tone)
            (Text(snapshot.network.widgetLabel)
                .foregroundStyle(tone.emphasis(networkLevel, else: tone.inkSecondary))
             + Text("  \(snapshot.measuredClock) 测得")
                .foregroundStyle(tone.inkSecondary))
                .font(.system(size: 12))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 锁屏圆形

// 圆形约 68–76 pt。三行 13 + 25 + 12 = 50 pt 高；
// 最宽的数字「0.98」22 pt 约 32 pt，远小于圆心处的弦长。
private struct NetSpeedCircular: View {
    let entry: SnapshotEntry
    let tone: Tone

    var body: some View {
        let quantity = entry.snapshot.traffic.rate.map { Format.rate($0.download) }
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: Direction.down.symbol)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tone.download)
                    .widgetAccentable()
                Text(quantity?.value ?? "—")
                    .font(Typeface.numeral(22))
                    .foregroundStyle(tone.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let quantity {
                    Text(quantity.unit)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(tone.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("下行 \(quantity?.joined ?? "没测出来")")
    }
}

// MARK: - 锁屏单行

private struct NetSpeedInline: View {
    let entry: SnapshotEntry

    // 单行小组件只认一个 Text（加至多一个图标），ViewThatFits 之类的布局在这里不可靠，
    // 所以只给一行字；时钟上方放不下时由系统截断。
    var body: some View {
        Text(line)
    }

    private var line: String {
        guard let rate = entry.snapshot.traffic.rate else { return "↓ — ↑ —" }
        let down = Format.rate(rate.download).joined
        let up = Format.rate(rate.upload).joined
        return "\(Direction.down.glyph) \(down) \(Direction.up.glyph) \(up)"
    }
}

// MARK: - 预览

#Preview("小号", as: .systemSmall) {
    NetSpeedWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewLongest
    SnapshotEntry.previewTrouble
}

#Preview("锁屏矩形", as: .accessoryRectangular) {
    NetSpeedWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewLongest
    SnapshotEntry.previewTrouble
}

#Preview("锁屏圆形", as: .accessoryCircular) {
    NetSpeedWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewLongest
}

#Preview("锁屏单行", as: .accessoryInline) {
    NetSpeedWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewLongest
}

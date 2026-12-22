import SwiftUI
import WidgetKit

struct ExitEntry: TimelineEntry {
    let date: Date
    let result: ExitResult

    // 地址用文档专用网段，不是真的。
    static let preview = ExitEntry(date: SystemSnapshot.preview.date, result: .found(ExitReading(
        ip: "203.0.113.24", countryCode: "US", region: "加利福尼亚州", city: "圣何塞",
        network: nil, checkedAt: SystemSnapshot.preview.date
    )))
    static let previewFailed = ExitEntry(date: SystemSnapshot.preview.date, result: .failed(at: SystemSnapshot.preview.date))

    static func check() async -> ExitEntry {
        let result = await ExitChecker.shared.check(.claude)
        return ExitEntry(date: .now, result: result)
    }
}

struct ExitProvider: TimelineProvider {
    func placeholder(in context: Context) -> ExitEntry { .preview }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (ExitEntry) -> Void) {
        if context.isPreview { return completion(.preview) }
        Task { completion(await ExitEntry.check()) }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<ExitEntry>) -> Void) {
        Task {
            let entry = await ExitEntry.check()
            completion(Timeline(entries: [entry], policy: .after(entry.date.addingTimeInterval(15 * 60))))
        }
    }
}

/// 「出口」小组件：访问 claude.ai 时对方看到的地区和地址。
struct ExitWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "zenyang.exit", provider: ExitProvider()) { entry in
            ExitWidgetView(entry: entry)
        }
        .configurationDisplayName("出口")
        .description("访问 claude.ai 时，对方看到的是哪个地区、哪个 IP。点刷新可以马上重查。")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}

private struct ExitWidgetView: View {
    let entry: ExitEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var country: String { entry.result.reading?.countryText ?? "连不上" }
    /// 国家以外的部分；国家已经用大字写了。
    private var area: String? {
        guard let reading = entry.result.reading else { return nil }
        let text = [reading.region, reading.city].compactMap { $0 }.filter { $0 != country }
        return text.isEmpty ? nil : (text.count == 2 && text[0] == text[1] ? text[0] : text.joined(separator: " "))
    }
    private var clock: String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: entry.date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    var body: some View {
        let tone = Tone(mode: renderingMode)
        Group {
            if family == .accessoryRectangular {
                VStack(alignment: .leading, spacing: 1) {
                    Text("claude.ai 看到").font(.system(size: 12)).foregroundStyle(tone.inkSecondary)
                    Text([country, entry.result.reading?.city].compactMap { $0 }.reduce(into: [String]()) {
                        if $0.last != $1 { $0.append($1) }
                    }.joined(separator: " "))
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(tone.ink)
                    address(size: 13, tone)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                small(tone)
            }
        }
        .zenyangBackground(for: family)
    }

    private func small(_ tone: Tone) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text("claude.ai 看到")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tone.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                RefreshButton(tone: tone).padding(.trailing, -6)
            }
            Spacer(minLength: 0)
            Text(country)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(tone.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .invalidatableContent()
            if let area {
                Text(area)
                    .font(.system(size: 12))
                    .foregroundStyle(tone.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 2)
            }
            address(size: 15, tone).padding(.top, 4)
            Text("\(clock) 查的")
                .font(.system(size: 11))
                .foregroundStyle(tone.inkSecondary)
                .padding(.top, 5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func address(size: CGFloat, _ tone: Tone) -> some View {
        if let ip = entry.result.reading?.ip {
            Text(ip)
                .font(Typeface.numeral(size))
                .foregroundStyle(tone.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .truncationMode(.middle)
        }
    }
}

#Preview("小号", as: .systemSmall) { ExitWidget() } timeline: { ExitEntry.preview; ExitEntry.previewFailed }
#Preview("锁屏矩形", as: .accessoryRectangular) { ExitWidget() } timeline: { ExitEntry.preview; ExitEntry.previewFailed }

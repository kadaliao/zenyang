import SwiftUI
import WidgetKit

/// 「流量」小组件：本期套餐还剩多少。主屏小号，锁屏矩形、圆形。
///
/// 和另外两个小组件共用时间线：每次刷新都现场记一笔账再算（`SnapshotEntry.measureNow`）。
struct DataPlanWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "zenyang.dataplan", provider: SnapshotProvider()) { entry in
            DataPlanView(entry: entry)
        }
        .configurationDisplayName("流量")
        .description("这一期的套餐流量还剩多少、今天用了多少。本机估算，以运营商为准。点刷新可以马上重算。")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryCircular])
    }
}

struct DataPlanView: View {
    let entry: SnapshotEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let tone = Tone(mode: renderingMode)
        let level = entry.verdict.level(for: .dataPlan)
        Group {
            switch family {
            case .accessoryRectangular: DataPlanRectangular(usage: entry.plan, level: level, tone: tone)
            case .accessoryCircular: DataPlanCircular(usage: entry.plan, level: level, tone: tone)
            default: DataPlanSmall(entry: entry, level: level, tone: tone)
            }
        }
        .zenyangBackground(for: family)
    }
}

// MARK: - 零件

/// 剩余：「剩 18.6 GB」。用完了写「用完了」。
///
/// 记录不全（`isPartial`）时已用偏少、剩余偏多，数字前加一个小号的「≤」，表示真实的剩余只会更少。
/// 数字先拿空间、只缩数字，前后的字和单位不缩，最长的「剩 ≤0.98 GB」也不会被截成省略号。
private struct RemainingLine: View {
    let usage: PlanUsage
    let level: VerdictLevel
    let tone: Tone
    /// 数字前面的字。锁屏矩形没有标题，要写成「流量剩」。
    var lead = "剩"
    /// 用完了时整行的说法。
    var overText = "用完了"
    let numberSize: CGFloat
    let textSize: CGFloat
    /// 「用完了」的字号。
    let overSize: CGFloat

    var body: some View {
        let emphasis = tone.emphasis(level, else: tone.ink)
        Group {
            if usage.isOver {
                Text(overText)
                    .font(.system(size: overSize, weight: .semibold))
                    .foregroundStyle(emphasis)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            } else {
                let quantity = Format.bytes(usage.remaining)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(lead)
                        .font(.system(size: textSize, weight: .medium))
                        .foregroundStyle(tone.inkSecondary)
                        .fixedSize()
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        if usage.isPartial {
                            Text("≤")
                                .font(Typeface.numeral(numberSize * 0.6))
                        }
                        Text(quantity.value)
                            .font(Typeface.numeral(numberSize))
                    }
                    .foregroundStyle(emphasis)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .layoutPriority(1)
                    .invalidatableContent()
                    Text(quantity.unit)
                        .font(.system(size: textSize, weight: .medium))
                        .foregroundStyle(tone.inkSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .widgetAccentable(level > .good)
    }
}

/// 「今日 463 MB」和「还剩 9 天」并排。今天的数不全时写「今日 ≥463 MB」。
private struct TodayAndDaysLine: View {
    let usage: PlanUsage
    let numberSize: CGFloat
    let textSize: CGFloat
    let tone: Tone

    var body: some View {
        let today = Format.bytes(usage.usedToday)
        let partial = PlanWording.todayIsPartial(usage)
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            (Text("今日 ").font(.system(size: textSize))
             + Text((partial ? "≥" : "") + today.value).font(Typeface.numeral(numberSize))
             + Text(" \(today.unit)").font(.system(size: textSize)))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            (Text("还剩 ").font(.system(size: textSize))
             + Text("\(usage.daysLeft)").font(Typeface.numeral(numberSize))
             + Text(" 天").font(.system(size: textSize)))
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundStyle(tone.inkSecondary)
    }
}

/// 读给旁白听的一句话。
private func planAccessibilityLabel(_ usage: PlanUsage) -> String {
    var text = "本期流量，\(PlanWording.remainingPhrase(usage))，\(PlanWording.usedPhrase(usage))，"
        + "\(PlanWording.todayPhrase(usage))，离结算还有 \(usage.daysLeft) 天"
    if usage.isPartial { text += "。本期开头有一段没记到，实际用的比这多" }
    return text
}

private extension PlanUsage {
    /// 记账时刻。当天写「14:32」，不是当天写「12月20日」——没有日期的时刻会让人以为是今天的。
    func updatedText(relativeTo now: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDate(updatedAt, inSameDayAs: now) {
            let parts = calendar.dateComponents([.hour, .minute], from: updatedAt)
            return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        }
        let parts = calendar.dateComponents([.month, .day], from: updatedAt)
        return "\(parts.month ?? 0)月\(parts.day ?? 0)日"
    }
}

// MARK: - 小号

// 小号内容区：常见机型约 126 pt 见方（158 减两边各 16 的边距），iOS 17 支持的最小机型 SE 约 116 pt。
// 横向最长一行是剩余：「剩」13 pt 约 13 +「≤」22 pt 约 8 +「0.98」36 pt 压缩体约 52 +「GB」13 pt 约 20，
// 加间距约 100 pt；「用完了」30 pt 约 90 pt。
// 第二长的是「今日 ≥999 MB」约 66 加「还剩 31 天」约 52，加间距约 124 pt，在 SE 上放不下，
// 所以左半边允许缩到 0.7（右半边不缩），缩完约 104 pt。
// 纵向：标题行 24 + 剩余 43 + 比例条 4 + 5 + 今日行 6 + 16 + 时间 2 + 13，约 113 pt。
private struct DataPlanSmall: View {
    let entry: SnapshotEntry
    let level: VerdictLevel
    let tone: Tone

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text("本期流量")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tone.emphasis(level, else: tone.inkSecondary))
                    .widgetAccentable(level > .good)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if entry.plan != nil {
                    RefreshButton(tone: tone)
                        .padding(.trailing, -6)
                }
            }
            .frame(minHeight: 24)
            if let usage = entry.plan {
                Spacer(minLength: 0)
                RemainingLine(usage: usage, level: level, tone: tone,
                              numberSize: 36, textSize: 13, overSize: 30)
                RatioBar(fraction: usage.usedFraction,
                         fill: tone.emphasis(level, else: tone.ink),
                         track: tone.track)
                    .widgetAccentable(level > .good)
                    .padding(.top, 4)
                TodayAndDaysLine(usage: usage, numberSize: 13, textSize: 11, tone: tone)
                    .padding(.top, 6)
                Text("\(usage.updatedText(relativeTo: entry.date)) 更新")
                    .font(.system(size: 11))
                    .foregroundStyle(tone.inkSecondary)
                    .lineLimit(1)
                    .padding(.top, 2)
            } else {
                Spacer(minLength: 0)
                Text("打开「怎样」设置套餐")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(tone.ink)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.plan.map(planAccessibilityLabel) ?? "本期流量，还没设置套餐，打开「怎样」设置")
    }
}

// MARK: - 锁屏矩形

// 锁屏矩形最小约 150 × 58 pt。
// 三行高：剩余 24 + 比例条 5（上下各 4）+ 今日行 15，约 52 pt。
// 最宽的是第三行「今日 ≥999 MB」12 + 14 pt 约 72 加「还剩 31 天」约 56，加间距约 134 pt；
// 第一行「流量剩 ≤0.98 GB」约 36 + 7 + 30 + 18，约 97 pt。
private struct DataPlanRectangular: View {
    let usage: PlanUsage?
    let level: VerdictLevel
    let tone: Tone

    var body: some View {
        Group {
            if let usage {
                VStack(alignment: .leading, spacing: 0) {
                    RemainingLine(usage: usage, level: level, tone: tone, lead: "流量剩", overText: "流量用完了",
                                  numberSize: 21, textSize: 12, overSize: 17)
                    RatioBar(fraction: usage.usedFraction,
                             fill: tone.emphasis(level, else: tone.ink),
                             track: tone.track)
                        .widgetAccentable(level > .good)
                        .padding(.vertical, 4)
                    TodayAndDaysLine(usage: usage, numberSize: 14, textSize: 12, tone: tone)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(planAccessibilityLabel(usage))
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("本期流量")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tone.ink)
                    Text("打开「怎样」设置套餐")
                        .font(.system(size: 12))
                        .foregroundStyle(tone.inkSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 锁屏圆形

// 圆形约 68–76 pt，系统的容量环占掉外圈，中间约 48 pt 见方可用。
// 中间两行：数字 18 pt 约 21 高、单位 9 pt 约 11 高；最宽的「≤0.98」约 34 pt。
// 「用完了」12 pt 约 36 pt，「未设置」11 pt 约 33 pt。
//
// 环用系统的 accessoryCircularCapacity：锁屏和着色模式下槽和填充由系统分明暗，不会同色消失。
private struct DataPlanCircular: View {
    let usage: PlanUsage?
    let level: VerdictLevel
    let tone: Tone

    var body: some View {
        if let usage {
            Gauge(value: min(1, max(0, usage.usedFraction))) {
                Text("流量")
            } currentValueLabel: {
                center(usage)
            }
            .gaugeStyle(.accessoryCircularCapacity)
            // 全彩时填充用墨色，有问题时换琥珀 / 朱砂；非全彩时交给系统。
            .tint(tone.isFullColor ? (Palette.tint(for: level) ?? Palette.ink) : nil)
            .widgetAccentable(level > .good)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(planAccessibilityLabel(usage))
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "cellularbars")
                        .font(.system(size: 11, weight: .semibold))
                    Text("未设置")
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(tone.inkSecondary)
                .padding(.horizontal, 6)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("本期流量，还没设置套餐")
        }
    }

    @ViewBuilder
    private func center(_ usage: PlanUsage) -> some View {
        if usage.isOver {
            Text("用完了")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tone.emphasis(level, else: tone.ink))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        } else {
            let quantity = Format.bytes(usage.remaining)
            VStack(spacing: -1) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    if usage.isPartial {
                        Text("≤").font(Typeface.numeral(11))
                    }
                    Text(quantity.value).font(Typeface.numeral(18))
                }
                .foregroundStyle(tone.emphasis(level, else: tone.ink))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                Text(quantity.unit)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(tone.inkSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 2)
        }
    }
}

// MARK: - 预览数据

extension SnapshotEntry {
    private static let gigabyte: UInt64 = 1024 * 1024 * 1024

    /// 套餐预览共用的骨架：快照用固定的假数据，只换套餐和结论。
    private static func planPreview(_ plan: PlanUsage?, remark: Remark?) -> SnapshotEntry {
        let level = remark?.level ?? .good
        return SnapshotEntry(
            date: SystemSnapshot.preview.date,
            snapshot: .preview,
            plan: plan,
            verdict: Verdict(level: level, headline: HealthAssessor.headline(for: level),
                             remarks: remark.map { [$0] } ?? [])
        )
    }

    /// 快用完了：已用 92%。
    static let previewPlanLow: SnapshotEntry = {
        var plan = PlanUsage.preview
        plan.used = plan.quota / 100 * 92
        plan.usedToday = 1_300_000_000
        plan.daysLeft = 3
        return planPreview(plan, remark: Remark(subject: .dataPlan, level: .attention, text: "流量只剩 8%"))
    }()

    /// 用完了，还超了一点。
    static let previewPlanOver: SnapshotEntry = {
        var plan = PlanUsage.preview
        plan.used = plan.quota + 1_400_000_000
        return planPreview(plan, remark: Remark(subject: .dataPlan, level: .warning, text: "流量用完了"))
    }()

    /// 没设置套餐。
    static let previewPlanUnset = planPreview(nil, remark: nil)

    /// 最长的文案：记录不全（带「≤」「≥」）、剩 0.98 GB、今日 999 MB、还剩 31 天。
    static let previewPlanLongest: SnapshotEntry = {
        var plan = PlanUsage.preview
        let now = plan.updatedAt
        plan.used = plan.quota - UInt64(0.98 * Double(gigabyte))
        plan.usedToday = 999 * 1024 * 1024
        plan.daysLeft = 31
        // 今天才开始记：本期和今天都不全。
        plan.trackedFrom = max(plan.cycleStart, Calendar.current.startOfDay(for: now).addingTimeInterval(60))
        return planPreview(plan, remark: Remark(subject: .dataPlan, level: .attention, text: "流量只剩 3%"))
    }()
}

// MARK: - 预览

#Preview("小号", as: .systemSmall) {
    DataPlanWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewPlanLow
    SnapshotEntry.previewPlanOver
    SnapshotEntry.previewPlanUnset
    SnapshotEntry.previewPlanLongest
}

#Preview("锁屏矩形", as: .accessoryRectangular) {
    DataPlanWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewPlanLow
    SnapshotEntry.previewPlanOver
    SnapshotEntry.previewPlanUnset
    SnapshotEntry.previewPlanLongest
}

#Preview("锁屏圆形", as: .accessoryCircular) {
    DataPlanWidget()
} timeline: {
    SnapshotEntry.preview
    SnapshotEntry.previewPlanLow
    SnapshotEntry.previewPlanOver
    SnapshotEntry.previewPlanUnset
    SnapshotEntry.previewPlanLongest
}

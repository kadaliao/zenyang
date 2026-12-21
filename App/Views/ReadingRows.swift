import SwiftUI

/// 读数行：流量、电量、处理器、内存、存储、温度、已开机。
struct ReadingList: View {
    var snapshot: SystemSnapshot
    var verdict: Verdict
    var hasBaseline: Bool
    var plan: PlanUsage?
    var openPlan: () -> Void = {}

    var body: some View {
        VStack(spacing: 14) {
            // 流量紧挨着上面的连接一行：都是网络的事。
            PlanRow(usage: plan, tint: tint(.dataPlan), open: openPlan)
            battery
            cpu
            memory
            storage
            HStack(alignment: .top, spacing: 16) {
                thermal
                uptime
            }
        }
    }

    private func tint(_ subject: Remark.Subject) -> Color? {
        Palette.tint(for: verdict.level(for: subject))
    }

    private var battery: some View {
        let status = snapshot.battery
        return ReadingRow(
            title: "电量",
            status: status.stateWord,
            fraction: status.level,
            showsBar: true,
            tint: tint(.battery)
        ) {
            PercentText(fraction: status.level)
        }
    }

    private var cpu: some View {
        let status = snapshot.cpu
        let word: String
        if status.usage == nil && hasBaseline {
            word = "读不到"
        } else {
            word = "\(status.coreCount) 核"
        }
        return ReadingRow(
            title: "处理器",
            status: word,
            fraction: status.usage,
            showsBar: true,
            tint: tint(.cpu)
        ) {
            PercentText(fraction: status.usage)
        }
    }

    private var memory: some View {
        let status = snapshot.memory
        let readable = status.total > 0
        return ReadingRow(
            title: "内存",
            status: readable ? Format.usedOfTotal(status.used, status.total, base: .binary) : "读不到",
            fraction: readable ? status.usedFraction : nil,
            showsBar: true,
            tint: tint(.memory)
        ) {
            PercentText(fraction: readable ? status.usedFraction : nil)
        }
    }

    private var storage: some View {
        let status = snapshot.storage
        let readable = status.total > 0
        return ReadingRow(
            title: "存储",
            status: readable ? "剩 \(Format.bytes(status.available, base: .decimal).joined)" : "读不到",
            fraction: readable ? status.usedFraction : nil,
            showsBar: true,
            tint: tint(.storage)
        ) {
            PercentText(fraction: readable ? status.usedFraction : nil)
        }
    }

    private var thermal: some View {
        ReadingRow(title: "温度", status: "", fraction: nil, showsBar: false, tint: tint(.thermal)) {
            WordText(text: snapshot.device.thermal.word)
        }
    }

    private var uptime: some View {
        ReadingRow(title: "已开机", status: "", fraction: nil, showsBar: false, tint: nil) {
            if let boot = snapshot.device.bootDate {
                DurationText(text: Format.duration(snapshot.date.timeIntervalSince(boot)))
            } else {
                WordText(text: "—")
            }
        }
    }
}

/// 一行读数：第一行名称 + 状态词，第二行大数字 + 比例条。
/// 所有比例条从同一个横坐标开始、一样长，上下一比就知道谁高谁低。
struct ReadingRow<Value: View>: View {
    var title: String
    var status: String
    var fraction: Double?
    var showsBar: Bool
    var tint: Color?
    @ViewBuilder var value: Value

    @ScaledMetric(relativeTo: .title) private var valueColumn: CGFloat = 66

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSecondary)
                Spacer(minLength: 8)
                Text(status)
                    .font(.subheadline)
                    .foregroundStyle(tint ?? Palette.inkSecondary)
                    .lineLimit(1)
            }
            HStack(alignment: .center, spacing: 0) {
                value
                    .foregroundStyle(tint ?? Palette.ink)
                    .frame(width: showsBar ? min(valueColumn, 96) : nil, alignment: .leading)
                if showsBar {
                    RatioBar(fraction: fraction, tint: tint)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [title]
        if showsBar {
            parts.append(fraction.map(Format.percent) ?? "读不到")
        }
        if !status.isEmpty { parts.append(status) }
        return parts.joined(separator: "，")
    }
}

/// 比例条。读不到时只画槽，不画 0 冒充读数。
struct RatioBar: View {
    var fraction: Double?
    var tint: Color?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(Palette.hairline)
                if let fraction {
                    Rectangle()
                        .fill(tint ?? Palette.ink)
                        .frame(width: proxy.size.width * min(1, max(0, fraction)))
                }
            }
        }
        .frame(height: 5)
        .clipShape(RoundedRectangle(cornerRadius: 1.5))
    }
}

/// 「82%」：数字用压缩体，百分号小一号。
struct PercentText: View {
    var fraction: Double?
    /// 流量会超额：这时要看得出超了多少（104%），不能压到 100%。别的读数照旧不超过 100%。
    var allowsOver = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 32

    var body: some View {
        let number = fraction.map { value -> String in
            if allowsOver, value.isFinite, value > 1 { return String(Int((min(value, 9.99) * 100).rounded())) }
            return String(Format.percent(value).dropLast())
        }
        HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text(number ?? "—")
                .font(Typeface.numeral(min(size, 46)))
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: number)
            if number != nil {
                Text("%")
                    .font(.system(size: min(size, 46) * 0.45))
            }
        }
        .lineLimit(1)
    }
}

/// 「正常」「—」：没有数字的读数，用中文，字号和数字行的视觉高度相当。
struct WordText: View {
    var text: String
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 26

    var body: some View {
        Text(text)
            .font(.system(size: min(size, 36), weight: .medium))
            .lineLimit(1)
    }
}

/// 「3 天 4 小时」：数字用压缩体，「天」「小时」小一号跟在后面。
struct DurationText: View {
    var text: String
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 32

    var body: some View {
        let tokens = text.split(separator: " ").map(String.init)
        let numeral = min(size, 46)
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { index, token in
                if token.first?.isNumber == true {
                    Text(token).font(Typeface.numeral(numeral))
                        .padding(.leading, index == 0 ? 0 : 5)
                } else {
                    Text(token).font(.system(size: numeral * 0.45))
                }
            }
        }
        .lineLimit(1)
    }
}

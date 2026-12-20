import SwiftUI
import WidgetKit

// 两个小组件共用的零件。

/// 按渲染模式取色。
///
/// 全彩模式直接用 Palette。锁屏（vibrant）和主屏着色（accented）模式下系统会抹掉色相，
/// 自定义颜色只剩明暗，墨色这种深色在锁屏上几乎看不见，所以改用层级样式
/// （primary / secondary / tertiary），靠明暗分层。
struct Tone {
    let mode: WidgetRenderingMode

    var isFullColor: Bool { mode == .fullColor }

    var ink: AnyShapeStyle { pick(Palette.ink, .primary) }
    var inkSecondary: AnyShapeStyle { pick(Palette.inkSecondary, .secondary) }
    /// 比例条的槽、分隔线。非全彩时用 tertiary，和 primary 的填充拉开明暗，不会同色消失。
    var track: AnyShapeStyle { pick(Palette.hairline, .tertiary) }
    var download: AnyShapeStyle { pick(Palette.download, .primary) }
    var upload: AnyShapeStyle { pick(Palette.upload, .primary) }

    /// 有问题的行换成琥珀 / 朱砂；非全彩时提到 primary，比正常行亮一级。
    /// 正常时原样返回 `normal`：没事不上色。
    func emphasis(_ level: VerdictLevel, else normal: AnyShapeStyle) -> AnyShapeStyle {
        guard let tint = Palette.tint(for: level) else { return normal }
        return pick(tint, .primary)
    }

    private func pick(_ color: Color, _ fallback: HierarchicalShapeStyle) -> AnyShapeStyle {
        isFullColor ? AnyShapeStyle(color) : AnyShapeStyle(fallback)
    }
}

enum Direction {
    case down
    case up

    var symbol: String { self == .down ? "arrow.down" : "arrow.up" }
    var name: String { self == .down ? "下行" : "上行" }
    var glyph: String { self == .down ? "↓" : "↑" }
}

/// 一行网速：箭头 + 数字 + 单位，按基线对齐。
///
/// 数字先拿空间（layoutPriority），单位不缩（fixedSize），放不下时只缩数字，
/// 所以「0.98 MB/s」「999 KB/s」这样最长的读数也不会被截成省略号。
struct RateLine: View {
    let direction: Direction
    /// 字节/秒。nil 表示没测出来，显示「—」。
    let bytesPerSecond: Double?
    let numberSize: CGFloat
    let unitSize: CGFloat
    let arrowSize: CGFloat
    let tone: Tone

    var body: some View {
        let quantity = bytesPerSecond.map(Format.rate)
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Image(systemName: direction.symbol)
                .font(.system(size: arrowSize, weight: .bold))
                .foregroundStyle(direction == .down ? tone.download : tone.upload)
                .widgetAccentable()
            Text(quantity?.value ?? "—")
                .font(Typeface.numeral(numberSize))
                .foregroundStyle(tone.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .layoutPriority(1)
                .invalidatableContent()
            if let quantity {
                Text(quantity.unit)
                    .font(.system(size: unitSize, weight: .medium))
                    .foregroundStyle(tone.inkSecondary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(direction.name) \(quantity?.joined ?? "没测出来")")
    }
}

/// 比例条。槽和填充靠明暗区分；0 时只有槽。
struct RatioBar: View {
    /// 0...1，nil 表示读不到。
    let fraction: Double?
    let fill: AnyShapeStyle
    let track: AnyShapeStyle

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                if let fraction, fraction > 0 {
                    let width = geometry.size.width * min(1, fraction)
                    Capsule()
                        .fill(fill)
                        // 太短时至少画成一个圆点，不然 1% 看起来和读不到一样。
                        .frame(width: max(geometry.size.height, width))
                }
            }
        }
        .frame(height: 5)
    }
}

/// 刷新按钮：点了重新测一次。
struct RefreshButton: View {
    let tone: Tone
    var size: CGFloat = 13

    var body: some View {
        Button(intent: RefreshIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(tone.inkSecondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("重新测量")
    }
}

extension NetworkStatus {
    /// 小组件里的连接类型，尽量短。
    var widgetLabel: String {
        switch kind {
        case .wifi: "Wi-Fi"
        case .cellular: radioTechnology.map { "蜂窝 \($0)" } ?? "蜂窝"
        case .wired: "有线"
        case .other: "其他网络"
        case .none: "未连接"
        }
    }
}

extension SystemSnapshot {
    /// 测量时刻，固定 24 小时制的「14:32」。小组件很窄，不要「下午」这种前缀。
    var measuredClock: String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}

extension View {
    /// 主屏小组件铺月白 / 黛蓝底；锁屏小组件不要底，由系统处理。
    func zenyangBackground(for family: WidgetFamily) -> some View {
        containerBackground(for: .widget) {
            switch family {
            case .accessoryCircular, .accessoryRectangular, .accessoryInline:
                Color.clear
            default:
                Palette.paper
            }
        }
    }
}

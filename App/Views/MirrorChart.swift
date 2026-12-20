import SwiftUI

/// 对开曲线：基线以上是下行，以下是上行，各自按最近 60 秒的峰值定标。
struct MirrorChart: View {
    /// 旧的在前，最后一个是最新的点。
    var history: [NetworkRate]
    /// 最新一个点进来的时刻（`ProcessInfo.systemUptime`）。
    var lastPlotTime: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption2) private var labelSize: CGFloat = 11

    /// 刻度下限：空闲时零星的几 KB 不该被放大成满格。
    private static let floor: Double = 16 * 1024
    /// 上半占的比例。
    private static let topShare: CGFloat = 2.0 / 3.0
    /// 曲线 60 个间隔铺满全宽。
    private static let slots = SystemMonitor.historyCapacity - 2

    @State private var topScale = ScaleTransition()
    @State private var bottomScale = ScaleTransition()

    var body: some View {
        let top = Format.chartScale(for: max(Self.floor, history.map(\.download).max() ?? 0))
        let bottom = Format.chartScale(for: max(Self.floor, history.map(\.upload).max() ?? 0))

        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || history.count < 2)) { _ in
            Canvas { context, size in
                draw(in: &context, size: size)
            }
        }
        .overlay(alignment: .topTrailing) { scaleLabel(top.label).padding(.top, 2) }
        .overlay(alignment: .bottomTrailing) { scaleLabel(bottom.label).padding(.bottom, 2) }
        .onChange(of: top.value, initial: true) { _, new in
            topScale.retarget(to: new, animated: !reduceMotion)
        }
        .onChange(of: bottom.value, initial: true) { _, new in
            bottomScale.retarget(to: new, animated: !reduceMotion)
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilitySummary(top: top.label, bottom: bottom.label))
    }

    private func scaleLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: min(labelSize, 15)).monospacedDigit())
            .foregroundStyle(Palette.inkSecondary)
            .padding(.horizontal, 4)
            .background(Palette.paper)
            .padding(.trailing, 16)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let now = ProcessInfo.processInfo.systemUptime
        let baseline = (size.height * Self.topShare).rounded()
        let step = size.width / CGFloat(Self.slots)
        // 新点进来后 1 秒内整条曲线匀速左移一格，看起来像连续滚动。
        let progress = reduceMotion ? 1 : min(1, max(0, now - lastPlotTime))
        let shift = CGFloat(1 - progress) * step

        // 刻度线：虚的细线，标出「满格」在哪。
        let guide = StrokeStyle(lineWidth: 1, dash: [2, 3])
        for y in [0.5, size.height - 0.5] {
            var line = Path()
            line.move(to: CGPoint(x: 0, y: y))
            line.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(line, with: .color(Palette.hairline), style: guide)
        }

        if history.count >= 2 {
            let xs = history.indices.map { i in
                size.width - CGFloat(history.count - 1 - i) * step + shift
            }
            let topMax = topScale.value(at: now)
            let bottomMax = bottomScale.value(at: now)
            let headroom: CGFloat = 0.94
            let up = history.map { baseline - CGFloat(min(1, $0.download / topMax)) * baseline * headroom }
            let down = history.map { baseline + CGFloat(min(1, $0.upload / bottomMax)) * (size.height - baseline) * headroom }

            fill(&context, xs: xs, ys: up, baseline: baseline, color: Palette.download)
            fill(&context, xs: xs, ys: down, baseline: baseline, color: Palette.upload)
        }

        var axis = Path()
        axis.move(to: CGPoint(x: 0, y: baseline))
        axis.addLine(to: CGPoint(x: size.width, y: baseline))
        context.stroke(axis, with: .color(Palette.inkSecondary.opacity(0.5)), lineWidth: 1)
    }

    private func fill(_ context: inout GraphicsContext, xs: [CGFloat], ys: [CGFloat], baseline: CGFloat, color: Color) {
        let curve = smoothPath(xs: xs, ys: ys)
        var area = curve
        area.addLine(to: CGPoint(x: xs[xs.count - 1], y: baseline))
        area.addLine(to: CGPoint(x: xs[0], y: baseline))
        area.closeSubpath()
        context.fill(area, with: .color(color.opacity(0.18)))
        context.stroke(curve, with: .color(color), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
    }

    /// 经过相邻两点的中点画二次曲线：比折线柔和，又不会冲出数据的范围（不会跑到基线另一侧）。
    private func smoothPath(xs: [CGFloat], ys: [CGFloat]) -> Path {
        var path = Path()
        let points = zip(xs, ys).map { CGPoint(x: $0, y: $1) }
        path.move(to: points[0])
        guard points.count > 2 else {
            path.addLine(to: points[1])
            return path
        }
        for i in 1..<points.count - 1 {
            let mid = CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2)
            path.addQuadCurve(to: mid, control: points[i])
        }
        path.addLine(to: points[points.count - 1])
        return path
    }

    private func accessibilitySummary(top: String, bottom: String) -> String {
        guard !history.isEmpty else { return "网速曲线，还没有数据" }
        let peakDown = Format.rate(history.map(\.download).max() ?? 0).joined
        let peakUp = Format.rate(history.map(\.upload).max() ?? 0).joined
        return "最近一分钟的网速曲线。下行最高 \(peakDown)，上行最高 \(peakUp)"
    }
}

/// 刻度换档时在 0.6 秒内过渡过去，免得曲线整体猛地一跳。
private struct ScaleTransition {
    private var from: Double = 0
    private var to: Double = 0
    private var start: TimeInterval = 0
    private static let duration: TimeInterval = 0.6

    func value(at time: TimeInterval) -> Double {
        let t = min(1, max(0, (time - start) / Self.duration))
        let eased = t * t * (3 - 2 * t)
        return max(1, from + (to - from) * eased)
    }

    mutating func retarget(to new: Double, animated: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        from = (animated && to > 0) ? value(at: now) : new
        to = new
        start = now
    }
}

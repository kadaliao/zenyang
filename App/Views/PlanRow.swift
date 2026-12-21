import SwiftUI

/// 主界面读数里的「流量」一行。点它打开套餐页。
/// 设了套餐时和别的读数行一个样子；没设置时只占一行字，请用户去设置。
struct PlanRow: View {
    var usage: PlanUsage?
    var tint: Color?
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            if let usage {
                ReadingRow(
                    title: "流量",
                    status: usage.statusWord,
                    fraction: usage.usedFraction,
                    showsBar: true,
                    tint: tint
                ) {
                    PercentText(fraction: usage.usedFraction, allowsOver: true)
                }
                .contentShape(Rectangle())
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text("流量")
                        .foregroundStyle(Palette.inkSecondary)
                    Spacer(minLength: 8)
                    Text("设置套餐，看本期还剩多少")
                        .foregroundStyle(Palette.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.inkSecondary)
                }
                .font(.subheadline)
                .frame(minHeight: 32)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("流量，还没设置套餐")
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("打开套餐页")
    }
}

import SwiftUI

/// 右上角 ⓘ 打开的说明页：一页纸讲清楚三件事。
struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .firstTextBaseline) {
                    Text("说明")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("好") { dismiss() }
                        .font(.body.weight(.medium))
                        .foregroundStyle(Palette.ink)
                }

                item(
                    "网速是怎么算的",
                    "「怎样」每秒看一次网卡收发了多少字节，两次读数相减，再除以间隔，就是此刻的网速。"
                        + "它反映的是这台手机实际在收发多少数据，不是测速：没有东西在传的时候，网速接近 0 是正常的。"
                )
                item(
                    "开机以来的流量",
                    "这是系统计数器的读数，从开机起累计，重启后清零。计数器偶尔会归零重来，数字很大时只能当个大概。"
                        + "「本次已用」只算打开「怎样」以来的流量。"
                )
                item(
                    "小组件",
                    "小组件什么时候刷新由系统决定，通常十几分钟一次。它显示的是某一刻的读数，角上的时间就是测量时间。"
                        + "点刷新按钮可以立刻重测。"
                )

                if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                    Text("版本 \(version)")
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 32)
        }
        .background(Palette.paper.ignoresSafeArea())
        .presentationDragIndicator(.visible)
    }

    private func item(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text(body)
                .font(.body)
                .foregroundStyle(Palette.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

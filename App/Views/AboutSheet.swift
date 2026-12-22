import SwiftUI

/// 右上角 ⓘ 打开的说明页：网速、流量、小组件是怎么回事，套餐流量能信几分，还能从哪里用到「怎样」。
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
                    "小组件什么时候刷新由系统决定，每天有次数限制，通常隔十几分钟到一小时。打开或离开「怎样」时网速小组件会马上跟着更新。它显示的是某一刻的读数，角上的时间就是测量时间。"
                        + "点刷新按钮可以立刻重测。"
                )
                item(
                    "网络出口",
                    "对方看到的地址只有对方知道，所以「怎样」会真的去问：打开时、换网络时、之后每分钟，"
                        + "向 claude.ai、Cloudflare 和 ipip.net 各发一次请求，不带任何账号信息；「出口」小组件刷新时也会问 claude.ai。"
                        + "代理没开时，claude.ai 看到的就是你的真实地址。"
                        + "国家以 claude.ai 用的 Cloudflare 为准；省市是拿这个地址去 ipwho.is 查的，只能当参考。"
                )
                item(
                    "套餐流量",
                    "设了套餐以后，「怎样」从结算日算起，记这一期的蜂窝流量用了多少。它是本机估算，以运营商为准。"
                        + "定向流量、免流应用的流量，本机分不出来，会一起算进去。手机重启前的最后一小段可能漏记。"
                        + "刚设置的那一期，之前用的没记到，在套餐页里照运营商的数字校准一下就准了。"
                )
                item(
                    "快捷指令和控制中心",
                    "「快捷指令」里有两个现成的动作：「查看手机状态」和「查看本期流量」，不用设置就能用，也能叫 Siri 运行。"
                        + "iOS 18 起，控制中心里可以加两个控件：网速和本期流量。它们和小组件一样，显示的是某一刻的读数。"
                        + "点网速控件会重测一次，点流量控件会打开「怎样」。"
                )
                item(
                    "举个例子",
                    "想充到 80% 时收到提醒：在「快捷指令」的「自动化」里新建一个，选「电池电量」，设成高于 80%，动作选「显示通知」。"
                        + "电量由系统盯着，比「怎样」自己在后台盯着可靠。"
                        + "同样的办法，每天定时运行一次「查看本期流量」，流量的账就记得更勤。"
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

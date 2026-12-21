import SwiftUI

/// 下行、上行读数。下行是全屏最大的数字。
struct SpeedReadout: View {
    var rate: NetworkRate?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var downSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title2) private var upSize: CGFloat = 30
    @ScaledMetric(relativeTo: .body) private var unitSize: CGFloat = 15

    var body: some View {
        // 字号调得很大时一行放不下，上行挪到下一行，不截断数字。
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                download
                Spacer(minLength: 12)
                upload
            }
            VStack(alignment: .leading, spacing: 4) {
                download
                upload
            }
        }
    }

    private var download: some View {
        reading(arrow: "arrow.down", value: rate?.download, color: Palette.download,
                size: min(downSize, 84), unitSize: min(unitSize + 2, 22))
            .accessibilityLabel("下行 \(spoken(rate?.download))")
    }

    private var upload: some View {
        reading(arrow: "arrow.up", value: rate?.upload, color: Palette.upload,
                size: min(upSize, 42), unitSize: min(unitSize - 2, 18))
            .accessibilityLabel("上行 \(spoken(rate?.upload))")
    }

    private func reading(arrow: String, value: Double?, color: Color, size: CGFloat, unitSize: CGFloat) -> some View {
        let quantity = value.map(Format.rate)
        return HStack(alignment: .firstTextBaseline, spacing: size * 0.08) {
            Image(systemName: arrow)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(color)
            Text(quantity?.value ?? "—")
                .font(Typeface.numeral(size))
                .foregroundStyle(Palette.ink)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: quantity?.value)
            Text(quantity?.unit ?? "")
                .font(.system(size: unitSize))
                .foregroundStyle(Palette.inkSecondary)
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
    }

    private func spoken(_ value: Double?) -> String {
        value.map { Format.rate($0).joined } ?? "还没有读数"
    }
}

/// 连接类型在左，本机地址在右。
struct ConnectionLine: View {
    var network: NetworkStatus
    /// 双卡时上网用的那张卡的名字。
    var cardName: String?
    var tint: Color?

    var body: some View {
        // 字号很大时地址挪到第二行，别把「Wi-Fi」挤成两半。
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                kind(fixed: true)
                Spacer(minLength: 12)
                address
            }
            VStack(alignment: .leading, spacing: 2) {
                kind(fixed: false)
                address
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// `fixed` 为 false 时是退到两行的排法：说明太长就截掉尾巴，不能把整行撑出屏幕。
    @ViewBuilder private func kind(fixed: Bool) -> some View {
        let row = HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(network.kindName)
                .font(.system(.body, weight: .medium))
                .foregroundStyle(tint ?? Palette.ink)
                .fixedSize()
            ForEach(notes, id: \.self) { note in
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .lineLimit(1)
            }
        }
        if fixed {
            row.fixedSize()
        } else {
            row
        }
    }

    @ViewBuilder private var address: some View {
        if let address = network.ipv4Address ?? network.ipv6Address {
            Text(address)
                .font(.system(.body).monospacedDigit())
                .foregroundStyle(Palette.inkSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        } else if network.kind != .none {
            Text("没有地址")
                .font(.body)
                .foregroundStyle(Palette.inkSecondary)
        }
    }

    /// 跟在连接类型后面的次要说明：组网方式、卡名、VPN。
    private var notes: [String] {
        var notes: [String] = []
        if let mode = network.fiveGMode { notes.append(mode.word) }
        if let cardName { notes.append(cardName) }
        if network.isVPNActive { notes.append("经 VPN") }
        return notes
    }

    private var accessibilityText: String {
        var parts = ["连接", network.kindName]
        if let mode = network.fiveGMode { parts.append(mode.word) }
        if let cardName { parts.append("上网用的是\(cardName)") }
        if network.isVPNActive { parts.append("经 VPN") }
        if let address = network.ipv4Address ?? network.ipv6Address { parts.append("本机地址 \(address)") }
        return parts.joined(separator: "，")
    }
}

import SwiftUI

/// 往下是明细：网络和设备，键值对。
struct DetailSection: View {
    var snapshot: SystemSnapshot
    var sessionTraffic: ByteCounts
    var simNames: [String: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            group("网络") {
                DetailRow(key: "IPv4") { AddressText(address: snapshot.network.ipv4Address) }
                DetailRow(key: "IPv6") { AddressText(address: snapshot.network.ipv6Address) }
                if let mode = snapshot.network.fiveGMode {
                    DetailRow(key: "5G 组网", value: mode.detailWord)
                }
                if let card = snapshot.network.dataCardDetail(names: simNames) {
                    DetailRow(key: "上网用的卡", value: card)
                }
                DetailRow(key: "VPN", value: snapshot.network.isVPNActive.onOffWord)
                DetailRow(key: "低数据模式", value: snapshot.network.isConstrained.onOffWord)
                DetailRow(key: "本次已用") { TrafficPair(bytes: sessionTraffic) }
                DetailRow(key: "开机以来 Wi-Fi") { TrafficPair(bytes: snapshot.traffic.wifiSinceBoot) }
                DetailRow(key: "开机以来蜂窝") { TrafficPair(bytes: snapshot.traffic.cellularSinceBoot) }
            }
            group("设备") {
                DetailRow(key: "型号", value: snapshot.device.modelName)
                if snapshot.device.modelName != snapshot.device.modelIdentifier {
                    DetailRow(key: "型号标识", value: snapshot.device.modelIdentifier)
                }
                DetailRow(key: "系统", value: snapshot.device.systemVersion)
                DetailRow(key: "处理器核心", value: "\(snapshot.cpu.coreCount) 个")
                DetailRow(key: "内存总量", value: snapshot.memory.total > 0
                          ? Format.trimmedJoined(Format.bytes(snapshot.memory.total)) : "—")
                DetailRow(key: "存储总量", value: snapshot.storage.total > 0
                          ? Format.bytes(snapshot.storage.total, base: .decimal).joined : "—")
                if let boot = snapshot.device.bootDate {
                    DetailRow(key: "开机于", value: boot.formatted(.dateTime.month().day().hour().minute()))
                }
            }
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Palette.ink)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

struct DetailRow<Value: View>: View {
    var key: String
    @ViewBuilder var value: Value

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(key)
                    .foregroundStyle(Palette.inkSecondary)
                    .layoutPriority(1)
                Spacer(minLength: 0)
                value
                    .foregroundStyle(Palette.ink)
            }
            .font(.subheadline)
            .padding(.vertical, 10)
            Rectangle().fill(Palette.hairline).frame(height: 0.5)
        }
        .accessibilityElement(children: .combine)
    }
}

extension DetailRow where Value == Text {
    init(key: String, value: String) {
        self.init(key: key) { Text(value) }
    }
}

/// 地址很长时在中间省略，两头都还认得出。
struct AddressText: View {
    var address: String?

    var body: some View {
        Text(address ?? "—")
            .monospacedDigit()
            .lineLimit(1)
            .truncationMode(.middle)
            .accessibilityLabel(address ?? "没有")
    }
}

/// 「↓ 182 MB  ↑ 9.4 MB」：箭头用下行、上行的颜色，数字墨色。
struct TrafficPair: View {
    var bytes: ByteCounts

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            part(arrow: "↓", color: Palette.download, value: bytes.received)
            part(arrow: "↑", color: Palette.upload, value: bytes.sent)
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("下行 \(Format.bytes(bytes.received).joined)，上行 \(Format.bytes(bytes.sent).joined)")
    }

    private func part(arrow: String, color: Color, value: UInt64) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(arrow).foregroundStyle(color).fontWeight(.semibold)
            Text(Format.bytes(value).joined).monospacedDigit()
        }
    }
}

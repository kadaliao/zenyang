import SwiftUI

/// 主界面上的一块：claude.ai 看到的是哪里、哪个地址。点一下重查。
struct ClaudeExitRow: View {
    var result: ExitResult?
    var isChecking: Bool
    var recheck: () -> Void

    var body: some View {
        Button(action: recheck) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("访问 claude.ai")
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize()
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(headline)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.trailing)
                    Text(detail)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Palette.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .truncationMode(.middle)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("重新查一次")
    }

    private var headline: String {
        switch result {
        case .found(let reading): reading.placeText
        case .failed: isChecking ? "正在查" : "连不上"
        case nil: "正在查"
        }
    }

    private var detail: String {
        switch result {
        case .found(let reading): reading.ip
        case .failed: isChecking ? "请稍等" : "点一下重查"
        case nil: "请稍等"
        }
    }
}

/// 明细里的「网络出口」：三条路各是哪里。
struct ExitDetail: View {
    var results: [ExitRoute: ExitResult]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("网络出口")
                .font(.headline)
                .foregroundStyle(Palette.ink)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            ForEach(ExitRoute.allCases, id: \.self) { route in
                DetailRow(key: route.title) { value(results[route]) }
            }
            if let note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .padding(.top, 10)
            }
        }
    }

    @ViewBuilder
    private func value(_ result: ExitResult?) -> some View {
        switch result {
        case .found(let reading):
            VStack(alignment: .trailing, spacing: 3) {
                Text(reading.placeText)
                Text(reading.ip).monospacedDigit().lineLimit(1).truncationMode(.middle)
                    .textSelection(.enabled)
                if let network = reading.network {
                    Text(network).foregroundStyle(Palette.inkSecondary).lineLimit(1)
                }
            }
            .multilineTextAlignment(.trailing)
        case .failed:
            Text("连不上")
        case nil:
            Text("正在查")
        }
    }

    private var note: String? {
        guard let claude = results[.claude]?.reading else { return nil }
        let time = claude.checkedAt.formatted(.dateTime.hour().minute().second())
        if let domestic = results[.domestic]?.reading, domestic.ip == claude.ip {
            return "\(time) 查的。访问 claude.ai 和访问国内网站是同一个出口，没有分流。"
        }
        return "\(time) 查的。"
    }
}

import SwiftUI

/// 套餐页：本期用量、设置额度和结算日、校准、给卡起名字。
/// 是表单，但和主界面一套：月白 / 黛蓝底，细线分隔，不用系统的灰底分组样式。
struct PlanSheet: View {
    var monitor: SystemMonitor

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?

    @State private var quotaText = ""
    @State private var billingDay = 1
    @State private var calibrationText = ""
    @State private var cardNameText = ""
    @State private var confirmsStop = false
    @State private var loaded = false

    private enum Field: Hashable {
        case quota, calibration, cardName
    }

    private enum Anchor: Hashable {
        case calibration
    }

    var body: some View {
        let usage = monitor.planUsage
        let plan = monitor.planSettings.plan

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    header

                    if let usage {
                        summary(usage, proxy: proxy)
                    }

                    planForm(current: plan)

                    if let usage {
                        calibrationSection(usage)
                            .id(Anchor.calibration)
                    }

                    cardSection

                    explanation

                    if plan != nil {
                        stopButton
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .background(Palette.paper.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { focus = nil }
                    .foregroundStyle(Palette.ink)
            }
        }
        .onAppear(perform: load)
        .confirmationDialog("不再跟踪套餐？", isPresented: $confirmsStop, titleVisibility: .visible) {
            Button("不再跟踪", role: .destructive) {
                quotaText = ""
                calibrationText = ""
                change { $0.setPlan(nil) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("额度、结算日和校准会清掉。已经记下的账还留着，以后重新设置时接着用。")
        }
    }

    // MARK: - 页头

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("套餐流量")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("好") { dismiss() }
                    .font(.body.weight(.medium))
                    .foregroundStyle(Palette.ink)
            }
            Text("本机估算的蜂窝流量，以运营商为准。")
                .font(.subheadline)
                .foregroundStyle(Palette.inkSecondary)
            #if targetEnvironment(simulator)
            // 截商店图时用 `-hideSimulatorNote YES` 收起：真机上没有这句。
            if !UserDefaults.standard.bool(forKey: "hideSimulatorNote") {
                Text("模拟器上记的是 Wi-Fi 流量。")
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSecondary)
            }
            #endif
        }
    }

    // MARK: - 本期用量

    private func summary(_ usage: PlanUsage, proxy: ScrollViewProxy) -> some View {
        let tint = Palette.tint(for: monitor.verdict.level(for: .dataPlan))
        return VStack(alignment: .leading, spacing: 18) {
            ReadingRow(
                title: "本期已用",
                status: usage.statusWord,
                fraction: usage.usedFraction,
                showsBar: true,
                tint: tint
            ) {
                PercentText(fraction: usage.usedFraction, allowsOver: true)
            }

            if usage.isPartial {
                Note(title: "「已用」偏少") {
                    Text("这一期从\(Format.monthDay(usage.cycleStart))开始，"
                         + "「怎样」从\(Format.monthDay(usage.trackedFrom))才开始记，之前用的没算进来。"
                         + "照运营商显示的本期已用校准一下就准了。")
                    Button("去校准") {
                        proxy.scrollTo(Anchor.calibration, anchor: .top)
                        focus = .calibration
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Palette.ink)
                    .underline()
                }
            } else if usage.isCalibrated {
                Note(title: "已按运营商的数字校准") {
                    Text("校准之后用的是本机接着记的。过一阵可以再对一次。")
                }
            }

            VStack(spacing: 0) {
                Rectangle().fill(Palette.hairline).frame(height: 0.5)
                DetailRow(key: "已用", value: usedText(usage))
                DetailRow(key: "额度", value: Format.trimmedJoined(Format.bytes(usage.quota)))
                DetailRow(key: "今日已用", value: Format.bytes(usage.usedToday).joined)
                if !usage.isOver {
                    DetailRow(key: "每天还能用", value: dailyText(usage))
                }
                DetailRow(key: "这一期", value: "\(Format.monthDay(usage.cycleStart))到\(Format.monthDay(usage.lastDay))")
                DetailRow(key: "还剩", value: "\(usage.daysLeft) 天，含今天")
            }
        }
    }

    private func usedText(_ usage: PlanUsage) -> String {
        let used = Format.bytes(usage.used).joined
        if usage.isPartial { return "至少 \(used)" }
        if usage.isCalibrated { return "\(used)，已校准" }
        return used
    }

    private func dailyText(_ usage: PlanUsage) -> String {
        let daily = Format.bytes(usage.dailyAllowance).joined
        return usage.isPartial ? "不到 \(daily)" : daily
    }

    // MARK: - 设置套餐

    private func planForm(current: DataPlan?) -> some View {
        let quota = GigabyteInput.parse(quotaText, limit: .quota)
        let proposed = quota.bytes.map { DataPlan(quotaBytes: $0, billingDay: billingDay) }
        let unchanged = proposed != nil && proposed == current

        return Block(title: current == nil ? "设置套餐" : "套餐") {
            if current == nil {
                Paragraph("填上每期的额度和结算日，「怎样」就从现在起记蜂窝流量，算这一期用了多少、还剩多少。")
            }

            HStack(alignment: .top, spacing: 24) {
                InputField(label: "每期额度", focused: focus == .quota) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        TextField("", text: $quotaText, prompt: Text("比如 30").foregroundStyle(Palette.inkSecondary.opacity(0.4)))
                            .font(Typeface.numeral(30))
                            .foregroundStyle(Palette.ink)
                            .keyboardType(.decimalPad)
                            .focused($focus, equals: .quota)
                            .accessibilityLabel("每期额度，单位 GB")
                        Text("GB")
                            .font(.subheadline)
                            .foregroundStyle(Palette.inkSecondary)
                    }
                }
                InputField(label: "结算日", focused: false) {
                    Menu {
                        Picker("结算日", selection: $billingDay) {
                            ForEach(1...31, id: \.self) { day in
                                Text("每月 \(day) 号").tag(day)
                            }
                        }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("每月")
                                .font(.subheadline)
                                .foregroundStyle(Palette.inkSecondary)
                            Text("\(billingDay)")
                                .font(Typeface.numeral(30))
                                .foregroundStyle(Palette.ink)
                            Text("号")
                                .font(.subheadline)
                                .foregroundStyle(Palette.inkSecondary)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Palette.inkSecondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel("结算日，每月 \(billingDay) 号")
                }
            }

            if let problem = quota.problem {
                Problem(text: problem)
            } else {
                Paragraph(billingDay >= 29
                          ? "新的一期从结算日 0 点开始。小月没有 \(billingDay) 号时，取当月最后一天。"
                          : "新的一期从结算日 0 点开始。额度按 1 GB = 1024 MB 算，和运营商一样。")
            }

            PrimaryButton(
                title: current == nil ? "开始跟踪" : (unchanged ? "已保存" : "保存"),
                enabled: proposed != nil && !unchanged
            ) {
                guard let proposed else { return }
                focus = nil
                quotaText = Format.gigabytesInput(proposed.quotaBytes)
                change { $0.setPlan(proposed) }
            }
        }
    }

    // MARK: - 校准

    private func calibrationSection(_ usage: PlanUsage) -> some View {
        let reported = GigabyteInput.parse(calibrationText, limit: .calibration)

        return Block(title: "校准") {
            Paragraph("打开运营商的 App，或者发短信查询，把它显示的本期已用填在这里。之后「怎样」在这个数上接着记。")

            InputField(label: "运营商显示本期已用", focused: focus == .calibration) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    TextField("", text: $calibrationText, prompt: Text("比如 12.5").foregroundStyle(Palette.inkSecondary.opacity(0.4)))
                        .font(Typeface.numeral(30))
                        .foregroundStyle(Palette.ink)
                        .keyboardType(.decimalPad)
                        .focused($focus, equals: .calibration)
                        .accessibilityLabel("运营商显示本期已用，单位 GB")
                    Text("GB")
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSecondary)
                }
            }

            if let problem = reported.problem {
                Problem(text: problem)
            }

            PrimaryButton(title: "校准", enabled: reported.bytes != nil) {
                guard let bytes = reported.bytes else { return }
                focus = nil
                calibrationText = ""
                change { $0.calibrate(reportedUsed: bytes) }
            }

            if usage.isCalibrated {
                HStack(alignment: .firstTextBaseline) {
                    Text("这一期已经校准过。到下一期自动作废。")
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                    Spacer(minLength: 12)
                    TextButton(title: "取消校准") {
                        change { $0.clearCalibration() }
                    }
                }
            }
        }
    }

    // MARK: - 卡的名字

    /// 双卡时才有。快照里只拿得到当前数据卡的服务标识，所以只给「现在上网用的这张卡」起名字。
    @ViewBuilder private var cardSection: some View {
        let network = monitor.snapshot.network
        if network.kind == .cellular,
           let cellular = network.cellular,
           cellular.serviceCount > 1,
           let index = cellular.dataServiceIndex,
           let serviceID = cellular.dataServiceID {
            let saved = monitor.planSettings.simNames[serviceID] ?? ""
            let trimmed = cardNameText.trimmingCharacters(in: .whitespacesAndNewlines)
            let tooLong = trimmed.count > 8

            Block(title: "卡的名字") {
                Paragraph("这台手机插着 \(cellular.serviceCount) 张卡，现在上网用的是卡 \(index)。"
                          + "给它起个名字，连接那一行就写这个名字。运营商的名字 iOS 不给，只能自己起。")

                InputField(label: "卡 \(index) 的名字", focused: focus == .cardName) {
                    TextField("", text: $cardNameText, prompt: Text("比如 工作卡").foregroundStyle(Palette.inkSecondary.opacity(0.4)))
                        .font(.title3)
                        .foregroundStyle(Palette.ink)
                        .submitLabel(.done)
                        .focused($focus, equals: .cardName)
                        .onSubmit { saveCardName(trimmed, serviceID: serviceID, saved: saved, tooLong: tooLong) }
                        .accessibilityLabel("卡 \(index) 的名字")
                }

                if tooLong {
                    Problem(text: "名字太长了，连接那一行放不下。8 个字以内。")
                }

                PrimaryButton(
                    title: trimmed == saved ? (saved.isEmpty ? "保存名字" : "已保存") : "保存名字",
                    enabled: trimmed != saved && !tooLong
                ) {
                    saveCardName(trimmed, serviceID: serviceID, saved: saved, tooLong: tooLong)
                }
            }
        }
    }

    private func saveCardName(_ name: String, serviceID: String, saved: String, tooLong: Bool) {
        guard name != saved, !tooLong else { return }
        focus = nil
        change { $0.setSIMName(name, for: serviceID) }
    }

    // MARK: - 怎么来的

    private var explanation: some View {
        Block(title: "这个数是怎么来的") {
            Paragraph("「怎样」打开的时候、小组件刷新的时候，会读一次手机蜂窝网络收发了多少字节，"
                      + "和上一次相减，记到当天的账上。本期已用就是从结算日起每天的账加起来。Wi-Fi 不算。")
            Paragraph("这是本机估算，以运营商为准。定向流量、免流应用用的流量，本机分不出来，会一起算进去。"
                      + "手机重启前的最后一小段可能漏记。刚设置的那一期，之前用的没记到，校准一下就准了。")
        }
    }

    private var stopButton: some View {
        TextButton(title: "不再跟踪套餐") { confirmsStop = true }
    }

    // MARK: - 动作

    private func load() {
        guard !loaded else { return }
        loaded = true
        let settings = monitor.planSettings
        if let plan = settings.plan {
            quotaText = Format.gigabytesInput(plan.quotaBytes)
            billingDay = plan.billingDay
        } else {
            // 国内运营商大多按自然月结算。
            billingDay = 1
        }
        if let id = monitor.snapshot.network.cellular?.dataServiceID {
            cardNameText = settings.simNames[id] ?? ""
        }
    }

    private func change(_ action: @escaping @Sendable (any PlanSource) -> Void) {
        Task { await monitor.changePlan(action) }
    }
}

// MARK: - 输入的检查

/// 「30」「2.5」这样按 GB 填的数。
private struct GigabyteInput {
    enum Limit {
        /// 额度：必须大于 0。
        case quota
        /// 运营商显示的已用：可以是 0。
        case calibration
    }

    var bytes: UInt64?
    /// 填了但不能用时的原因。没填时为 nil：按钮不可用就够了，不必责备空白。
    var problem: String?

    /// 比这还大的套餐不像真的，多半是把 MB 当成 GB 填了。
    static let maximumGB: Double = 10_000

    static func parse(_ text: String, limit: Limit) -> GigabyteInput {
        let cleaned = text.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "，", with: ".")
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "。", with: ".")
        guard !cleaned.isEmpty else { return GigabyteInput() }
        // Double("nan")、Double("inf") 也能解析出来，要另外排除。
        guard let value = Double(cleaned), value.isFinite,
              cleaned.allSatisfy({ $0.isNumber || $0 == "." || $0 == "-" }) else {
            return GigabyteInput(problem: "要填数字，比如 30 或 2.5。")
        }
        if value < 0 {
            return GigabyteInput(problem: "不能是负数。")
        }
        if limit == .quota && value == 0 {
            return GigabyteInput(problem: "额度要大于 0。")
        }
        if value > maximumGB {
            return GigabyteInput(problem: "超过 10000 GB 了，是不是把 MB 当成 GB 填了？")
        }
        return GigabyteInput(bytes: UInt64((value * Format.bytesPerGB).rounded()))
    }
}

// MARK: - 零件

/// 一节：标题 + 内容。节与节之间只靠留白分开。
private struct Block<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct Paragraph: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Palette.inkSecondary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 要用户留意的一段话：左边一道竖线，不是卡片。
private struct Note<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Rectangle()
                .fill(Palette.ink)
                .frame(width: 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                content
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// 名称在上，输入在下，底下一道线；正在输入时线加深。
private struct InputField<Content: View>: View {
    var label: String
    var focused: Bool
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityHidden(true)
            content
                .frame(minHeight: 44)
            Rectangle()
                .fill(focused ? Palette.ink : Palette.hairline)
                .frame(height: focused ? 1.5 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 输入不对的原因。
private struct Problem: View {
    var text: String

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: "exclamationmark.circle")
        }
        .font(.subheadline)
        .foregroundStyle(Palette.warning)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// 墨色实心的按钮，没有阴影和渐变。不可用时退成槽的颜色。
private struct PrimaryButton: View {
    var title: String
    var enabled: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(enabled ? Palette.paper : Palette.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(enabled ? Palette.ink : Palette.hairline, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// 次要的动作：墨色文字加下划线。
private struct TextButton: View {
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Palette.ink)
                .underline()
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

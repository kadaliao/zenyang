import SwiftUI

/// 单屏主界面：先回答「怎样」，再给数据。
struct MainView: View {
    var monitor: SystemMonitor
    var exits: ExitMonitor

    @State private var showsAbout = false
    @State private var showsPlan = false
    @ScaledMetric(relativeTo: .largeTitle) private var verdictSize: CGFloat = 32
    @ScaledMetric(relativeTo: .title) private var chartHeight: CGFloat = 156

    private let margin: CGFloat = 20

    var body: some View {
        let snapshot = monitor.snapshot
        let verdict = monitor.verdict

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, margin)

                Text(verdict.displaySentence)
                    .font(.system(size: min(verdictSize, 44), weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, margin)
                    .padding(.top, 6)
                    .accessibilityAddTraits(.isHeader)

                SpeedReadout(rate: snapshot.traffic.rate)
                    .padding(.horizontal, margin)
                    .padding(.top, 20)

                // 曲线不加左右边距：出血到屏幕边缘。
                MirrorChart(history: monitor.history, lastPlotTime: monitor.lastPlotTime)
                    .frame(height: min(chartHeight, 220))
                    .padding(.top, 10)

                ConnectionLine(
                    network: snapshot.network,
                    cardName: snapshot.network.dataCardName(names: monitor.planSettings.simNames),
                    tint: Palette.tint(for: verdict.level(for: .network))
                )
                    .padding(.horizontal, margin)
                    .padding(.top, 12)

                hairline
                    .padding(.top, 14)

                ClaudeExitRow(result: exits.results[.claude], isChecking: exits.isChecking, recheck: exits.recheck)
                    .padding(.horizontal, margin)
                    .padding(.vertical, 12)

                hairline

                ReadingList(
                    snapshot: snapshot, verdict: verdict, hasBaseline: monitor.hasBaseline,
                    plan: monitor.planUsage, openPlan: { showsPlan = true }
                )
                    .padding(.horizontal, margin)
                    .padding(.top, 14)

                hairline
                    .padding(.top, 24)

                ExitDetail(results: exits.results)
                    .padding(.horizontal, margin)
                    .padding(.top, 24)

                DetailSection(
                    snapshot: snapshot, sessionTraffic: monitor.sessionTraffic,
                    simNames: monitor.planSettings.simNames
                )
                    .padding(.horizontal, margin)
                    .padding(.top, 24)
                    .padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        // 再大就一屏只剩一两行了；大数字另有 @ScaledMetric 的上限。
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .defaultScrollAnchor(Self.initialAnchor)
        .background(Palette.paper.ignoresSafeArea())
        .onChange(of: snapshot.network.exitKey) { exits.networkChanged() }
        .sheet(isPresented: $showsAbout) {
            AboutSheet()
        }
        .sheet(isPresented: $showsPlan) {
            PlanSheet(monitor: monitor)
        }
        // 控制中心的「本期流量」控件点开 App 时，直接到套餐页。
        // 请求可能比界面先到（冷启动），也可能后到（App 已经开着），所以出现时取一次、收到通知再取一次。
        .onAppear(perform: openRequestedPage)
        .onReceive(NotificationCenter.default.publisher(for: PageRequest.didChange)) { _ in
            openRequestedPage()
        }
        #if DEBUG
        // 调试时用启动参数 `-showAbout YES`、`-showPlan YES` 一打开就弹出说明页、套餐页，方便截图。
        .onAppear {
            if UserDefaults.standard.bool(forKey: "showAbout") { showsAbout = true }
            if UserDefaults.standard.bool(forKey: "showPlan") { showsPlan = true }
        }
        #endif
    }

    private func openRequestedPage() {
        switch PageRequest.take() {
        case .dataPlan:
            showsAbout = false
            showsPlan = true
        case nil:
            break
        }
    }

    private var header: some View {
        HStack {
            Text("怎样")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityHidden(true)
            Spacer()
            Button {
                showsAbout = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 19))
                    .foregroundStyle(Palette.inkSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .padding(.trailing, -12)
            .accessibilityLabel("说明")
        }
        .frame(height: 44)
    }

    /// 调试时用启动参数 `-scrollToBottom YES` 直接停在底部，方便截明细的图。
    private static var initialAnchor: UnitPoint? {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "scrollToBottom") { return .bottom }
        // `-scrollTo 0.6` 停在中间某处，0 是顶、1 是底。截商店图用。
        let position = UserDefaults.standard.double(forKey: "scrollTo")
        if position > 0 { return UnitPoint(x: 0.5, y: position) }
        #endif
        return nil
    }

    private var hairline: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(height: 0.5)
            .padding(.horizontal, margin)
    }
}

private extension NetworkStatus {
    /// 这几样变了，出口多半也变了。IPv6 临时地址会自己轮换，不算。
    var exitKey: String { "\(kind)|\(ipv4Address ?? "")|\(isVPNActive)" }
}

#Preview {
    MainView(monitor: SystemMonitor(sampler: PreviewSampler()), exits: ExitMonitor())
}

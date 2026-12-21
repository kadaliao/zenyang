import SwiftUI
import WidgetKit

@main
struct ZenyangApp: App {
    @State private var monitor: SystemMonitor
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if DEBUG
        if let scenario = DebugScenario.current {
            let verdict = scenario.verdict
            _monitor = State(initialValue: SystemMonitor(
                sampler: scenario.sampler,
                planSource: scenario.planSource,
                assess: { _, _ in verdict }
            ))
            return
        }
        #endif
        _monitor = State(initialValue: SystemMonitor())
    }

    var body: some Scene {
        WindowGroup {
            MainView(monitor: monitor)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active:
                monitor.start()
            case .background:
                monitor.stop()
                // 先记一笔账，再让小组件重测：它们读的是同一本账。
                // 小组件平时十几分钟才刷新一次，用户刚看过 App，趁机让它跟上。
                Task {
                    await monitor.refreshPlan()
                    WidgetCenter.shared.reloadAllTimelines()
                }
            default:
                break
            }
        }
    }
}

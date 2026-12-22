import SwiftUI
import WidgetKit

@main
struct ZenyangApp: App {
    @State private var monitor: SystemMonitor
    @State private var exits: ExitMonitor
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
            _exits = State(initialValue: ExitMonitor(checker: ScenarioExitChecker(scenario: scenario)))
            return
        }
        #endif
        _monitor = State(initialValue: SystemMonitor())
        _exits = State(initialValue: ExitMonitor())
    }

    var body: some Scene {
        WindowGroup {
            MainView(monitor: monitor, exits: exits)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active:
                monitor.start()
                exits.start()
                // App 在前台时刷新小组件不占每天的额度。
                WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.netSpeed)
            case .background:
                monitor.stop()
                exits.stop()
                // 先记一笔账，再让小组件重测：它们读的是同一本账。
                // 小组件平时隔好一阵才刷新一次，用户刚看过 App，趁机让它跟上。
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

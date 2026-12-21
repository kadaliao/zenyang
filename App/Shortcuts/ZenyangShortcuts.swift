import AppIntents

/// 让两个动作不用配置就出现在「快捷指令」和 Spotlight 里，也能用 Siri 说出来。
/// 每句短语都必须带上应用名。
struct ZenyangShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckPhoneStatusIntent(),
            phrases: [
                "用\(.applicationName)查看手机状态",
                "\(.applicationName)查看手机状态",
                "在\(.applicationName)里看手机状态",
            ],
            shortTitle: "手机状态",
            systemImageName: "gauge.with.dots.needle.67percent"
        )
        AppShortcut(
            intent: CheckDataPlanIntent(),
            phrases: [
                "用\(.applicationName)查看本期流量",
                "\(.applicationName)查看本期流量",
                "在\(.applicationName)里看流量还剩多少",
            ],
            shortTitle: "本期流量",
            systemImageName: "cellularbars"
        )
    }
}

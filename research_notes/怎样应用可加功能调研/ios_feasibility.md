# iPhone 上架应用用公开接口能做/不能做的「设备状态 / 网络监控」功能（截至 2026-12，iOS 17–27）

> 说明：Apple 文档链接多数用 `developer.apple.com/tutorials/data/documentation/...md` 形式抓取（与网页版同一内容，页脚为 © 2026，即当前版本）。标注「未在本次逐页核实」的内容来自既有知识，只放在 Inferences 里，写报告时请按需复核。
> 本次调研的 tool 调用约 35 次，部分 Apple 论坛帖子返回 HTTP 429 未能读取正文，已在 Gaps 里注明。

## 总表：候选功能 → 可行性（汇总，细节和来源见后面各节）

### Takeaway
网速主角相关的功能里，「App 前台 / 小组件 / 一次性主动测速 / 连接级 RTT」都能合规做；「灵动岛持续实时网速」「蜂窝信号格数」「Wi-Fi RSSI」「系统级/分应用流量」「电池健康与循环次数」「AirPods 电量」「静音开关」没有公开接口，只能靠保活或绕路，审核风险高或干脆不可行。

### Cited Findings

| 候选功能 | 结论 | 框架 / 接口 | 权限 / entitlement / Info.plist | 系统限制 | 审核风险 | 来源 |
|---|---|---|---|---|---|---|
| 灵动岛 / 实时活动显示网速（App 在前台时） | 可行 | ActivityKit `Activity.request/update` + WidgetKit `ActivityConfiguration` | `NSSupportsLiveActivities = YES` | 最长活跃 8 小时，锁屏最多保留 12 小时；静态+动态数据合计 ≤ 4 KB；实时活动自身沙盒不能联网、不能拿定位 | 低 | [ActivityKit 文档](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) |
| 灵动岛在 App 退后台后持续更新网速 | 有条件可行（必须让 App 在后台持续运行，合规手段只有与功能真实相关的后台模式） | 同上；后台更新「例如用 BackgroundTasks」 | 若用定位保活：定位权限 + `UIBackgroundModes: location` | 没有后台模式时 App 很快被挂起，无法采样；推送方案对本机网速无意义（服务器不知道本机网速） | 高：2.5.4「后台服务只能用于其本来用途」 | [ActivityKit 文档](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)、[审核指南 2.5.4](https://developer.apple.com/app-store/review/guidelines/) |
| 主屏 / 锁屏小组件显示网速 | 可行（但只是「最近一次的快照」） | WidgetKit 时间线 + App 前台时 `WidgetCenter.reloadTimelines` + AppIntent 按钮 | 无 | 常看的小组件每天约 40–70 次刷新，约 15–60 分钟一次；时间线条目间隔建议 ≥ 约 5 分钟；App 在前台、按钮触发 AppIntent 时不计预算 | 低 | [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date) |
| 小组件「看起来在动」 | 有条件可行：只能让时间/倒计时/进度条自己走，不能让网速数字自己变 | `Text(date, style: .timer/.relative)`、`Text(timerInterval:)`、`ProgressView(timerInterval:)` | 无 | 只对时间类内容有效 | 低 | [Displaying dynamic dates](https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates) |
| 控制中心 / 锁屏控件 / 操作按钮入口（iOS 18+） | 可行 | WidgetKit `ControlWidget` + `ControlValueProvider` + AppIntent | 无 | 状态刷新靠 App 请求 reload；有开发者反映在 App 外运行的 intent 里 reload 不可靠 | 低 | [WWDC24 10157](https://developer.apple.com/videos/play/wwdc2024/10157/)、[ControlValueProvider](https://developer.apple.com/documentation/widgetkit/controlvalueprovider)、[论坛 763689](https://developer.apple.com/forums/thread/763689) |
| Wi-Fi 名称（SSID/BSSID） | 有条件可行 | `NEHotspotNetwork.fetchCurrent` | `com.apple.developer.networking.wifi-info`（Access WiFi Information）**且** 满足四者之一：精确定位授权 / 本 App 用 NEHotspotConfiguration 配的当前网络 / 有活跃 VPN 配置 / 有活跃 NEDNSSettingsManager 配置 | 只返回 SSID、BSSID、安全类型 | 低（需写清定位用途） | [fetchCurrent 文档](https://developer.apple.com/documentation/networkextension/nehotspotnetwork/fetchcurrent(completionhandler:)) |
| Wi-Fi 信号强度 RSSI / 链路速率 | 不可行 | `fetchCurrent` 明确「不填充其他字段」，signalStrength 恒为 0 | — | — | — | [fetchCurrent 文档](https://developer.apple.com/documentation/networkextension/nehotspotnetwork/fetchcurrent(completionhandler:))、[论坛 733598](https://developer.apple.com/forums/thread/733598)、[论坛 835163](https://developer.apple.com/forums/thread/835163) |
| 蜂窝制式（4G/5G NSA/SA）、哪张卡在跑数据 | 可行 | CoreTelephony `serviceCurrentRadioAccessTechnology`、`dataServiceIdentifier`、`CTServiceRadioAccessTechnologyDidChange` | 无 | — | 低 | [CTTelephonyNetworkInfo](https://developer.apple.com/documentation/coretelephony/cttelephonynetworkinfo) |
| 运营商名称、MCC/MNC | 不可行（iOS 16.4 SDK 起返回 "--" / 65535，无替代） | `CTCarrier`（已废弃） | — | — | — | [论坛 714876](https://developer.apple.com/forums/thread/714876) |
| 是否插卡 `isSIMInserted`（iOS 18） | 不可行（对普通应用） | `CTSubscriber.isSIMInserted` | `com.apple.developer.coretelephony.sim-inserted`，DTS 称仅供运营商 App | — | — | [论坛 772078](https://developer.apple.com/forums/thread/772078)、[论坛 758188](https://developer.apple.com/forums/thread/758188) |
| 蜂窝信号格数 / dBm | 不可行 | 无公开接口 | — | — | 私有接口 → 2.5.1 拒审 | [论坛 53249](https://developer.apple.com/forums/thread/53249)（标题检索结果，见 Gaps） |
| 系统级蜂窝用量 / 分应用流量 | 不可行（系统数据）；有条件可行（自己用本机隧道统计） | 无系统 API；可用 NetworkExtension packet tunnel 自计 | VPN/NE entitlement；5.4：必须以**组织**身份上架、用 NEVPNManager、隐私承诺 | 与用户自己的 VPN/代理互斥（推断）；耗电 | 高 | [审核指南 5.4](https://developer.apple.com/app-store/review/guidelines/) |
| 设备启动以来本机网卡累计流量 | 可行（已在用的 getifaddrs 计数可直接累加） | getifaddrs / sysctl | 无 | 只在 App 运行时能采样 | 低 | 见「套餐流量」一节 |
| 电池健康 / 循环次数 / 充电功率 / 电池温度 | 不可行（公开接口）；有条件可行（用户手动导出「分析数据」日志分享给 App 解析） | 无公开 API；IOKit 属私有 | 用户需开启「共享 iPhone 分析」 | 日志生成有延迟；iOS 18 后有用户反映日志不再出现 | IOKit 高（拒审）；日志解析未知 | [论坛 734866](https://developer.apple.com/forums/thread/734866)、[iFixit](https://www.ifixit.com/Info/How_to_Share_Your_iPhone_Analytics_File)、[Apple 社区 255805928](https://origin-discussions2-us-dr-prz.apple.com/thread/255805928) |
| 主动测速（下载/上传吞吐） | 可行（需选对测速服务器） | URLSession / Network framework | 无 | Cloudflare 测速端点现在要求带令牌；M-Lab 有 AUP 和令牌；Apple mensura 未对第三方开放说明 | 低 | 见「主动测速」一节 |
| 延迟 / 抖动 / 丢包代理指标 | 可行 | `NWConnection.DataTransferReport.PathReport`（`transportSmoothedRTT`、`transportMinimumRTT`、`transportRTTVariance`、重传字节数） | 无 | 只针对本 App 自己的连接 | 低 | [PathReport 文档](https://developer.apple.com/documentation/network/nwconnection/datatransferreport/pathreport) |
| ICMP ping | 可行（SOCK_DGRAM ICMP，SimplePing 样例） | BSD socket | 无 | 没有高层 API（Quinn 提过增强请求） | 低 | [SimplePing](https://developer.apple.com/library/archive/samplecode/SimplePing/Listings/README_md.html)、[论坛 724595](https://developer.apple.com/forums/thread/724595) |
| 公网 IP / 归属地 / 运营商 | 可行（需外部服务） | URLSession | 隐私政策披露 | 境外服务在大陆可达性不保证 | 中（5.1.1/5.1.2 披露） | 见「公网 IP」一节 |
| 局域网设备扫描 | 有条件可行 | Network framework / Bonjour（`NWBrowser`） | `NSLocalNetworkUsageDescription`；`NSBonjourServices`；组播/广播或浏览全部服务类型需申请 `com.apple.developer.networking.multicast` | 后台时未授权直接被拒；不能拿 MAC/厂商（推断） | 低–中 | [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy) |
| 后台监测 + 通知（低电量、存储、过热、流量超额） | 有条件可行（只能「尽力而为」，不保证时效） | BGTaskScheduler `BGAppRefreshTask` + 本地通知 | `UIBackgroundModes: fetch` + `BGTaskSchedulerPermittedIdentifiers` | 执行时机由系统决定，开发者实测有时一天一次、夜里挂起 6–12 小时 | 低 | [论坛 862563](https://developer.apple.com/forums/thread/862563)、[论坛 725675](https://developer.apple.com/forums/thread/725675) |
| 快捷指令 / Siri / Spotlight / 操作按钮 | 可行 | App Intents（AppShortcutsProvider）、ControlWidget | 无 | — | 低 | 见「快捷指令」一节 |
| AirPods / 蓝牙耳机电量 | 不可行 | 无公开 API | — | — | — | [论坛 827650](https://developer.apple.com/forums/thread/827650)、[论坛 81807](https://developer.apple.com/forums/thread/81807) |
| 静音开关状态 | 不可行（只有「播放静音音频计时」的启发式） | — | — | — | 启发式本身合规 | [论坛 95887](https://developer.apple.com/forums/thread/95887) |

### Inferences
- 「网速主角」的合规上限：App 前台时实时（1 秒级）显示 + 前台期间同步刷新实时活动 / 小组件；离开前台后，小组件和实时活动只能显示「最后一次采样值」并配合 `staleDate` 标注过期。
- 想要「灵动岛常驻实时网速」，只能用后台定位等方式保活，这是市面同类应用的做法（见第 1 节），但它与 2.5.4 冲突，属于「可能过审、随时可能被拒或下架」的灰色做法，不建议作为主功能。

### Gaps
- 每一项在 iOS 27 的「最新变化」只能确认到 WidgetKit 新的超大竖版尺寸和灵动岛横屏 / 宽度受限环境值；其余框架（NetworkExtension +19、CoreTelephony +3、BackgroundTasks +4/-1 个新 API 等）的具体符号名未能确认，见最后一节。

## 1. 灵动岛 / 实时活动显示实时网速

### Takeaway
官方允许 App 在后台时更新实时活动（「例如用 BackgroundTasks」），但 App 本身在后台没法持续运行和采样；推送方案又不适用于「本机网速」。所以合规的持续更新只在 App 前台或有正当后台模式时成立。市面上「灵动岛网速」类应用看来靠后台定位保活，用户反映耗电、发热。

### Cited Findings
- 时长：实时活动最长活跃 8 小时，之后系统结束它并从灵动岛移除；锁屏上最多再保留 4 小时，合计最多 12 小时。 — [Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- 数据：静态+动态数据（含 ActivityKit 更新和推送）合计不得超过 4 KB。 — [同上](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- 沙盒：「每个实时活动在自己的沙盒中运行，和小组件不同，它不能访问网络或接收位置更新」，动态数据只能由 App 里的 ActivityKit 或 ActivityKit 推送更新。 — [同上](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- 启动/后台更新：一般要求 App 在前台启动实时活动；「App 在后台运行时可以更新或结束实时活动，例如使用 BackgroundTasks」；在后台启动可通过实现 `LiveActivityIntent` 的 App Intent，例如放在控制中心的控件。 — [同上](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- 预定启动：可用 `request(...startDate:)` 在指定时间启动，必须带 `AlertConfiguration`；还有 `ActivityStyle.transient` 临时实时活动（锁屏、收起或点击外部即结束）。 — [同上](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- 动画：系统忽略自定义动画修饰符，用系统时序；Text 变化有模糊过渡，计时文字可用 `.numericText(countsDown:)`；息屏显示（Always-On）时不做动画。 — [同上](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- 推送频率预算：系统每小时有一定 ActivityKit 推送预算；`apns-priority: 10` 计入预算，超了会被限流；`5` 不计入预算；需要每分钟多次更新可在 Info.plist 加 `NSSupportsLiveActivitiesFrequentUpdates = YES`，用户可在设置中关掉，用 `frequentPushesEnabled` 检测。文档把这个键放在「推送」语境下描述。 — [Starting and updating Live Activities with ActivityKit push notifications](https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications)
- push-to-start：iOS 17.1 及更早不能用推送启动；之后可用 `pushToStartTokenUpdates` 获取令牌远程启动，payload 必须带 `alert`；iOS 18 起可用 `input-push-channel`（广播频道）或 `input-push-token: 1` 启动；广播推送不能用来启动。 — [同上](https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications)
- 2026 年文档列出的显示位置：灵动岛、CarPlay、Mac 菜单栏、配对的 Apple Watch、锁屏、StandBy；实时活动可在 iPhone、iPad、Mac 上使用。 — [同上](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- iOS 27 相关：灵动岛紧凑/最小样式会在横屏、iPhone Duo、iPhone 18 Pro 同时显示两个实时活动等情况下宽度受限，用新环境值 `isDynamicIslandLimitedInWidth` 适配；iPhone 18 Pro 可同时显示两个实时活动。 — [同上](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)、[WWDC26 Session 223 摘要](https://wwdc.ai/2026/223)、[WWDC26 Live Activities essentials](https://developer.apple.com/videos/play/wwdc2026/223/)
- WWDC26 的实时活动 Session 只把「前台本地更新 + 后台推送更新」作为更新方式，未宣布新的本地后台更新能力，也未提更新频率或时长上限的变化。 — [WWDC26 Session 223 摘要](https://wwdc.ai/2026/223)
- iOS 26 的 `BGContinuedProcessingTask`：系统把任务进度显示在一个实时活动里，用户可在那里取消；开发者反映设备真正锁屏后任务会暂停/失败，且无法区分停止原因；有人总结它适合「CPU 密集、进度和完成时间可预期」的任务。 — [BGContinuedProcessingTask 文档](https://developer.apple.com/documentation/backgroundtasks/bgcontinuedprocessingtask)、[论坛 796138](https://developer.apple.com/forums/thread/796138)、[论坛 818889](https://developer.apple.com/forums/thread/818889)、[论坛 804919](https://developer.apple.com/forums/thread/804919)
- 审核 2.5.4：「多任务应用只能将后台服务用于其预期用途：VoIP、音频播放、定位、任务完成、本地通知等。」 — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- 开发者论坛中有多起因声明后台定位却没有对应可见功能、或后台音频被判 2.5.4 而拒审的案例。 — [论坛 118275](https://developer.apple.com/forums/thread/118275)、[论坛 826849](https://developer.apple.com/forums/thread/826849)、[论坛 771202](https://developer.apple.com/forums/thread/771202)
- 竞品实例「灵动岛网速」（2022 年上架，最低 iOS 16.1，约 900 个评分 4.0 分，最近版本 1.3.3）：在灵动岛显示网速、CPU、内存、实时位置；商店页注明「此 App 即使未打开时也可能会使用你的位置信息，可能会影响电池续航」；有用户评论问为什么看网速要开定位，另有评论说过一段时间自己关掉；差评集中在耗电和发热。 — [App Store 页面](https://apps.apple.com/cn/app/id6444196816)
- 另一款「悬浮灵动岛」称数据来自「移动互联网络、GPS、手机传感器」。 — [App Store 页面](https://apps.apple.com/cn/app/id6444780894)

### Inferences
- 本机网速只能在本机测得，服务器不知道，所以「推送更新」「频繁推送键」「push-to-start」都解决不了「灵动岛实时网速」的问题（除非把采样上报服务器再推回来，那仍然需要 App 在后台采样，没有意义）。
- 合规可行的形态：用户在 App 里点「开始监测」→ App 前台期间每秒/每几秒 `update`；App 退后台后实时活动停在最后一次值并通过 `staleDate` 显示「已过期」；用户回到 App 再继续。也可以在「主动测速」进行中用实时活动显示进度（测速是有限时长、用户发起的任务，可配合 `beginBackgroundTask` 或 iOS 26 的 `BGContinuedProcessingTask` 跑完）。
- 竞品靠「后台持续定位」保活来持续采样网速，这与 2.5.4 所说「仅用于预期用途」冲突；它已经上架数年说明审核未必每次都拦，但被拒/被要求删除后台定位的风险一直存在，而且耗电发热会直接体现在差评里。音频保活（播放静音音频）和画中画保活同理，均属 2.5.4 风险做法（推断，未找到针对网速类 App 的具体拒审记录）。
- NetworkExtension 的 packet tunnel 进程可以常驻，但能否从 NE 扩展里直接驱动 ActivityKit 更新，本次未找到依据（见 Gaps），且会引入 5.4 的全部要求。

### Gaps
- 未找到 Apple 对「App 在后台用 BackgroundTasks 更新实时活动」的具体频率上限说明；论坛相关帖子（748569、776031）读取时返回 429。
- `NSSupportsLiveActivitiesFrequentUpdates` 是否影响本地（非推送）更新，论坛上有人问过但无定论。
- 未找到「灵动岛网速」类应用因后台定位被拒或下架的公开记录，也未找到它们确切技术实现的逆向分析；「靠后台定位保活」是根据商店页隐私说明和用户评论的推断。
- iOS 27 是否放宽实时活动的 8 小时上限：未能确认（2026 年文档仍写 8 小时 + 4 小时）。

## 2. 小组件刷新（WidgetKit、StandBy、控制中心、锁屏、Watch Smart Stack）

### Takeaway
小组件做不到实时网速：常看的小组件每天约 40–70 次刷新；系统走时的 Text 只能让时间/倒计时动，不能让网速动。iOS 26 加了小组件推送刷新（也受预算限制），iOS 27 只加了一个超大竖版尺寸，刷新预算没有放宽的迹象。

### Cited Findings
- 预算：每个小组件有 24 小时预算，常看的小组件一般 40–70 次刷新，约每 15–60 分钟一次；系统需要几天学习用户习惯；时间线条目间隔应至少约 5 分钟。 — [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
- 不计入预算的情况：App 在前台；App 有活跃的音频或导航会话；App 是当前「正在播放」应用；小组件执行 App Intent（点按钮/开关）；小组件执行动画；区域设置、动态字体或辅助功能设置变化。 — [同上](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
- StandBy：系统以自定的频率刷新小组件显示，不计入预算。 — [同上](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
- WidgetKit 推送（iOS 26 引入）：推送等同于让 WidgetKit 重载时间线，系统对推送有预算、择机送达，是时间线的补充；用 `WidgetPushHandler` 接收令牌，不能用 UserNotifications 注册。有开发者反映推送返回 200 但 `getTimeline()` 没被调用。 — [Updating widgets with WidgetKit push notifications](https://developer.apple.com/documentation/widgetkit/updating-widgets-with-widgetkit-push-notifications)、[WidgetPushHandler](https://developer.apple.com/documentation/widgetkit/widgetpushhandler)、[WWDC25 Session 278](https://developer.apple.com/videos/play/wwdc2025/278/)、[论坛 839182](https://developer.apple.com/forums/thread/839182)、[论坛 795627](https://developer.apple.com/forums/thread/795627)
- 自动走时：`Text(date, style: .relative/.offset/.timer/.date/.time)`、`Text(start...end)`、`ProgressView(timerInterval:countsDown:)`、`Text(timerInterval:pauseTime:countsDown:showsHours:)`，在小组件不运行时也会持续更新显示。 — [Displaying dynamic dates in widgets](https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates)
- iOS 27（WWDC26 Session 277）：iOS/iPadOS/macOS 27 新增系统超大竖版尺寸（visionOS 26 首发）；没有描述新的重载行为；App 在前台请求的重载也可能被节流，建议在进入后台时做最后一次重载；开发者模式下可解除预算限制用于测试。 — [WidgetKit foundations – WWDC26](https://developer.apple.com/videos/play/wwdc2026/277/)
- 第三方 SDK 差异统计：WidgetKit 在 iOS 27 SDK 新增 2 个 API，无废弃或移除。 — [miniswift.run WidgetKit diff](https://miniswift.run/whats-new/widgetkit/)
- 控件（iOS 18）：可放在控制中心、锁屏和操作按钮；`ControlValueProvider` 先给同步预览值，渲染时再异步取真实值；状态变化时 App 可请求重载。 — [WWDC24 Session 10157](https://developer.apple.com/videos/play/wwdc2024/10157/)、[ControlValueProvider](https://developer.apple.com/documentation/widgetkit/controlvalueprovider)、[Updating controls locally and remotely](https://developer.apple.com/documentation/widgetkit/updating-controls-locally-and-remotely)
- 有开发者反映，在 App 进程外运行的 AppIntent 里调用 `reloadAllControls` 不可靠，只有在运行中的 App 里调用才确定生效。 — [论坛 763689](https://developer.apple.com/forums/thread/763689)
- Apple Watch Smart Stack 上小组件会自动出现；实时活动可声明 `.supplementalActivityFamilies([.small])` 为 Watch Smart Stack 和 CarPlay 提供专门布局。 — [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)、[WWDC26 Session 223 摘要](https://wwdc.ai/2026/223)

### Inferences
- 小组件的现实做法：显示「最近一次网速 + 采样时间」，并用 `Text(lastSample, style: .relative)` 显示「X 分钟前」——这个时间会自己走，给人「在动」的感觉，同时诚实提示数据新旧。
- AppIntent 刷新按钮（已实现）不计入预算，是让用户随手刷新的最佳方式；但按钮触发的 intent 运行时间短，测网速只能做 1–2 秒的轻量采样。
- StandBy 的刷新不计预算，但仍由系统决定频率，不能当实时显示用。
- 控件适合「一键开始测速 / 打开 App 某页 / 开始实时活动（LiveActivityIntent）」，不适合常驻显示数值。

### Gaps
- iOS 26/27 是否改变 40–70 次/天的预算：文档未写变化，Session 277 也没提，视为「未变化，但未获官方明确声明」。
- Watch Smart Stack 能否展示 iPhone 端的普通小组件（非实时活动）需要 watchOS 端扩展，本次未细查。

## 3. Wi-Fi 名称（SSID）和 Wi-Fi 信号强度

### Takeaway
SSID/BSSID 可以拿：需要 Access WiFi Information entitlement，再满足四个条件之一（最常用的是精确定位授权）。RSSI 和链路速率没有公开接口。

### Cited Findings
- `fetchCurrent` 返回的对象只含当前 SSID、BSSID 和安全类型，「不填充其他字段」；不满足条件时回调 `nil`。 — [fetchCurrent 文档](https://developer.apple.com/documentation/networkextension/nehotspotnetwork/fetchcurrent(completionhandler:))
- 条件（满足至少一项）：使用 CoreLocation 且拿到**精确**定位授权；当前 Wi-Fi 是本 App 用 `NEHotspotConfiguration` 配置的；App 安装了活跃的 VPN 配置；App 安装了活跃的 `NEDNSSettingsManager` 配置。另外**必须**有 `com.apple.developer.networking.wifi-info` entitlement。 — [同上](https://developer.apple.com/documentation/networkextension/nehotspotnetwork/fetchcurrent(completionhandler:))
- 开发者实测 `signalStrength` 在 iOS 16 恒为 0、iOS 18 恒为 0.0；Apple DTS 称要拿信号强度只能提增强请求。 — [论坛 733598](https://developer.apple.com/forums/thread/733598)、[论坛 835163](https://developer.apple.com/forums/thread/835163)、[论坛 128844](https://developer.apple.com/forums/thread/128844)
- 也有开发者报告间歇性返回 nil 或 "invalid result code [1]"。 — [论坛 740020](https://developer.apple.com/forums/thread/740020)、[论坛 748672](https://developer.apple.com/forums/thread/748672)
- Wi-Fi 接口名不要写死 `en0`，应通过 getifaddrs + `SIOCGIFFUNCTIONALTYPE` 判断接口类型。 — [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)

### Inferences
- 显示 SSID 的代价是向用户要精确定位权限（Info.plist `NSLocationWhenInUseUsageDescription`），用途说明要写成「用于显示当前连接的 Wi-Fi 名称」，不必申请后台定位。
- `NEHotspotHelper` 能拿到信号强度，但它的 entitlement 只发给热点运营商一类的应用（未在本次逐页核实），普通状态类应用不可行。
- 「Wi-Fi 质量」可以用连接级 RTT、重传等指标（第 7 节）间接表示，替代 RSSI。

### Gaps
- 小组件扩展里能否直接调 `fetchCurrent`（需要扩展也有 entitlement 和定位授权）未在本次核实；稳妥做法是 App 取得后写入 App Group 共享给小组件。
- iOS 26/27 是否新增 Wi-Fi 信号相关公开 API：未能确认（未发现迹象）。iOS 26 的 Wi-Fi Aware 是设备间直连框架，与读取当前 Wi-Fi 信号无关（本次未读到其 Session 正文）。

## 4. 蜂窝信号强度、运营商名称、双卡信息

### Takeaway
能拿到每张卡当前的制式（LTE / NR NSA / NR SA 等）和「哪张卡在跑数据」；运营商名称、MCC/MNC 自 iOS 16.4 SDK 起返回占位值；信号格数 / dBm 没有公开接口。

### Cited Findings
- `CTTelephonyNetworkInfo` 当前未废弃的接口：`dataServiceIdentifier`（当前提供数据的服务）、`delegate`（数据服务变化回调）、`serviceCurrentRadioAccessTechnology`（每个服务当前的接入制式字典）、`CTServiceRadioAccessTechnologyDidChange` 通知 / `RadioAccessTechnologyDidChangeMessage`。`subscriberCellularProvider`、`serviceSubscriberCellularProviders`、`currentRadioAccessTechnology` 等都已列入 Deprecated。 — [CTTelephonyNetworkInfo 文档](https://developer.apple.com/documentation/coretelephony/cttelephonynetworkinfo)
- 用 iOS 16.4 及以后 SDK 构建的 App，`CTCarrier` 返回静态值 "--" 和 65535；DTS 称整个 CTCarrier 已废弃且没有替代。 — [论坛 714876](https://developer.apple.com/forums/thread/714876)、[论坛 730010](https://developer.apple.com/forums/thread/730010)、[carrierName 文档](https://developer.apple.com/documentation/coretelephony/ctcarrier/carriername)
- iOS 18 的 `CTSubscriber.isSIMInserted` 需要 `com.apple.developer.coretelephony.sim-inserted` entitlement，DTS 表示只供运营商 App，用于其他目的不合适。 — [论坛 772078](https://developer.apple.com/forums/thread/772078)、[论坛 758188](https://developer.apple.com/forums/thread/758188)、[论坛 759935](https://developer.apple.com/forums/thread/759935)
- iOS 27 SDK 中 CoreTelephony 新增 3 个 API（具体名称未列出）。 — [miniswift.run 汇总](https://miniswift.run/whats-new/)

### Inferences
- 双卡场景可显示「主卡/副卡各自的制式 + 当前数据卡」，但无法显示运营商名称（只能让用户自己给卡起名）。
- 用户常要的「5G SA / NSA」区分可以通过 `CTRadioAccessTechnologyNR` 与 `CTRadioAccessTechnologyNRNSA` 常量实现（常量名来自 Radio Access Technology Constants，本次未逐个核实）。
- 用公网 IP 查询（第 8 节）可间接推断「数据走的是哪家运营商」，作为运营商名称的替代。

### Gaps
- 未能确认 iOS 27 CoreTelephony 新增的 3 个 API 是什么、是否面向普通应用。
- 「信号格数 / dBm 无公开接口」：本次只检索到论坛标题（如 [论坛 53249](https://developer.apple.com/forums/thread/53249)），未读到 Apple 工程师的原话；但 CTTelephonyNetworkInfo 的完整接口列表里确实没有任何信号强度接口。

## 5. 套餐流量统计、分应用流量

### Takeaway
系统的蜂窝用量和分应用用量（设置 → 蜂窝网络里那张表）没有公开接口。App 能做的是：用已经在读的网卡计数器自己累计「本机 Wi-Fi / 蜂窝流量」，按用户设的账单日归零；分应用统计只能靠 NetworkExtension 隧道，代价大、审核要求严。

### Cited Findings
- 审核 5.4：提供 VPN 服务的 App 必须使用 NEVPNManager API，只能由以**组织**身份注册的开发者提供；用户使用前须在 App 内明确声明收集哪些数据、如何使用；不得出售、使用或向第三方披露任何数据，并在隐私政策中承诺；家长控制、内容拦截、安全类 App 等「来自获批提供方」的也可以用 NEVPNManager。 — [App Review Guidelines 5.4](https://developer.apple.com/app-store/review/guidelines/)
- 审核 2.5.1：只能用公开 API，且 API 要用于其预期用途。 — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- 老牌流量统计应用 DataMan（最低 iOS 16.6）宣称「直接在 iOS 上实时追踪蜂窝和 Wi-Fi 用量」，按账单日自动归零，隐私标签为「不收集数据」；2013 年的评测提到它为避免 Apple 异议放弃了更细的分应用统计，只保留月度级别。 — [DataMan App Store](https://apps.apple.com/app/id592962356)、[TidBITS 2013](https://tidbits.com/2013/02/28/dataman-pro-returns-again-with-fewer-features/)
- 包隧道（packet tunnel）、App 代理、DNS 代理扩展无论 App 的本地网络权限状态如何都有本地网络访问权。 — [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- iOS 26 起 NetworkExtension 新增基于完整 URL 的内容过滤（NEURLFilter），iOS 27 SDK NetworkExtension 新增 19 个 API（含「按服务的路由排除」）。 — [WWDC25 Session 234](https://developer.apple.com/videos/play/wwdc2025/234/)、[miniswift.run 汇总](https://miniswift.run/whats-new/)

### Inferences
- 网卡计数器做法（已有 getifaddrs/sysctl 基础）：只能在 App 运行时采样，计数器在重启后归零，`if_data` 的 32 位字段会在约 4 GB 回绕，需要用 64 位接口（`NET_RT_IFLIST2` / `if_data64`）或做回绕处理（未在本次逐页核实）。没有后台运行时，采样点之间的增量只要设备没重启就不会丢，所以「每次打开 App / 每次后台刷新时补记」是可行的近似方案；重启前未采样的那段会丢失。
- 包隧道统计分应用流量：packet tunnel 只能看到 IP 包，不知道是哪个 App 发的（推断）；iOS 同时只能有一个活跃 VPN，会和用户自己的 VPN / 代理工具互相顶掉（推断，未在本次核实官方原话）；全量流量过隧道会明显耗电；5.4 要求组织账号与严格的隐私承诺。总体不建议。
- 「流量超额提醒」可以基于自累计数据 + 用户设定的套餐额度 + 后台刷新时检查（不保证及时，见第 10 节）。

### Gaps
- 未找到 Apple 关于「不提供系统流量统计 API」的官方表述，只能从框架接口列表反推。
- NEFilterDataProvider（内容过滤）在 iOS 上对非受监管设备的可用条件（是否需 Family Controls）本次未核实。

## 6. 电池健康度、循环次数、充电功率、电池温度

### Takeaway
没有公开接口。IOKit 读电池属私有接口，会被拒。可行的绕路是让用户自己从「设置 → 隐私与安全性 → 分析与改进 → 分析数据」导出日志文件分享给 App 解析，已有应用这样做，但依赖用户开启「共享 iPhone 分析」，且日志格式无官方文档、iOS 18 后有用户反映找不到相关日志。

### Cited Findings
- Apple 论坛回答：私有 API 会导致拒审；有开发者明确把 IOKit 视为私有框架。 — [论坛 734866](https://developer.apple.com/forums/thread/734866)、[论坛 737607](https://developer.apple.com/forums/thread/737607)
- 有开源项目用 IOKit / 私有手段读电池数据（如 PowerData、UIDeviceListener），这类做法不合规。 — [PowerData](https://github.com/eldoogy/PowerData)、[UIDeviceListener](https://github.com/eldade/UIDeviceListener)
- iPhone 15 起系统设置里能看到循环次数，但这是系统 UI，不是 API。 — [MacRumors](https://www.macrumors.com/2023/09/20/iphone-15-shows-battery-cycle-count/)
- 「电池统计」快捷指令的原理是读分析日志，获取最大容量、当前容量和循环次数；前提是打开「共享 iPhone 分析」，日志可能要 24 小时才生成。 — [iOS Hacker](https://ioshacker.com/how-to/check-iphone-battery-cycle-count-with-a-shortcut)、[Payette Forward](https://www.payetteforward.com/shortcut-check-your-iphones-battery-cycle-count/)
- iFixit：分析文件是纯文本系统文件，可在手机上查看和分享。 — [iFixit](https://www.ifixit.com/Info/How_to_Share_Your_iPhone_Analytics_File)
- 已上架应用 BAST、MochiLog 自称从 Apple 分析日志中提取电池数据；另有应用只提供「估算的循环次数」。 — [BAST](https://apps.apple.com/app/id1641510005)（页面本次未能抓到正文，描述来自检索摘要）、[Battery Health Tool](https://apps.apple.com/us/app/id6446626738)
- 有用户反映 iOS 18 升级后无法再用这个方法查循环次数。 — [Apple 社区](https://origin-discussions2-us-dr-prz.apple.com/thread/255805928)

### Inferences
- 合规可做的电池信息：电量百分比、充电状态、低电量模式、热状态（已有）。「健康度」可做成「导入分析日志」的可选功能：用户手动导出 → 分享到 App（Share Extension 或文档选择器），App 本地解析，不上传；这不调用私有 API，按 5.1.1 数据最小化原则说明清楚即可。但它属于「依赖未公开文件格式」的功能，随时可能失效，应标注为实验性。
- 充电功率 / 电池温度：没有公开来源，分析日志里是否有可用字段未知，不建议承诺。

### Gaps
- 分析日志解析类应用的审核经历（有没有被拒）未找到公开记录。
- iOS 26/27 分析日志里电池字段是否仍存在：未能确认。
- `UIDevice.batteryLevel` 的精度（1% 还是 5% 档）本次未核实。

## 7. 主动测速、延迟 / 抖动 / 丢包、ping、traceroute

### Takeaway
主动测速本身完全合规（URLSession 下载/上传 + 计时）。难点是测速服务器：Cloudflare 的测速端点现在要求令牌（需 Cloudflare 账号用 API 生成），M-Lab NDT7 有使用政策和令牌机制，Apple 的 mensura 端点没有面向第三方的说明。延迟可以用 ICMP（SOCK_DGRAM）或 Network framework 的 RTT 报告。

### Cited Findings
- Cloudflare 测速端点：`GET /__down?bytes=N`、`POST /__up?bytes=N`，主机为 speed.cloudflare.com、h3.speed.cloudflare.com，可并行到 t0–t3.speed.cloudflare.com；每个请求须带授权令牌，只能走 HTTPS；超出令牌字节预算返回 429。 — [Cloudflare measurement endpoints](https://developers.cloudflare.com/network-quality/reference/measurement-endpoints/)
- 令牌由你自己的服务调用 Cloudflare API（`POST /accounts/{account_id}/networkquality/token`）生成后下发给客户端；令牌有效期 10 分钟，字节预算 1 B–32 GiB，不能续期。 — [Cloudflare authorization tokens](https://developers.cloudflare.com/network-quality/guides/authorization-tokens/)、[Get started](https://developers.cloudflare.com/network-quality/get-started/)、[Limits](https://developers.cloudflare.com/network-quality/platform/limits/)
- Cloudflare 开源了测速引擎 `cloudflare/speedtest`。 — [GitHub cloudflare/speedtest](https://github.com/cloudflare/speedtest)
- M-Lab：当前 AUP 2025-07-15 更新；第三方客户端须遵守其隐私政策和 AUP、提供隐私政策链接；数据全部公开，禁止收集敏感个人信息、精确位置；建议自动化集成用泊松过程每天不超过 4 次随机时间测试；iOS 客户端 ndt7-client-ios 为社区维护（Apache 2.0）；ndt7 引入了访问令牌。 — [M-Lab AUP](https://www.measurementlab.net/aup/)、[Developing with M-Lab](https://www.measurementlab.net/develop/)、[Why access tokens](https://measurementlab.net/blog/why-access-tokens)、[M-Lab 隐私政策](https://www.measurementlab.net/privacy/)
- Apple networkQuality：macOS 命令行工具默认用 `https://mensura.cdn-apple.com/api/v1/gm/config`，可用 `-C` 指定自定义配置 URL；有开源服务端规范，可自建兼容服务器；未找到 Apple 允许第三方使用 mensura 的说明。 — [networkQuality man page](https://keith.github.io/xcode-man-pages/networkQuality.8.html)、[分析文章](https://danirukun-dev.pages.dev/blog/2021-11-14-analysing-network-quality-macos)、[network-quality/server](https://github.com/network-quality/server)、[WWDC22 10078](https://developer.apple.com/videos/play/wwdc2022/10078/)
- ICMP：Apple 的 SimplePing 样例（2016 年最后更新，支持 IPv6）用 CFSocket；Quinn 称 CFSocketInvalidate 有问题，并已提交「高层 ping API」的增强请求；有开发者用 SOCK_RAW 才能设置 DF 位。 — [SimplePing README](https://developer.apple.com/library/archive/samplecode/SimplePing/Listings/README_md.html)、[论坛 724595](https://developer.apple.com/forums/thread/724595)、[论坛 735390](https://developer.apple.com/forums/thread/735390)、[论坛 768591](https://developer.apple.com/forums/thread/768591)
- Network framework 连接指标：`NWConnection.DataTransferReport.PathReport`（iOS 13+）提供 `transportSmoothedRTT`、`transportMinimumRTT`、`transportRTTVariance`、`retransmittedTransportByteCount`、乱序/重复字节数、收发 IP 包数、`radioType`、`interface`。 — [PathReport 文档](https://developer.apple.com/documentation/network/nwconnection/datatransferreport/pathreport)
- `URLSessionTaskTransactionMetrics` 提供请求各阶段时间。 — [URLSessionTaskTransactionMetrics](https://developer.apple.com/documentation/foundation/urlsessiontasktransactionmetrics)
- iOS 26 的 Network framework 新 Swift API `NetworkConnection` 面向结构化并发。 — [WWDC25 Session 250](https://developer.apple.com/videos/play/wwdc2025/250/)

### Inferences
- 推荐路线：自建或第三方托管 LibreSpeed / Apple network-quality 规范兼容服务器（国内用户需要国内节点才测得准），或接入 Cloudflare Network Quality（需要后端发令牌，计费方式未知）。直接白嫖 speed.cloudflare.com 的无令牌请求在现行文档下不可行。
- 抖动 = 多次 RTT 样本的差值；丢包 = ICMP/UDP 探测未回比例；TCP 层的 `retransmittedTransportByteCount / sentTransportByteCount` 可作「重传率」近似。
- traceroute：理论上可用 UDP/ICMP socket 设置 IP_TTL 并接收 ICMP Time Exceeded（推断，未在本次核实 iOS 上 SOCK_DGRAM 能否收到 Time Exceeded）。
- 合规风险低；注意测速会消耗用户蜂窝流量，应在蜂窝网络下提示并允许限制数据量。

### Gaps
- Cloudflare Network Quality 是否收费、价格多少：未找到。
- LibreSpeed 的许可证和公共服务器使用条款本次未抓取核实。
- 是否有 Apple 工程师明确确认 iOS 上 SOCK_DGRAM ICMP 可用且合规：Quinn 的「Current APIs for ICMP」帖（[论坛 672109](https://developer.apple.com/forums/thread/672109)）读取时返回 429。

## 8. 公网 IP、运营商 / 归属地

### Takeaway
需要调用外部服务。ipify 只给 IP（最简单），ipinfo Lite 免费给国家+ASN，ip.sb、ipip.net 对中国 IP 的城市/运营商信息更细；境外服务在大陆的可达性没有可靠测试数据，要加超时、缓存，最好准备国内备选或自建。

### Cited Findings
- ipify：api.ipify.org / api6 / api64 返回 IPv4/IPv6/双栈地址；免费接口的限流说法各来源不一（「无限制」与「约 1000 次/分钟」并存）。 — [ipify 介绍](https://apis.io/providers/ipify/)、[DEV 对比文章](https://dev.to/vix_2f14d2f56c1/ip-apicom-vs-ipify-vs-ippubblico-which-free-ip-api-should-you-use-in-2026-4hll)
- ipinfo Lite：免费、无日/月配额，只给国家和 ASN；城市级需要 token 和付费档。 — [ipinfo Lite API](https://ipinfo.io/developers/lite-api)
- 免费 IP 查询 API 汇总（中文社区）：收录 ip.sb（限流未知）、ipip.net 免费接口（1000 次/天）等；有来源称 ip.sb 对中国 IP 给出 ISP 和城市。 — [ihmily/ip-info-api](https://fr.github.com/ihmily/ip-info-api)、[xiaoz 汇总](https://en.xiaoz.org/post/11359)
- 从中国大陆访问境外 API 需跨越防火墙，建议短超时、按 IP 缓存结果。 — [ipgeolocation.io 说明](https://ipgeolocation.io/help/does-ipgeolocation-io-work-in-china)
- 隐私：把用户数据发给第三方需在隐私政策中写明并取得同意；数据最小化。 — [App Review Guidelines 5.1.1 / 5.1.2](https://developer.apple.com/app-store/review/guidelines/)

### Inferences
- IP 地址属于个人数据范畴；App 隐私标签和隐私政策要写明「向 X 服务发送请求以查询公网 IP 与归属地」，查询结果只存本地。
- 开了 VPN 时查到的是 VPN 出口 IP，界面应结合已有的 VPN 判断提示「当前显示的是代理出口」。

### Gaps
- 没有找到在中国大陆实测各服务可达性/延迟的可靠来源。
- ip.sb、ipip.net 的正式使用条款未抓取核实。

## 9. 局域网设备扫描

### Takeaway
可以做：需要本地网络权限（`NSLocalNetworkUsageDescription`，首次访问时系统弹窗），浏览指定 Bonjour 服务类型要在 `NSBonjourServices` 里声明；做组播/广播或浏览「所有服务类型」必须向 Apple 申请多播 entitlement。逐个 IP 发 TCP 连接探测只需本地网络权限。

### Cited Findings
- 首次本地网络操作时系统弹窗，用户可在「设置 → 隐私与安全性 → 本地网络」修改；没有 API 主动弹窗或查询授权状态（FB8711182），可用「连接一个 UDP socket 到本地地址」的方式间接触发。 — [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- 需要本地网络权限的操作：向本地地址发 TCP 连接、发 UDP 单播/组播/广播、接收组播/广播、解析 `.local` 名称、所有 Bonjour 注册/浏览/解析；不需要：监听 TCP、接收 UDP 单播、访问位于本地的 DNS 服务器和代理、WKWebView/Safari 流量；AirPlay、UIKit 打印、DeviceDiscoveryUI、AccessorySetupKit 不需要。 — [同上](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- iOS 上发送/接收 UDP 组播或广播需要 `com.apple.developer.networking.multicast`；浏览任意 Bonjour 服务类型、浏览全部已广播的服务类型（`_services._dns-sd._udp.local.`）也需要。 — [同上](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- 多播 entitlement 属于受限能力，需通过 Apple 的申请页面获批。 — [How to use multicast networking in your app](https://developer.apple.com/news/?id=0oi77447)、[entitlement 文档](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.networking.multicast)、[论坛 655920](https://developer.apple.com/forums/thread/655920)
- App 在后台且权限未确定时，本地网络操作被直接拒绝且不弹窗。 — [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- iOS 18 有本地网络权限状态不同步的 bug（FB14321888），iOS 18.6 修复。 — [同上](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)

### Inferences
- 可做到的程度：列出用 Bonjour 声明过的常见服务（打印机 `_ipp._tcp`、AirPlay `_airplay._tcp`、HomeKit `_hap._tcp`、SMB `_smb._tcp` 等）的设备名称和 IP；对子网逐 IP 做 TCP 端口探测找出在线主机。拿不到 MAC 地址和厂商（iOS 不提供 ARP 表的公开接口，未在本次核实）。
- 想做「Fing 式」全量发现（mDNS 全类型 + SSDP/UPnP 广播）需要多播 entitlement，申请时要说明理由，有被拒可能。
- 审核风险低，前提是用途说明清楚、只在用户主动扫描时触发。

### Gaps
- 多播 entitlement 的审批标准和通过率没有官方公开数据。

## 10. 后台监测与通知提醒

### Takeaway
没有可靠的定时后台执行。`BGAppRefreshTask` 的时机完全由系统决定，开发者实测可能一天一次甚至更少；电量 / 热状态等变化通知只在 App 运行时收到。提醒类功能只能「尽力而为」。

### Cited Findings
- DTS：BGAppRefreshTask「由系统在它认为 App 需要刷新时运行，开发者几乎无法控制」，主要由设备状态和用户使用习惯驱动。 — [论坛 725675](https://developer.apple.com/forums/thread/725675)
- Quinn：没有办法以固定的频率在后台被唤醒做周期性工作；夜间挂起 6–12 小时也属于预期行为。 — [论坛 724506](https://developer.apple.com/forums/thread/724506)、[论坛 862563](https://developer.apple.com/forums/thread/862563)
- 有开发者在真机上始终没能让 BGAppRefreshTask 一天触发超过一次。 — [论坛 772426](https://developer.apple.com/forums/thread/772426)
- 用户很少打开的 App 可能被系统完全切断后台刷新。 — [论坛 104202](https://developer.apple.com/forums/thread/104202)
- iOS 27 SDK 中 BackgroundTasks 新增 4 个、废弃 1 个 API（名称未列出）。 — [miniswift.run 汇总](https://miniswift.run/whats-new/)

### Inferences
- `UIDevice.batteryLevelDidChangeNotification`、`ProcessInfo.thermalStateDidChangeNotification`、`NSProcessInfoPowerStateDidChange` 只有 App 在运行时才送达，挂起时不会唤醒 App（既有知识，未在本次逐页核实）。
- 「电量低 / 存储快满 / 过热 / 流量超额」提醒：在后台刷新被调度到时检查并发本地通知；在 App 打开时检查。产品文案要写「可能延迟」。低电量提醒其实系统已有，价值不大；「存储快满」「流量超额」更有意义。
- 不要为了提醒而加后台定位或音频模式（2.5.4）。

### Gaps
- Quinn 的「iOS Background Execution Limits」原文本次未读到。
- iOS 27 BackgroundTasks 新增/废弃的具体 API 未能确认。

## 11. 快捷指令 / App Intents / Siri / Spotlight / 控制中心 / 操作按钮

### Takeaway
可行且风险低：把「当前网速」「设备状态摘要」「开始测速」做成 App Intents，自动出现在快捷指令、Siri、Spotlight；再做 ControlWidget 放进控制中心、锁屏和操作按钮。iOS 27 的 App Intents 改动很大（SDK 差异统计新增 196 个 API）。

### Cited Findings
- 控件（iOS 18）可放在控制中心、锁屏和操作按钮，由 App Intent 驱动。 — [WWDC24 Session 10157](https://developer.apple.com/videos/play/wwdc2024/10157/)
- 可以通过遵循 `LiveActivityIntent` 的 App Intent 在后台启动实时活动，例如放在控制中心的控件；也可在快捷指令/Siri 中启动。 — [ActivityKit 文档](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- 小组件按钮执行 App Intent 不计入刷新预算。 — [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
- iOS 27 SDK：AppIntents 新增 196 个 API，包括 `AppEntityContext`、`IndexedEntityQuery`。 — [miniswift.run 汇总](https://miniswift.run/whats-new/)

### Inferences
- 快捷指令动作返回值可以是结构化结果（网速数值、连接类型、电量等），用户能在自动化里用（例如「连接到某 Wi-Fi 时测一次速并记录」）。快捷指令自动化可以在用户设定的触发条件下运行 App Intent，这是比 BGAppRefresh 更可控的「后台测量」方式（推断，执行时长有限，未核实具体上限）。
- 操作按钮可以直接绑定控件或快捷指令，一按即「测速」或「开始灵动岛监测」（需要 App 前台运行才能持续采样，见第 1 节）。

### Gaps
- App Intent 在后台执行的时长上限、Siri 中能否不打开 App 返回网速：未核实。
- iOS 27 App Intents 新增 API 与「设备状态」类功能的具体关系未能确认。

## 12. 其他系统数据（亮度、音量、静音开关、蓝牙/定位/热点开关、AirPods 电量、气压计）

### Takeaway
能读：屏幕亮度、系统音量、气压/相对海拔（CMAltimeter）、蓝牙是否开启（需蓝牙权限）、定位服务是否开启、低电量模式。不能读：静音开关状态（只有启发式）、AirPods 等蓝牙配件电量、个人热点开关状态、Wi-Fi 开关状态（只能从网络路径推断）。

### Cited Findings
- 静音开关：没有公开 API（Apple QA1417 指出无法以编程方式判断）；常见启发式是播放一段静音系统音并计时；读音量无法判断静音开关。 — [论坛 95887](https://developer.apple.com/forums/thread/95887)、[论坛 760503](https://developer.apple.com/forums/thread/760503)、[Capacitor Silent Mode 文档](https://capawesome.io/docs/sdks/capacitor/silent-mode/)、[Expo 论坛](https://forums.expo.io/t/detect-silent-mode-on-phone/32092)
- AirPods / 蓝牙经典耳机电量：DTS 表示不知道有任何受支持的 API；经典蓝牙耳机电量不通过 AVFoundation 暴露；读取配对 Apple Watch 电量也没有公开 API，只能做 Watch 端 App 用 WatchConnectivity 回传。 — [论坛 827650](https://developer.apple.com/forums/thread/827650)、[论坛 81807](https://developer.apple.com/forums/thread/81807)、[论坛 681913](https://developer.apple.com/forums/thread/681913)、[论坛 845352](https://developer.apple.com/forums/thread/845352)
- iOS 27 SDK：CoreBluetooth 新增 10 个 API（提到 channel sounding），CoreMotion 新增 3 个 API。 — [miniswift.run 汇总](https://miniswift.run/whats-new/)

### Inferences（以下均为既有知识，未在本次逐页核实，写报告时请复核）
- 屏幕亮度：`UIScreen.brightness` 可读（[文档](https://developer.apple.com/documentation/uikit/uiscreen/brightness)）。
- 系统音量：`AVAudioSession.outputVolume` 可读，可 KVO（[文档](https://developer.apple.com/documentation/avfaudio/avaudiosession/outputvolume)）。
- 气压 / 海拔：`CMAltimeter` 提供相对海拔与气压，iOS 15 起有绝对海拔 `startAbsoluteAltitudeUpdates`（[文档](https://developer.apple.com/documentation/coremotion/cmaltimeter)），需要 `NSMotionUsageDescription`。
- 蓝牙开关：`CBCentralManager.state` 可得 poweredOn/Off，但需蓝牙权限（`NSBluetoothAlwaysUsageDescription`），为了显示开关状态去要蓝牙权限性价比低。
- 定位服务开关：`CLLocationManager.locationServicesEnabled()` 可读。
- 低电量模式：`ProcessInfo.isLowPowerModeEnabled` 可读。
- 网络路径细节：`NWPath.isExpensive`（蜂窝/个人热点）、`isConstrained`（低数据模式）可读，可用来显示「当前处于低数据模式」「连的是别人的个人热点」。
- 个人热点是否开启、Wi-Fi 开关：无公开接口；只能从 `NWPathMonitor` 看当前是否走 Wi-Fi。
- 用 CoreBluetooth 扫描 AirPods 广播包解析电量属未文档化做法，可能随系统更新失效（来源为 Stack Overflow 摘要，见[镜像](https://kiwix.lema.org/stackoverflow.com_en_all_2023-11/questions/64086631/how-to-determine-battery-level-of-airpods-in-swift)），不建议。

### Gaps
- 上述「既有知识」条目本次没有逐页抓取 Apple 文档核实。
- iOS 27 CoreBluetooth / CoreMotion 新增 API 的名称和用途未能确认。

## 13. iOS 26 / iOS 27 的新增公开接口与政策变化（汇总）

### Takeaway
与本应用直接相关的新东西有限：iOS 26 加了 WidgetKit 推送刷新、BGContinuedProcessingTask（进度显示在实时活动里）、Network framework 新 Swift API、NetworkExtension URL 过滤；iOS 27 加了超大竖版小组件、灵动岛横屏/宽度受限适配、iPhone 18 Pro 同时显示两个实时活动、App Intents 大量新 API。没有发现「放开后台持续运行」「放开 Wi-Fi/蜂窝信号强度」「放开电池健康」「放开流量统计」的变化。

### Cited Findings
- iOS 26：WidgetKit 推送更新（受预算限制）。 — [WWDC25 Session 278](https://developer.apple.com/videos/play/wwdc2025/278/)、[Updating widgets with WidgetKit push notifications](https://developer.apple.com/documentation/widgetkit/updating-widgets-with-widgetkit-push-notifications)
- iOS 26：`BGContinuedProcessingTask`，进度显示在实时活动中，用户可取消。 — [BGContinuedProcessingTask](https://developer.apple.com/documentation/backgroundtasks/bgcontinuedprocessingtask)
- iOS 26：Network framework 面向结构化并发的 `NetworkConnection`；NetworkExtension 基于完整 URL 的过滤。 — [WWDC25 Session 250](https://developer.apple.com/videos/play/wwdc2025/250/)、[WWDC25 Session 234](https://developer.apple.com/videos/play/wwdc2025/234/)
- iOS 27：超大竖版小组件尺寸；没有描述新的刷新行为；前台重载也可能被节流。 — [WWDC26 Session 277](https://developer.apple.com/videos/play/wwdc2026/277/)
- iOS 27：灵动岛横屏显示、`isDynamicIslandLimitedInWidth`；StandBy 中可用 `showsWidgetContainerBackground`、`activityBackgroundTint`；`LiveActivityIntent` 按钮可设置关闭策略。 — [WWDC26 Session 223 摘要](https://wwdc.ai/2026/223)、[ActivityKit 文档](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- iOS 27 SDK API 数量差异（第三方统计）：WidgetKit +2、NetworkExtension +19、Network +4、CoreTelephony +3、BackgroundTasks +4/-1、MetricKit +107、AppIntents +196、CoreBluetooth +10、CoreMotion +3。 — [miniswift.run](https://miniswift.run/whats-new/)
- 审核指南中关于小组件：小组件、扩展和通知应与 App 的内容和功能相关（2.5.16）；扩展、小组件中不得放展示广告（2.5.18）。 — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

### Inferences
- MetricKit 在 iOS 27 新增大量指标类型，未来可能有可展示给用户的网络/电量统计，但 MetricKit 是面向开发者诊断的、按天汇总的数据（推断），不适合实时显示。
- 如果小组件里想放广告变现，2.5.18 明确禁止。

### Gaps
- iOS 27 各框架新增 API 的具体名称（尤其 NetworkExtension 19 个、CoreTelephony 3 个、BackgroundTasks 4 个）未能确认；miniswift.run 为第三方统计，未与 Apple 官方「What's new」页逐条对照。
- 未找到 iOS 27 正式版 release notes 中与上述功能相关的政策变化；App Review Guidelines 页面未显示更新日期。
- WWDC25 Wi-Fi Aware Session 正文未读到。

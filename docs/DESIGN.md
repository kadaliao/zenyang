# 怎样（Zenyang）设计

一款 iOS 应用：打开它，或者看一眼它的小组件，就知道手机现在怎样。网速是主角，其余状态是配角。

- 应用名：怎样；工程名、标识：Zenyang / `com.kadaliao.zenyang`
- 只做 iPhone、竖屏，最低 iOS 17
- 界面文字一律简体中文

## 1. 产品

名字是一句问话，所以界面的第一件事是**回答**：最上面是一句人话（「挺好，没什么要操心的。」「不太好，没有网络。」），下面才是数据。

要看得到的东西：

| 项目 | 内容 |
| --- | --- |
| 网速 | 实时下行、上行速率（每秒更新），最近 60 秒的曲线 |
| 连接 | Wi-Fi / 蜂窝（带 5G、4G 等制式）/ 有线 / 无网络，本机 IPv4、IPv6，VPN 是否开着，低数据模式 |
| 流量 | 本次打开以来用了多少；开机以来 Wi-Fi、蜂窝各用了多少 |
| 电量 | 百分比，充电状态，低电量模式 |
| 处理器 | 整机占用，核心数 |
| 内存 | 已用 / 总量 |
| 存储 | 已用 / 总量，剩余 |
| 温度 | 系统的四级热状态：正常、偏热、很热、过热 |
| 设备 | 型号、系统版本、已开机多久 |

不做的事（iOS 没有公开接口，或者要额外权限，第一版不碰）：Wi-Fi 名称、信号强度、电池健康度和循环次数、公网 IP、主动测速、灵动岛实时活动。

## 2. 主界面

单屏，上下滚动，没有标签栏和二级页面。唯一的弹层是右上角的说明页。

```
┌──────────────────────────────────────┐
│ 怎样                              ⓘ  │ 应用名，小而安静
│                                      │
│ 挺好，                                │ 结论句：全屏最大的中文字，左对齐，
│ 没什么要操心的。                        │ 整句同色（墨色）
│                                      │
│ ↓ 12.4 MB/s             ↑ 320 KB/s   │ 下行是全屏最大的数字，上行小一号
│▁▂▃▅▇█▇▅▃▂▁▂▃▅▆▇▅▃▂▁▂▃▄▅▆▇▆▅▃▂▁▂▃▅▆▇│ 对开曲线：基线以上是下行（青），
│──────────────────────────────────────│ 基线以下是上行（紫）。左右出血到屏幕边缘
│▔▔▔▁▁▔▔▔▔▔▔▁▔▔▔▔▔▔▔▔▔▁▁▔▔▔▔▔▔▔▔▔▔▔▔▔│
│ Wi-Fi                   192.168.1.23 │ 连接类型在左，本机地址在右；VPN 开着时标出
│                                      │
│ 电量                           充电中 │ 读数行：名称 + 状态词
│ 82%  ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░       │        大数字 + 比例条
│ 处理器                           6 核 │
│ 23%  ▓▓▓▓▓░░░░░░░░░░░░░░░░░░░░       │
│ 内存                      5.1 / 8 GB │
│ 64%  ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░       │
│ 存储                    剩 68.4 GB   │
│ 73%  ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░       │
│ 温度                                 │
│ 正常                                 │
│ 已开机                               │
│ 3 天 4 小时                           │
│                                      │
│ 网络                                 │ 往下是明细，键值对
│ IPv6            240e:3b7:…::1f       │
│ VPN             没开                 │
│ 低数据模式       没开                 │
│ 本次已用         ↓ 182 MB  ↑ 9.4 MB  │
│ 开机以来 Wi-Fi   ↓ 18.6 GB ↑ 2.31 GB │
│ 开机以来蜂窝     ↓ 1.92 GB ↑ 264 MB  │
│ 设备                                 │
│ 型号            iPhone 16 Pro        │
│ 系统            iOS 27.2             │
└──────────────────────────────────────┘
```

要点：

- **对开曲线**是整个界面唯一张扬的东西。上下两半各自按最近 60 秒的峰值自动定标（上行通常比下行小两个数量级，共用一个刻度就看不见了），所以要在右侧边缘各标一个小的刻度值（如「20 MB/s」「500 KB/s」）。上半占约三分之二高度。刻度要有下限（比如 16 KB/s），免得空闲时的零星流量被放大成惊涛骇浪。
- **读数行不是卡片**。所有比例条起点相同、长度相同，上下一比就知道谁高谁低。没有比例可言的行（温度、已开机）不画条。
- 读不到的值显示「—」，状态词写原因（模拟器上电量读不到 →「读不到」）。不要显示 0% 冒充真实读数。
- 没有网络时，网速照常显示 0，连接一行写「未连接」，结论句会说「没有网络」。
- 说明页（ⓘ）：一页纸讲清楚三件事 —— 网速是怎么算的（看网卡收发了多少字节，不是测速）；开机以来的流量是系统计数器的读数，重启清零；小组件由系统决定何时刷新，显示的是某一刻的读数，角上的时间就是测量时间，点刷新按钮可以立刻重测。

## 3. 视觉

配色取自几个传统色名，已经写在 `Shared/Theme/Palette.swift`，直接用，不要另起色值：

| 用途 | 浅色 | 深色 |
| --- | --- | --- |
| 底（月白 / 黛蓝） | `#EEF3F1` | `#14212A` |
| 墨（主文字） | `#17242B` | `#E9F0EE` |
| 下行（青） | `#0B8F9C` | `#4FD1D9` |
| 上行（紫） | `#7453D1` | `#B7A1FF` |
| 留意（琥珀） | `#B87400` | `#F2B544` |
| 处理（朱砂） | `#CF3B25` | `#FF6B52` |

原则：

1. **先回答，再给数据。** 结论句在最上面，用最大的中文字号。
2. **网速是唯一的主角。** 只有对开曲线和下行数字可以抢眼，其余一律克制。
3. **没事不上色。** 正常的读数只用墨色。琥珀、朱砂只在 `Verdict.level(for:)` 返回 attention / warning 的那一行出现（数字、比例条、状态词一起变色）。青和紫只属于下行和上行，别处不用。结论句本身永远是墨色，不要把其中某个词单独染色或加粗。
4. **行，不是卡片。** 不要圆角卡片网格，不要阴影，不要渐变装饰。分组靠留白和细线（`Palette.hairline`）。
5. **数字用压缩体。** 读数一律用 `Typeface.numeral(_:)`（压缩宽度的 SF、等宽数字），单位用小号苹方跟在后面。中文一律系统字体（苹方），靠字号和字重拉开层次。
6. **只有数据在动。** 没有入场动画。曲线随数据平移，数字用 `.contentTransition(.numericText())`。打开了「减弱动态效果」时曲线直接跳到新位置。

文案：说人话，短句，不用感叹号。状态词示例 —— 电量：充电中 / 已充满 / 用电池 / 低电量模式；温度：正常 / 偏热 / 很热 / 过热；开关类：开着 / 没开。

无障碍：每个读数行合成一个 VoiceOver 元素（「电量，82%，充电中」）；曲线给一句概括性的标签；字号跟随动态字体（大数字用 `@ScaledMetric`，并给上限，免得撑破一屏）。

## 4. 小组件

iOS 的小组件不能每秒刷新，系统大约十几分钟才给一次机会。所以小组件显示的是**某一刻的读数**，并且老实标出测量时间。每次刷新时现场测 1 秒（`sampler.measure(over: .seconds(1))`）。带刷新按钮（iOS 17 的交互式小组件），点一下立刻重测。

| 小组件 | kind | 尺寸 | 内容 |
| --- | --- | --- | --- |
| 网速 | `zenyang.netspeed` | 小号 | 连接类型、刷新按钮；下行（大）、上行（小）；测量时间 |
| | | 锁屏矩形 | 三行：↓ 下行、↑ 上行、连接类型 + 时间 |
| | | 锁屏圆形 | ↓ + 下行数字 + 单位 |
| | | 锁屏单行 | `↓ 12.4 MB/s ↑ 320 KB/s` |
| 状态总览 | `zenyang.overview` | 中号 | 左：结论词（挺好 / 还行 / 不太好）、下行、上行、连接类型、时间、刷新按钮；右：电量、处理器、内存、存储四行，每行名称 + 百分比 + 比例条 |

```
小号                          中号
┌──────────────────┐         ┌─────────────────────────────────────────┐
│ Wi-Fi         ⟳  │         │ 挺好              │ 电量    82% ▓▓▓▓▓▓░ │
│ ↓ 12.4           │         │ ↓ 12.4 MB/s       │ 处理器  23% ▓▓░░░░░ │
│   MB/s           │         │ ↑ 320 KB/s        │ 内存    64% ▓▓▓▓▓░░ │
│ ↑ 320 KB/s       │         │ Wi-Fi  14:32   ⟳  │ 存储    73% ▓▓▓▓▓▓░ │
│ 14:32 测得        │         └─────────────────────────────────────────┘
└──────────────────┘
```

- 时间线：每次只给一条记录，策略 `.after(现在 + 15 分钟)`。
- 视觉规则和主界面一致（同一套 `Palette`、`Typeface`，没事不上色）。背景用 `.containerBackground(Palette.paper, for: .widget)`。锁屏和着色模式下颜色会被系统抹平，要保证只靠明暗也读得清（检查 `widgetRenderingMode`）。
- 占位和预览数据用 `SystemSnapshot.preview`。
- 点小组件空白处打开 App。

## 5. 结论规则（HealthAssessor）

纯函数 `HealthAssessor.assess(_:) -> Verdict`。只收录需要留意或处理的事：

| 主题 | 条件 | 级别 | 说法 |
| --- | --- | --- | --- |
| network | `kind == .none` | warning | 没有网络 |
| battery | 电量 < 10%，且不在充电 | warning | 电量只剩 N% |
| battery | 电量 < 20%，且不在充电 | attention | 电量只剩 N% |
| thermal | `.critical` | warning | 机身过热 |
| thermal | `.serious` | attention | 机身有点烫 |
| storage | 可用 < 2 GB（十进制）或可用占比 < 3% | warning | 存储快满了 |
| storage | 可用占比 < 10% | attention | 存储空间不多了 |

- 结论词：全部正常「挺好」；最高到 attention「还行」；有 warning「不太好」。
- remarks 按级别从高到低排；同级按 network、battery、thermal、storage 的顺序。
- 电量读不到（nil）时不产生说法。低数据模式、低电量模式、VPN 都不算问题。
- 内存和处理器第一版不设规则（iOS 的内存常年接近用满，属于正常）；`Remark.Subject` 里留着这两项备用。

## 6. 采样

`LiveSystemSampler` 实现 `SystemSampling`（见 `Shared/Sampling/SystemSampling.swift`）。`sample()` 是同步的、可在任意线程调用、每秒被调一次，所以必须便宜（不做网络请求、不阻塞），内部可变状态全部放在锁里（`OSAllocatedUnfairLock` 或 `NSLock`）。

| 指标 | 做法 | 注意 |
| --- | --- | --- |
| 流量计数 | `getifaddrs`，取 `AF_LINK` 项的 `if_data`（`ifi_ibytes` / `ifi_obytes`） | 这是 32 位计数器，每 4 GB 回绕一次。算差值时要处理回绕；差值离谱（比如接口重置）时按 0 处理，绝不能出现负数或天文数字的网速。想让「开机以来」更准，可以尝试 `sysctl` 的 `NET_RT_IFLIST2`（64 位的 `if_data64`），拿不到就退回 `getifaddrs`，不能崩 |
| 接口归类 | `en0` 算 Wi-Fi，`pdp_ip*` 算蜂窝，其余（`lo0`、`utun*`、`ipsec*`、`awdl*`、`llw*`、`bridge*`、`ap*` 等）忽略 | VPN 的流量已经计在物理接口上，再算 `utun` 会重复。模拟器里看到的是 Mac 的网卡，用 `#if targetEnvironment(simulator)` 把所有 `en*` 都算进 Wi-Fi，这样模拟器上也有读数 |
| 网速 | 两次采样的字节差 ÷ 间隔；间隔用单调时钟 | 间隔过短（< 50 毫秒）时沿用上一次的速率 |
| 连接类型 | `NWPathMonitor`，回调里把最新的 path 存进锁 | 刚创建时回调还没来：先按「哪个接口有 IP」推断，别直接报无网络 |
| 蜂窝制式 | `CTTelephonyNetworkInfo().serviceCurrentRadioAccessTechnology` | NR / NRNSA → 5G，LTE → 4G，WCDMA / HSDPA / HSUPA / eHRPD / EVDO → 3G，GPRS / Edge / CDMA1x → 2G |
| 本机地址 | `getifaddrs` 的 `AF_INET` / `AF_INET6`，取当前出口接口 | IPv6 跳过 `fe80` 链路本地地址 |
| VPN | `CFNetworkCopySystemProxySettings()` 的 `__SCOPED__` 里有没有 `tap` / `tun` / `ppp` / `ipsec` / `utun` 开头的键 | |
| 电量 | `UIDevice` 的 `batteryLevel` / `batteryState` | `UIDevice` 是主线程隔离的，而 `sample()` 不是：创建采样器时读一次（当时在主线程就同步读，否则派到主线程），之后靠电量通知更新锁里的缓存。模拟器返回 -1，对应 `level = nil` |
| 低电量模式 | `ProcessInfo.isLowPowerModeEnabled` | |
| 处理器 | `host_processor_info(PROCESSOR_CPU_LOAD_INFO)`，按核心取 tick，两次采样求差 | 用完 `vm_deallocate`。调用失败时 `usage = nil`、`perCoreUsage = []` |
| 内存 | `host_statistics64(HOST_VM_INFO64)`：active、wire、compressor 页数 × 页大小；总量用 `ProcessInfo.physicalMemory` | |
| 存储 | 主目录 URL 的 `volumeTotalCapacity`、`volumeAvailableCapacityForImportantUsage` | 后者拿不到时退回 `volumeAvailableCapacity` |
| 设备 | 型号标识 `hw.machine`（模拟器读环境变量 `SIMULATOR_MODEL_IDENTIFIER`）；型号表覆盖 iPhone 11 及以后，查不到就显示标识本身；系统版本用 `ProcessInfo.operatingSystemVersion`；开机时间 `sysctl kern.boottime`；热状态 `ProcessInfo.thermalState` | |

能抽成纯函数的都抽出来单独测：回绕和速率计算、接口归类、CPU tick 求差、制式映射、型号表、`HealthAssessor`。直接读系统的部分在模拟器上做冒烟测试（内存总量 > 0、存储总量 ≥ 可用、连采两次后速率不是 nil 且不为负，等等）。

## 7. 工程

```
project.yml              工程定义（XcodeGen）。Zenyang.xcodeproj 由它生成
Config/                  两个 Info.plist（由 project.yml 生成，不要手改）
Shared/                  App、小组件、测试共用的代码（三个目标都直接编译它）
  Models/                数据类型（契约）
  Format/                数值格式（契约）
  Theme/                 配色、字体（契约）
  Sampling/              采样协议、假采样器（契约）；真采样器和结论规则（实现）
App/                     主程序
Widget/                  小组件扩展
Tests/                   单元测试（Swift Testing，不挂宿主 App，只测 Shared）
scripts/                 辅助脚本（生成图标等）
```

- Swift 6 语言模式，完整并发检查。不要为了过编译到处加 `@unchecked Sendable` 或 `nonisolated(unsafe)`；确实要用时写明原因。
- 源码目录是同步文件夹：新增、删除、移动源文件后**不需要也不要**运行 `xcodegen generate`。
- 不引入第三方依赖。
- 注释用中文，只写代码本身看不出来的事（为什么这么做、踩过的坑）。

构建（每人用自己的 `-derivedDataPath`，共用会互相锁死）：

```bash
# 主程序（会连带编译小组件）
xcodebuild -project Zenyang.xcodeproj -scheme Zenyang -destination 'platform=iOS Simulator,name=zenyang' -derivedDataPath .build/dd-<名字> build
# 只编译小组件
xcodebuild -project Zenyang.xcodeproj -scheme ZenyangWidget -destination 'platform=iOS Simulator,name=zenyang' -derivedDataPath .build/dd-<名字> build
# 只编译并运行单元测试（Shared + Tests）
xcodebuild -project Zenyang.xcodeproj -scheme ZenyangTests -destination 'platform=iOS Simulator,name=zenyang' -derivedDataPath .build/dd-<名字> test
```

## 8. 分工与边界

三块工作同时进行，各管各的目录：

| 谁 | 管的目录和文件 | 交付 |
| --- | --- | --- |
| 采样 | `Shared/Sampling/LiveSystemSampler.swift`、`Shared/Sampling/HealthAssessor.swift`、`Shared/Sampling/` 下新增的文件、`Tests/` 下新增的文件 | 第 5、6 节 |
| 主程序 | `App/`（`App/Assets.xcassets/AppIcon.appiconset/` 除外） | 第 2、3 节 |
| 小组件 | `Widget/`、`scripts/`、`App/Assets.xcassets/AppIcon.appiconset/` | 第 4 节，外加应用图标 |

契约文件所有人都只读：`Shared/Models/`、`Shared/Format/`、`Shared/Theme/`、`Shared/Sampling/SystemSampling.swift`、`Shared/Sampling/PreviewSampler.swift`、`Tests/FormatTests.swift`、`project.yml`、`Config/`。需要额外的辅助方法就在自己的目录里写 extension。真的非改契约不可（比如发现字段设计有错），不要动手，在汇报里写清楚要改什么、为什么。

别人的目录正在施工，编译时可能撞上别人写到一半的代码。报错如果全在不归你管的目录里，等一两分钟再编，不要替别人改。

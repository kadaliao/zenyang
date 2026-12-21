# 英文社区里 iPhone 用户对「手机状态 / 系统监控 / 实时网速 / 流量监控」类应用的需求与抱怨（截至 2026-12）

> **先说证据从哪来、缺了什么（读这份笔记前必看）**
>
> - **Reddit 完全没读到。** 三条路都不通：自带网页搜索拒绝 reddit.com（报 "domains are not accessible to our user agent"）；Reddit 自己的接口和 old.reddit 都返回 "blocked by network security"（HTTP 403）；agent-reach 的 Reddit 通道报 UPSTREAM_BROKEN，它的通用网页搜索（Exa）也搜不到 reddit 结果，几次调用后还被限流约 56 分钟。所以下文**没有任何 Reddit 点赞数或回复数**，也不能断言「Reddit 上很多人说」。
> - **Apple Support Communities 的帖子正文也没读到。** 2026-12-22 访问 discussions.apple.com/thread/… 会 301 跳到 support.apple.com 首页（curl 和 WebFetch 都一样）。下文的 Apple 社区条目只有**搜索引擎给的标题和摘要**，读不到「我也有这个问题」的计数。
> - **Hacker News**（Algolia API）里几乎没有相关讨论，只搜到一条 2026-01 的 Show HN「HotspotPeek」（1 分），没有参考价值。
> - **主要证据来自 App Store 用户评价。** 用苹果公开的评论 RSS（`https://itunes.apple.com/{us|gb}/rss/customerreviews/page=N/id=APPID/sortby=mostrecent/json`，每个应用、每个区最多 500 条）抓了 30 款同类应用美区和英区的最新评价，去重后 **12,600 条**（时间跨度 2010-11 到 2026-12-19），其中 **2022 年以后 5,805 条**。评价的「有用」票数普遍很低（2022 年以后最高的只有 9 票），所以**热度只能看「同类话题出现了多少条」，不能看点赞**。
> - 主题计数用的是英文关键词正则，有噪声（比如 "signal" 也会命中测速应用里与 Wi-Fi 无关的评论），只能当粗略量级。下文引用的原话都逐条读过。
> - 30 款应用及 App ID：Device Monitor² (1522870046)、CPU-x Dasher z (1359763765)、CPU Z Dasher (1612920421)、Battery Life (1080930585)、System Status Pro (401457165)、System Status (407752428)、Usage Device Monitor (970353453)、Status Monitor (6743127438)、My Data Manager (477865384)、Data Usage: Cellular Tracker (1248732517)、DataMan (592962356)、Data Usage/oBytes (386950560)、Traffic Monitor with Widget (482570191)、InternetMeter (1671642007)、Network Usage Monitor (6740433029)、My Data Usage (973896870)、Didget (6468566182)、Speedtest by Ookla (300704847)、Speedcheck (616145031)、Opensignal (598298030)、Speedometer Simple (939507215)、iWifi (1476136371)、Wifi Signal Strength Meter (1460122995)、Network Analyzer (562315041)、Fing (430921107)、Battery Testing (887730232)、BAST (1641510005)、Battery Health – Charge Alarm (1557004936)、NetSpeed – Dynamic Island Live (6759777357)、iNetMeter (6838852216)。应用页面统一是 `https://apps.apple.com/us/app/id<ID>`。

---

## Q1：用户最常问「iPhone 上有没有办法……」的是哪些事？（含按出现频率粗排的需求清单）

### Takeaway
在能读到的材料里，被反复提到的前几名是：**① 像安卓那样把实时网速常驻在状态栏、灵动岛或锁屏上**（从 2015 年问到 2023 年仍无官方方案，第三方的实时网速小组件在 iOS 18 上大批失效，引出一串一星评价）；**② 流量和套餐跟踪**（按账单周期自动清零、到量提醒、分应用流量、热点流量单列、结转流量、双卡）；**③ 电池与发热**（看到真实温度数值而不是「正常/偏高」、电池健康、循环次数、充到某个百分比提醒）；**④ Wi-Fi 信号强度 dBm**（用户想要，但 iOS 不开放 RSSI，号称能测的应用被指读数是假的）；**⑤ 看哪个应用占内存/CPU、清内存**。ping/延迟、公网 IP、局域网设备扫描有人提，但量小得多。

### 需求清单（按被提到的频率粗排）

| 排名 | 需求 | 频率判断 | 证据要点 |
|---|---|---|---|
| 1 | 实时网速常驻显示（状态栏 / 灵动岛 / 锁屏 / 实时小组件），像安卓那样 | **高**：Apple 社区至少 4 个独立的请求帖（2015 到 2023）；App Store 里一串「实时网速小组件没了」的差评（2024-09 到 2025-11，涉及 5 款应用） | 见下方 Cited Findings 1–6 |
| 2 | 套餐流量跟踪：账单日自动清零、到量提醒、预测用完日期 | **高**：Apple 社区多年来反复有「系统流量统计不会按账单周期清零」的帖子；流量类应用评价里提醒、账单周期、准确度是主要话题 | Findings 7–12 |
| 3 | 分应用流量（尤其是分应用的 Wi-Fi 流量、「吸血」应用） | **中**：2022 年以后约 25 条，集中在 My Data Manager「截图里有分应用功能、装了却没有」 | Findings 13–15 |
| 4 | 温度数值、电池健康、循环次数、充电提醒 | **中高**：电池或温度相关评价 2022 年以后 107 条（关键词宽，含噪声）；明确要求「显示真实温度」的 7 条 | Findings 16–21 |
| 5 | 看哪个应用 / 进程占内存或 CPU，清内存 | **中**：提到进程或「哪个应用占内存/CPU」41 条，清内存 26 条（23 条在 Device Monitor²） | Findings 22–24 |
| 6 | Wi-Fi 信号强度 dBm | **中**：长期有人问，但多数信号类应用被指读数不准 | Findings 25–28 |
| 7 | 热点流量单独统计 | **低到中**：少数几条，但很具体 | Finding 29 |
| 8 | ping / 延迟、局域网设备扫描、公网 IP | **低**：主要出现在 Fing、Network Analyzer、测速应用的评价里，本类监控应用的用户很少提 | Finding 30 |
| 9 | 存储空间被什么占了 | **低**：没找到集中讨论 | 见 Gaps |

### Cited Findings
**实时网速常驻显示**
1. Apple 社区多年来反复有人要状态栏网速，标题包括 "Is there any app which can show internet speed always on the status bar or on notification panel"（thread 7375655，从 ID 推断约 2015–2016 年，至少有 2 页回复）、"Add network speed display in the notification bar of iPhone system"（253539743，约 2021–2022）、"Request to add the network speed status on the notification or status bar"（254724477，约 2023）、"Internet Speed Display beside Battery Icon"（254759262，约 2023）。搜索摘要显示，回复都是「只能用 App」「iStat 之类只在应用打开时显示」；有人提到通知中心小组件一拉下通知中心就停了，看视频时没法用；其中一个请求帖被系统或社区团队关闭，没有结论。（正文未能读取，只有搜索摘要。）— [7375655](https://discussions.apple.com/thread/7375655)；[253539743](https://discussions.apple.com/thread/253539743)；[254724477](https://discussions.apple.com/thread/254724477)；[254759262](https://discussions.apple.com/thread/254759262)
2. 拿安卓作对比：Vivo、OPPO、小米等安卓机自带状态栏网速；三星直到 2026-06 才能通过 Good Lock 显示，也不是原生功能。— [SamMobile 2026-06](https://www.sammobile.com/news/galaxy-phones-display-network-speed-status-bar-how-to/)
3. iOS 18 上，实时网速小组件在多款应用里失效或被下架，引来一串差评。Traffic Monitor with Widget：「Live internet speed widget no longer exists on iOS 18」（2025-07-15，1★）；「I used to rely on its widget to monitor real-time speed during downloads and uploads, but unfortunately, the widget doesn't seem to work on iOS 18」（2025-06-04）；另外 2024-09 到 2025-03 还有至少 5 条「iOS 18 加不了小组件」。Usage Device Monitor 和 InternetMeter 在 2025-05-27 各有一条一星「No real time speed widget」。My Data Usage：「Why you delete Live-Data-Usage-widget… It was the only reason which i used this app」（2024-12-19，1★）。Device Monitor²：「real time data (wifi/cellular) is not showing in widget but frozen」（2025-11-23，2★）。— [Traffic Monitor](https://apps.apple.com/us/app/id482570191)；[Usage Device Monitor](https://apps.apple.com/us/app/id970353453)；[InternetMeter](https://apps.apple.com/us/app/id1671642007)；[My Data Usage](https://apps.apple.com/us/app/id973896870)；[Device Monitor²](https://apps.apple.com/us/app/id1522870046)
4. 用户主动要求做灵动岛实时网速：InternetMeter 的评价「you should develop this for real time updates in Dynamic Island, I've seen this in Lock Launcher」（英区，2024-10-04，5★）；Speedtest 的评价希望测速最小化到灵动岛后继续跑（英区，2022-09-21）。— [InternetMeter](https://apps.apple.com/us/app/id1671642007)；[Speedtest](https://apps.apple.com/us/app/id300704847)
5. 市场上已有多款「灵动岛实时网速」应用，说明需求被验证过：NetSpeed – Dynamic Island Live（3.99 美元）、NetGlance（自称灵动岛每秒更新）、Island Widgets、All In One Usage Monitor、NetFlow、Dynamic X、MakerNeo 的 Device Status⁺（2026-03 有教程页）。All In One Usage Monitor 在商店描述里写明：应用退到后台后，灵动岛、实时活动、小组件只能**再更新 5–10 秒**。— [NetSpeed DI](https://apps.apple.com/us/app/netspeed-dynamic-island-live/id6759777357)；[NetGlance](https://apps.apple.com/us/app/netglance-network-speed/id6787721630)；[All In One Usage Monitor](https://apps.apple.com/us/app/-/id6753940361)；[Device Status⁺ 教程](https://www.makerneo.com/en/doc/ios-dynamic-island-network-speed-device-status.html)；[Island Widgets](https://apps.apple.com/app/id6464542768)
6. 越狱和 TrollStore 圈的 TrollSpeed（2023–2024）专门把上下行网速塞进状态栏，说明这个需求强到有人愿意折腾侧载。— [iDownloadBlog 2024-03-08](https://www.idownloadblog.com/2024/03/08/trollspeed/)

**套餐流量跟踪**
7. 「系统的蜂窝流量统计不会按账单周期清零」是 Apple 社区的老问题：2025-11 的帖子「Does cellular data reset at new billing period?」，最佳回答是「No」，随后被社区团队关闭；早年还有 "Data usage doesn't reset monthly on my iPhone"、"Cellular Data Manual Reset Date"、"My cellular data usage didn't reset for new billing cycle"。有回答说，要按自定义日期清零只能靠第三方应用。（只有搜索摘要。）— [256187944](https://discussions.apple.com/thread/256187944)；[255336683](https://discussions.apple.com/thread/255336683)；[254882405](https://discussions.apple.com/thread/254882405)；[252222241](https://discussions.apple.com/thread/252222241)
8. 系统读数和运营商账单对不上也常被问：有用户手机显示 7.9 GB，运营商 App 显示 16 GB 以上，苹果方的回答是「以运营商为准」。— [255093144 等，搜索摘要](https://discussions.apple.com/thread/255093144)
9. 第三方流量应用的准确度差评：DataMan「DataMan says I used 12.58Gb, but both my phone and my carrier measured 8.54Gb」（2026-11-02，3★）；My Data Manager「wildly inaccurate」（2026-03、2025-06、2025-05 各有一条）；Data Usage: Cellular Tracker「Reads higher than calling carrier」（2024-07）、「I believe this may not capture software updates」（2024-03）。在 8 款流量类应用里，准确度相关的评价 2022 年以后有 16 条。— [DataMan](https://apps.apple.com/us/app/id592962356)；[My Data Manager](https://apps.apple.com/us/app/id477865384)；[Data Usage: Cellular Tracker](https://apps.apple.com/us/app/id1248732517)
10. 提醒没响：Data Usage: Cellular Tracker「This is not reminding me when my phone data is low… allows for my data to be zero without being informed」（英区，2024-10，1★）。— [Data Usage: Cellular Tracker](https://apps.apple.com/us/app/id1248732517)
11. 具体的周期需求：结转流量（Network Usage Monitor 2025-07「can you add a rollover data option?」；Didget 2024-12 已加上结转并获好评）；28 天计费周期（Dipole 的商店文案写「Finally right for 28-day…」）；共享套餐（My Data Manager 2025-11「Shared plans don't work」）；多张 SIM 或 eSIM（Data Plan 的商店页说明「cannot automatically track… multiple SIMs / eSIMs at the same time」）。— [Network Usage Monitor](https://apps.apple.com/us/app/id6740433029)；[Didget](https://apps.apple.com/us/app/id6468566182)；[Data Plan](https://apps.apple.com/us/app/-/id6747405723)
12. 有人把每日额度设成月套餐的 1/30，靠提醒控制下载：「I set the daily for 1/30 of my monthly plan… This app has alerted me」（Traffic Monitor，2025-10-10，4★）。— [Traffic Monitor](https://apps.apple.com/us/app/id482570191)

**分应用流量**
13. My Data Manager 多次被指「截图里有分应用功能，实际没有」：2026-08-18（1★）「I got this app to track the amount of data each app is using… it does not include the per-app tracking like it does in the preview images」；2024-09-11「Where is App tab? I wanted to see wifi usage by App」；2024-08-30「No app tracker」；2025-08-12（英区）。— [My Data Manager](https://apps.apple.com/us/app/id477865384)
14. 分应用流量要靠一直开着它的 VPN：「In order to see data usage at the app level you have to create a VPN profile and use it all time which aside from being suspicious prevents you from using any VPN」（2025-11-24，3★）。— [My Data Manager](https://apps.apple.com/us/app/id477865384)
15. 也有人想看分应用的 Wi-Fi 流量和「吸血」应用：Network Usage Monitor 2025-03 希望以后能显示哪些应用在用流量；My Data Manager 2025-11「more granular information to see vampire apps」。商店描述也承认 iOS 不向第三方提供分应用流量。— [Network Usage Monitor](https://apps.apple.com/us/app/id6740433029)；[Data Plan 商店页](https://apps.apple.com/us/app/-/id6747405723)

**电池、温度**
16. 要看真实温度数值：Device Monitor²「I would love for the temperature to be actually displayed (like say 88°F), instead of… "moderate temperature," "normal," or "high."」（2026-06-23）；System Status Pro「I only wish there was a thermal or temperature reading feature」（2026-12-12，5★）；System Status Pro 2025-10「core temperature, per-app cpu statistics… I have to assume it's apple limiting access」。— [Device Monitor²](https://apps.apple.com/us/app/id1522870046)；[System Status Pro](https://apps.apple.com/us/app/id401457165)
17. 反过来，也有人只想要系统那四档热状态：CPU Z Dasher「Add the Thermal State feature: Normal, Moderate, High, Critical」（2025-11）；Device Monitor² 英区「Bring back Normal/Medium/High/Critical temps」（2026-10）。说明**用系统四档热状态加上通俗解释**本身就有人买账。— [CPU Z Dasher](https://apps.apple.com/us/app/id1612920421)；[Device Monitor²](https://apps.apple.com/us/app/id1522870046)
18. Status Monitor 被称为「the only app I could find which actually tells you your device temperature, it also tells you the record of your device temperature」（2026-07-21，5★），但也有「when my phone was cold to touch it said critical temperature」（英区，2026-09，1★）；另有「You have to pay $5.00 to get notifications when ur device gets hot」（2026-08，2★）。**发热提醒和温度历史有人愿意付费。** — [Status Monitor](https://apps.apple.com/us/app/id6743127438)
19. 电池健康：「It doesn't give me anymore information than what my iPad gives in the settings」（Battery Life，2026-09，2★）；Battery Testing「No charge cycles or useful data」（2026-10，1★）；希望有「battery health percentage based on the track of the phone, like… AccuBattery app in android」（2025-12，3★，安卓对比）。BAST 的好评说老款 iPad 系统里看不到电池健康，用它能看到。— [Battery Life](https://apps.apple.com/us/app/id1080930585)；[Battery Testing](https://apps.apple.com/us/app/id887730232)；[BAST](https://apps.apple.com/us/app/id1641510005)
20. 充电提醒：「My phone doesn't have a charge limit in settings so I use this app to notify me when the battery reaches 70 percent and it didn't work」（Battery Life，2026-10，4★）；「there is never a sound associated with notifications」（2026-09）；Apple Watch 充满提醒被多次称赞，也被多次投诉不准。— [Battery Life](https://apps.apple.com/us/app/id1080930585)
21. 快捷指令里，「低电量提醒、充满提醒、到某个百分比自动开低电量模式」是长期流行的自动化，Apple 社区 2025-12 还有人在拼「充满提醒 + 智能插座」。— [MacRumors how-to](https://www.macrumors.com/how-to/get-siri-alerts-when-iphone-battery-low/)；[Tom's Guide](https://www.tomsguide.com/how-to/how-to-set-custom-battery-alerts-on-iPhone)；[Apple 社区 256117819](https://discussions.apple.com/thread/256117819)

**进程、内存**
22. 「it would be great to be able to see what apps or processes are consuming memory」（System Status Pro，2026-03-10，5★）；System Status Pro 的好评也解释了做不到的原因：「iOS does not allow applications to see process info since iOS 8」（2026-08-13）。— [System Status Pro](https://apps.apple.com/us/app/id401457165)
23. Device Monitor² 的核心卖点是清内存（2022 年以后提到清内存的 26 条里有 23 条在它那里），用户还抱怨从实时活动改成画中画后没法边看 YouTube 边自动清理（2026-06、2026-07）。注意：「清内存」在 iOS 上的实际效果存疑，这里只记录用户的需求。— [Device Monitor²](https://apps.apple.com/us/app/id1522870046)
24. System Status Pro 的好评点名「CPU utilization view. I can see at a glance if one or more apps are very busy draining my battery」（2026-11-30）；System Status 被称赞「how long since you last restarted it」（英区，2025-05）。— [System Status Pro](https://apps.apple.com/us/app/id401457165)；[System Status](https://apps.apple.com/us/app/id407752428)

**Wi-Fi 信号**
25. Apple 社区长期有人问怎么测 Wi-Fi 的 dB 值（thread 252607588），常见答案是用 AirPort Utility 的 Wi-Fi Scanner 看 RSSI；但 MacRumors 上有人说 iPhone 版只扫 AirPort 基站。说法冲突，没核实。— [Apple 社区 252607588](https://discussions.apple.com/thread/252607588)；[MacRumors](https://forums.macrumors.com/threads/looking-for-recommendation-of-wifi-signal-strength-app.2245029)
26. 有商店描述直接承认「iOS doesn't expose RSSI to apps」，读数是靠延迟估算的。— [CoverageKit 等商店页](https://apps.apple.com/us/app/-/id6755789500)
27. 用户识破了假读数：iWifi「Inaccurate signal strength is a modeled value based on bps」（2025-11）、「same reading no matter where I sit -41」（2025-12）；Wifi Signal Strength Meter「It shows my Wifi Signal is 304」（2026-09，1★），以及一条 Wi-Fi 工程师的评价，指出它只给了一个笼统的「信号强度」，真正的信号强度应该看 dBm 和误码率（2026-03）。System Status Pro「Original intent was to monitor WiFi signal strength. Failed miserably」（2025-10）。— [iWifi](https://apps.apple.com/us/app/id1476136371)；[Wifi Signal Strength Meter](https://apps.apple.com/us/app/id1460122995)；[System Status Pro](https://apps.apple.com/us/app/id401457165)
28. 找家里的信号死角是真实场景：「just the tool to show me where the slow or dead spots are」（2025-11，4★）；iWifi 的 AR 测速找信号点也被称赞。— [Wifi Signal Strength Meter](https://apps.apple.com/us/app/id1460122995)；[iWifi](https://apps.apple.com/us/app/id1476136371)

**其他**
29. 热点流量单列：「Lacks breakout of hotspot usage… Unlimited only refers to high speed data, especially for hotspot」（DataMan，2023-07）；「I wanted an app to monitor the hotspot usage on my cellular plan」（Usage Device Monitor，2024-03）。2026-01 有人做了 Mac 菜单栏工具 HotspotPeek 专门统计 iPhone 热点流量。— [DataMan](https://apps.apple.com/us/app/id592962356)；[Usage Device Monitor](https://apps.apple.com/us/app/id970353453)；[HN Show HN](https://news.ycombinator.com/item?id=46616658)
30. ping、局域网扫描基本只在网络工具的评价里出现：「Easy to perform LAN scans and ping devices. Also to survey signal strength when placing routers」（Network Analyzer，2026-05）；Fing 用户抱怨「It does not identify the devices on my network only ip addresses」（2025-08）。Speedtest 的 iPad 版被要求像手机版一样显示更清楚的 ping（英区，2026-09）。— [Network Analyzer](https://apps.apple.com/us/app/id562315041)；[Fing](https://apps.apple.com/us/app/id430921107)；[Speedtest](https://apps.apple.com/us/app/id300704847)

### Inferences
- 「实时网速一直看得见」是最核心、也最难满足的需求：苹果不开放状态栏，小组件刷新受限，实时活动在后台只能再更新几秒。用户的不满主要不是「没有网速」，而是**锁屏或灵动岛上的数字会停住**。如果我们做灵动岛或实时活动，必须在界面上说清楚什么时候会停、为什么停，否则会重演「frozen」类差评。
- 流量类需求比网速更像「刚需加付费意愿」：怕超额（运营商超额费贵）、海外漫游、海上或野外作业的 Wi-Fi 限额。账单日自动清零、到量提醒、预测用完日期、结转、28 天周期、热点单列，是成熟竞品已经在卖的功能，用户愿意为它们付费，也会因为它们被锁进订阅而愤怒。
- 温度方面：iOS 只给四档热状态，拿不到真实温度。与其编造数值，不如做「热状态历史 + 发热提醒 + 原因提示」，用户 Status Monitor 的好评说明温度记录本身有价值。
- Wi-Fi dBm 是「想要但做不了」的典型：任何假读数都会被识破。最好的做法是诚实说明，或者只显示能拿到的东西（Wi-Fi 名称要定位权限加相应能力；连接质量可以用延迟来代表）。

### Gaps
- 没有 Reddit 的任何数据（被拦截），没法给出 r/iphone、r/shortcuts 的点赞和回复数；Apple 社区只有标题和摘要，没有「我也有这个问题」计数。
- 「存储空间被什么占了」「手机为什么变卡」「蜂窝信号 dBm（Field Test 模式）」这几个问题，本次没找到可引用的集中讨论。
- 电池循环次数和充电瓦数：没找到 2024–2026 年社区的直接讨论原文（已知 iPhone 15 及以后机型在系统设置里能看到循环次数，但这一点本次没有用来源核实）。

---

## Q2：用户对这类应用的小组件有什么期待和不满？（刷新频率、灵动岛、锁屏、待机模式、控制中心、Apple Watch）

### Takeaway
最大的不满是**小组件不实时、会卡住、系统升级后直接消失**（iOS 18 这一波最明显）；其次是**小组件被突然放进付费墙**。期待方面：灵动岛或实时活动常驻、Apple Watch 表盘复杂功能（Battery Life 一类应用的主要卖点）、透明或玻璃风格的外观、只看 Wi-Fi 或只看蜂窝的单一小组件。待机模式、控制中心在评价里几乎没人提。

### Cited Findings
- 小组件冻结或失效：见 Q1 的 Finding 3（Traffic Monitor、Usage Device Monitor、InternetMeter、My Data Usage、Device Monitor²，2024-09 到 2025-11）。在 30 款应用里，2022 年以后与「小组件刷新、实时、失效」相关的评价有 20 条，主要集中在实时网速类应用。— [Traffic Monitor](https://apps.apple.com/us/app/id482570191)
- 小组件突然收费：「The widgets use to be free to use and now… they all blanked out with a blur and show nothing. It now wants money to see the widget! This seems greedy.」（Device Monitor²，2024-10-07，1★）；「The widgets are no longer available, free and paid. I paid for the pro upgrade and now there's a new version of the app for $15. Very greedy」（Usage Device Monitor，2024-09-21，1★）。— [Device Monitor²](https://apps.apple.com/us/app/id1522870046)；[Usage Device Monitor](https://apps.apple.com/us/app/id970353453)
- 想要小组件的人：「Where's the widget? It would be nice to have a widget… that monitors memory usage and opens this app with a click」（System Status Pro，2026-02-18）。— [System Status Pro](https://apps.apple.com/us/app/id401457165)
- 小组件分开做：「being able to have a widget exclusively for Wi-Fi or cellular is icing on the cake」（Network Usage Monitor，2025-03，5★）；同一款应用的用户还希望把采集到的蜂窝用量交给快捷指令用（2025-07，见 Q5）。— [Network Usage Monitor](https://apps.apple.com/us/app/id6740433029)
- 外观：「its a big white box when transparency is applied. Please enable transparency」（Usage Device Monitor，2026-05-27，3★，iOS 26 液态玻璃时代）。另有用户希望小组件里的速度可以用 MBps 显示（Traffic Monitor 英区，2024-09）。— [Usage Device Monitor](https://apps.apple.com/us/app/id970353453)；[Traffic Monitor](https://apps.apple.com/us/app/id482570191)
- 灵动岛：Device Monitor² 的用户想同时在实时活动里看 CPU、内存、GPU（2025-11）；该应用 2026 年中把实时活动换成画中画后，「Live Activities was a better option」（2026-07-04，1★），另一位用户把原因归到苹果的限制上：「Apple can really be ridiculous with all these restrictions」（2026-07-10）。— [Device Monitor²](https://apps.apple.com/us/app/id1522870046)
- 实时活动在后台只能再更新 5–10 秒（竞品在商店描述里自己写明）。— [All In One Usage Monitor](https://apps.apple.com/us/app/-/id6753940361)
- Apple Watch：Battery Life 的手表复杂功能是主要卖点（「I wanted a way to see my iPhone battery level from my Apple Watch and this did the trick」，2026-07），但更新慢是主要投诉：「Takes a loooong time to update. Like several hours or longer」（2026-09，2★）、「Numbers shown on the watch complication are not always up to date… unless you tap it」（2026-10）、「the app… completely stopped working on my watch」（2026-10，2★）；开发者在新版本里注明「Only shows 5% increments due to Apple restrictions」（英区用户转述，2026-12-10）。Network Usage Monitor 的用户为了在手表上用小组件买了终身版（9.99 美元），结果手表端仍提示要购买（2026-05）。2022 年以后提到 Apple Watch 的评价共 55 条，大部分在 Battery Life。— [Battery Life](https://apps.apple.com/us/app/id1080930585)；[Network Usage Monitor](https://apps.apple.com/us/app/id6740433029)
- 待机模式、控制中心：在 12,600 条评价里，提到「standby」的只有 6 条，且都不是指 iOS 的待机模式；提到「control center」的只有 3 条。— 数据来自上述 RSS 抓取

### Inferences
- 系统给的刷新预算（十几分钟一次）是全行业的共同短板。用户因为「卡住不动」给差评，往往不知道是系统限制。我们可以在小组件上标出「更新于 xx:xx」，并保留「点一下刷新」的交互，把预期管理做在界面里。
- iOS 大版本升级（18、26）后第一时间适配小组件，本身就是机会：竞品在 iOS 18 上的小组件断档持续了好几个月。
- Apple Watch 版有明确需求（在手表上看手机电量和流量），但同步延迟是竞品的主要失分点，做之前要想好数据同步方式。
- 待机模式和控制中心在用户声音里存在感很低，优先级可以往后放（这只是评价数据的结论，没有 Reddit 数据佐证）。

### Gaps
- 无法核实 Reddit 上关于「锁屏小组件实时网速」「待机模式显示网速」的讨论热度。
- 没找到用户对 iOS 18 起的控制中心第三方控件在这一品类的讨论。

---

## Q3：用户对这类应用的哪些做法反感？（VPN 配置文件、订阅、广告、隐私、数据不准）

### Takeaway
按出现次数排：**广告（尤其是测速应用里的全屏广告）> 订阅或付费墙（特别是把原本免费的功能改成付费、或者为一个小功能收订阅）> 数据不准 > 必须常开 VPN 配置文件 > 隐私或遥测 > 耗电**。用户会点名夸「不订阅、不弹窗、一次买断」的应用。

### Cited Findings
- 数量级（30 款应用、12,600 条评价，关键词计数，有噪声）：广告相关 889 条（其中三星及以下 652 条）；订阅或付费墙 482 条（三星及以下 380 条）；准确度 411 条（336 条）；VPN 或配置文件 262 条（191 条，大部分在 My Data Manager）；耗电 77 条（52 条）。— 数据来自上述 RSS 抓取
- 测速应用的广告：Speedcheck「now you're not even able to see the results unless you completely close out the app… some ads don't even give you the option to X out」（2026-12-11，1★）、「Ads & permissions = ridiculous… the annual subscription to remove ads? Wow.」（2026-12-10，1★）；Speedometer Simple「always been free with ads. Now its a 3 day trial and subscription model? No way.」（2026-11-17，2★）；iWifi「intrusive Ads blocking whole screen… all to get a simple signal level for you WiFi!」（2026-03，1★）；Battery Testing 的测试过程中广告反复弹出，测试跑不完（2026-10，1★），还有一条评价说它的免费版「basically malware」（2026-07）。— [Speedcheck](https://apps.apple.com/us/app/id616145031)；[Speedometer Simple](https://apps.apple.com/us/app/id939507215)；[iWifi](https://apps.apple.com/us/app/id1476136371)；[Battery Testing](https://apps.apple.com/us/app/id887730232)
- 订阅或付费墙：「A subscription to change billing periods? What a joke.」（DataMan，2025-11-28，1★）；「It used to send push notifications just fine, but then they made that a subscription feature too」（DataMan，2026-08-15，1★）；「$0.99 Gets You Almost Nothing But Aggressive Upsell」（DataMan，2025-07）；「Everything is lock behind a paywall」（CPU Z Dasher，2026-07）；「every 5 seconds it prompts you to subscribe or pay, then bombards with ads」（CPU Z Dasher，2025-12）；「Paywall on any of the features you'd actually want to use」（Usage Device Monitor，2026-02）；「there is no onetime lifetime purchase option and I'm not a fan of subscriptions」（Didget，2024-12，3★）。— [DataMan](https://apps.apple.com/us/app/id592962356)；[CPU Z Dasher](https://apps.apple.com/us/app/id1612920421)；[Usage Device Monitor](https://apps.apple.com/us/app/id970353453)；[Didget](https://apps.apple.com/us/app/id6468566182)
- 反面：好评专门夸「没订阅没弹窗」：「without paywalled features, "free" trials, or nagging popup ads on a timer with a hidden (X) button. It's totally refreshing」（System Status，2026-02-16，5★）；System Status Pro（3.99 美元买断）多条「worth the money」「Ive been using this for years」。— [System Status](https://apps.apple.com/us/app/id407752428)；[System Status Pro](https://apps.apple.com/us/app/id401457165)
- VPN 配置文件：「you have to create a VPN profile and use it all time which aside from being suspicious prevents you from using any VPN」（2025-11）；「required their own vpn to be full active on iPhone no chance I'm using the vpn for ads blocking」（英区，2025-12，1★）；「A number of my apps are not functioning correctly when this application is running. Disabled the VPN and everything is working」（2026-03，3★，影响 Mail 和 Pokémon Go）；「I'd love to be able to turn off the notification in your app to turn on your VPN. It's rather intrusive」（2024-03）。— 均为 [My Data Manager](https://apps.apple.com/us/app/id477865384)
- 隐私或遥测：Speedtest「why does this collect so much telemetry including location, scummy app just use the website」（2026-07-16，1★，5 票）、「Now with advanced tracking… I deleted it today」（2026-07-19，1★，5 票，2022 年以后票数最高的几条之一）。— [Speedtest](https://apps.apple.com/us/app/id300704847)
- 应用无人维护：My Data Manager「May have been orphaned… no updates for two years, and the link to App Support goes to the app」（2026-03）。— [My Data Manager](https://apps.apple.com/us/app/id477865384)
- 耗电：Device Monitor²「drains it from 80 percent to 0 in like 7 hours」（2025-07，2★）；System Status Pro 有用户排查后发现是它在耗电（2025-01）；DataMan 的评价吐槽它多加了一个后台进程和小组件，「drain the battery」（2026-08）。— [Device Monitor²](https://apps.apple.com/us/app/id1522870046)；[System Status Pro](https://apps.apple.com/us/app/id401457165)；[DataMan](https://apps.apple.com/us/app/id592962356)
- 测速本身也会被抱怨耗流量：「lost a gig after doing a couple of speed tests」（Speedtest 英区，2025-03，1★）。— [Speedtest](https://apps.apple.com/us/app/id300704847)
- 夸大宣传：截图里有分应用流量、实际没有（My Data Manager，见 Q1 Finding 13）；Battery Testing「It's just made up numbers」（2026-10）。— [My Data Manager](https://apps.apple.com/us/app/id477865384)；[Battery Testing](https://apps.apple.com/us/app/id887730232)

### Inferences
- 机会很直接：**无广告、不强制订阅（或者给买断）、不装 VPN、不要定位、数据来源透明**。我们目前读网卡计数、不用 VPN 的做法本身就是卖点，可以明确写出来（比如「不需要 VPN 配置文件」「不收集位置」）。
- 主动测速如果要加，要提示耗流量（尤其是在蜂窝网络下），并允许选择轻量测速，避免「测两次用掉 1 GB」。
- 「把原本免费的功能改成付费」最招恨。如果以后要收费，现有功能最好不要回收。

### Gaps
- 没有 Reddit 和 Product Hunt 的评论，没法交叉验证「订阅太贵」在评价区以外的热度；Product Hunt 只搜到一个 Island Widgets 的发布页，没有读评论。

---

## Q4：有没有被多次点名称赞的具体功能或具体应用？为什么受欢迎？

### Takeaway
被反复称赞的是**买断制、信息全、长期维护**的 System Status / System Status Pro；**能在 Apple Watch 上看 iPhone 电量并推送充满提醒**的 Battery Life；**温度记录**（Status Monitor）；**清内存加实时活动**（Device Monitor²，口碑有争议）；流量类里能**手动清零、分 Wi-Fi 和蜂窝两个小组件**的 Network Usage Monitor，以及加了**结转流量**的 Didget。

### Cited Findings
- System Status Pro（3.99 美元买断，美区 5,558 个评分，平均 4.8）：「As good as an application can get!… receives updates for compatibility & bugfixes」（2026-08）；「The greatest thing for me is the CPU utilization view」（2026-11）；「Good, could be great if not for Apple's rules and APIs」（英区，2026-09）。— [System Status Pro](https://apps.apple.com/us/app/id401457165)
- System Status（免费）：被夸不设付费墙（见 Q3）；「Shows which apps are using the most battery and also how long since you last restarted it」（英区，2025-05）；有用户每周靠它确认设备上次重启的时间（2026-08）。— [System Status](https://apps.apple.com/us/app/id407752428)
- Battery Life（美区 33,960 个评分，平均 4.6）：在手表上看 iPhone 电量、充满提醒；有用户露营时用它监控手表是否充满（2025-07，4 票）；也有用户靠它判断什么时候该换电池（2026-09）。— [Battery Life](https://apps.apple.com/us/app/id1080930585)
- Device Monitor²（美区 9,659 个评分，平均 4.7）：「Not only does it provide comprehensive information… it includes a complete test set to show you all the device sensors are working… notifications for temperature and high usage」（2026-11，5★）；「A monitor App that EVERYONE should use」（2022-10，8 票）。— [Device Monitor²](https://apps.apple.com/us/app/id1522870046)
- Status Monitor（2025 年上架）：温度记录被称为「the only app… which actually tells you your device temperature」；用户夸它的 SwiftUI 界面（2026-06）。— [Status Monitor](https://apps.apple.com/us/app/id6743127438)
- Network Usage Monitor：「you could manually reset Wi-Fi and cellular usage… a widget exclusively for Wi-Fi or cellular」（2025-03）；「My carrier charges aggressive overages so this is a life saver」（2025-07）。— [Network Usage Monitor](https://apps.apple.com/us/app/id6740433029)
- Speedcheck：曾因「Gives you the option to remove ads for free」被夸（2023-07），后来又因广告泛滥挨批（2026-12），口碑说明这个品类对广告极其敏感。— [Speedcheck](https://apps.apple.com/us/app/id616145031)
- Speedtest 有一条高票好评，夸它能知道哪个网站挂了、哪里停电（2026-08，4 票）。说明「是我的问题还是外面的问题」这类诊断有价值。— [Speedtest](https://apps.apple.com/us/app/id300704847)

### Inferences
- 用户最认可的是「一眼看全」「不骗人」「不打扰」，以及长期维护。我们在定位上可以学 System Status Pro 的口碑路线（买断、透明），在网速上做出差异。
- 「是我手机的问题，还是网络或外面的问题」（Speedtest 的宕机查询、ping）是一个可以和「一句话结论」结合的方向：结论里区分「本机网络弱」和「对端或运营商问题」。这是推断，没有直接的用户原话支撑。

### Gaps
- 没有找到针对新一代灵动岛网速应用（NetSpeed DI、NetGlance、iNetMeter）的足量评价（各自不到 15 条），无法判断它们的口碑。

---

## Q5：快捷指令（Shortcuts）社区里，有哪些与设备状态、网速、电量相关的需求或流行做法？

### Takeaway
能找到的流行做法几乎都和**电量**有关（低电量提醒、充满提醒、到某个百分比开关低电量模式、充电时触发某个动作），其次是**连上某个 Wi-Fi 时触发**。快捷指令原生没有「网速」「流量用量」「低数据模式」这类触发器或动作，至少有一位用户明确希望流量应用把数据交给快捷指令。由于 Reddit r/shortcuts 读不到，这部分证据偏薄。

### Cited Findings
- 自动化教程长期热门：低于 5% 发通知（Gadget Hacks）；低于 20% 自动开低电量模式、高于 50% 自动关（iMore 的作者分享）；充满时提醒（Gadget Hacks、Tom's Guide）；MacRumors 有电量低时让 Siri 播报的教程。— [Gadget Hacks](https://ios.gadgethacks.com/how-to/make-ios-alert-you-when-your-iphone-only-has-5-battery-life-remaining-0384447/)；[iMore](https://imore.com/my-favorite-new-automations-shortcuts-ios-14)；[Tom's Guide](https://www.tomsguide.com/how-to/how-to-set-custom-battery-alerts-on-iPhone)；[MacRumors](https://www.macrumors.com/how-to/get-siri-alerts-when-iphone-battery-low/)
- Apple 官方文档列出的相关触发器：电量、充电器（开始或停止充电）、连上指定 Wi-Fi 等。搜索结果里没有「低数据模式」或「网速」触发器。— [Apple Shortcuts 触发器文档](https://support.apple.com/guide/shortcuts/apde31e9638b/ios)
- 用户在 Apple 社区拼「充满提醒 + 智能插座断电」（2025-12）。— [Apple 社区 256117819](https://discussions.apple.com/thread/256117819)
- 有人用 Wi-Fi 触发器在到家时关蜂窝数据、离家时再打开。— [Frank's Easy Tech Corner](https://frankseasytechcorner.substack.com/p/how-to-create-simple-apple-shortcuts)
- 明确想把应用数据交给快捷指令：「Only thing I wish it had was the ability to get the cellular usage collected by this app in my Apple sho[rtcuts]」（Network Usage Monitor，2025-07-18，5★，原文在 RSS 摘要处截断）。— [Network Usage Monitor](https://apps.apple.com/us/app/id6740433029)
- 在 12,600 条评价里，提到 shortcut 或 Siri 的只有 22 条，说明这个品类的普通用户很少主动要快捷指令；需求更可能集中在 r/shortcuts 这类进阶用户圈子（没能核实）。— 数据来自上述 RSS 抓取

### Inferences
- 值得提供的快捷指令动作：「获取当前网速（上下行）」「获取本周期已用流量和剩余流量」「获取电量和热状态」「运行一次测速并返回结果」「判断当前是 Wi-Fi 还是蜂窝、VPN 是否开着」。成本低，又能让进阶用户自己拼出提醒（比如「流量超过 80% 时发通知」「到家连上 Wi-Fi 时记录当天的蜂窝用量」），弥补系统没有相应触发器的空缺。
- 「流量超过某个阈值」「网速持续很低」这类异常提醒，系统没有原生触发器，竞品又把提醒锁进订阅（见 Q3）。这是一个空档。

### Gaps
- 没能读取 r/shortcuts 和 RoutineHub，所以无法给出流行快捷指令的下载量或点赞数，也无法确认是否有人在用快捷指令做「网速记录」。

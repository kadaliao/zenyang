import AppIntents
import Foundation

/// 「查看手机状态」：现场测一秒，返回结论和各项读数。
///
/// 不把 App 拉到前台（openAppWhenRun 保持默认的 false）。动作可能跑在主程序或小组件扩展的进程里，
/// 所以和小组件一样每次新建采样器现场测。
struct CheckPhoneStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "查看手机状态"
    static var description: IntentDescription {
        IntentDescription(
            "现场测一秒，告诉你手机现在怎样：一句结论，加上网速、连接、电量、温度、处理器、内存、存储，设了套餐的话还有本期流量。",
            categoryName: "状态"
        )
    }

    func perform() async throws -> some IntentResult & ReturnsValue<PhoneStatusResult> & ProvidesDialog {
        let snapshot = await LiveSystemSampler().measure(over: .seconds(1))
        // 每次运行都顺带记一笔流量账：用户可以拿定时自动化让账记得更勤。
        let plan = PlanTracker.shared.refresh()
        LatestSpeed.record(snapshot)
        let verdict = HealthAssessor.assess(snapshot, plan: plan)
        let result = PhoneStatusResult(snapshot: snapshot, verdict: verdict, plan: plan)
        return .result(value: result, dialog: "\(result.spokenSummary)")
    }
}

/// 「查看手机状态」的结果。数字属性用来比大小（百分比是整数，网速是 KB/s，流量是 MB，存储是 GB），
/// 同名的文字属性是现成的可读写法。
struct PhoneStatusResult: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "手机状态"

    @Property(title: "结论")
    var sentence: String

    @Property(title: "结论词")
    var headline: String

    @Property(title: "有网络")
    var isOnline: Bool

    @Property(title: "连接类型")
    var connection: String

    @Property(title: "下行网速（KB/s）")
    var downloadKBps: Double?

    @Property(title: "下行网速")
    var downloadText: String

    @Property(title: "上行网速（KB/s）")
    var uploadKBps: Double?

    @Property(title: "上行网速")
    var uploadText: String

    @Property(title: "电量（%）")
    var batteryPercent: Int?

    @Property(title: "电量")
    var batteryText: String

    @Property(title: "电池状态")
    var batteryState: String

    @Property(title: "在充电")
    var isCharging: Bool

    @Property(title: "低电量模式")
    var isLowPowerMode: Bool

    @Property(title: "温度档位")
    var thermalLevel: Int

    @Property(title: "温度")
    var thermalText: String

    @Property(title: "处理器占用（%）")
    var cpuPercent: Int?

    @Property(title: "处理器占用")
    var cpuText: String

    @Property(title: "内存占用（%）")
    var memoryPercent: Int?

    @Property(title: "内存占用")
    var memoryText: String

    @Property(title: "存储剩余（GB）")
    var storageFreeGB: Double?

    @Property(title: "存储剩余")
    var storageFreeText: String

    @Property(title: "本期流量已用（MB）")
    var planUsedMB: Int?

    @Property(title: "本期流量已用")
    var planUsedText: String?

    @Property(title: "本期流量剩余（MB）")
    var planRemainingMB: Int?

    @Property(title: "本期流量剩余")
    var planRemainingText: String?

    @Property(title: "测量时间")
    var measuredAt: Date

    /// 朗读、显示用的话：结论句加网速。
    var spokenSummary: String {
        "\(sentence)下行 \(downloadText)，上行 \(uploadText)。"
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(sentence)", subtitle: "下行 \(downloadText)，上行 \(uploadText)")
    }

    init() {}

    init(snapshot: SystemSnapshot, verdict: Verdict, plan: PlanUsage?) {
        sentence = verdict.sentence
        headline = verdict.headline
        isOnline = snapshot.network.kind != .none
        connection = StatusWording.connection(snapshot.network)

        let rate = snapshot.traffic.rate
        downloadKBps = rate.map { StatusWording.kilobytesPerSecond($0.download) }
        downloadText = rate.map { Format.rate($0.download).joined } ?? "没测出来"
        uploadKBps = rate.map { StatusWording.kilobytesPerSecond($0.upload) }
        uploadText = rate.map { Format.rate($0.upload).joined } ?? "没测出来"

        let battery = snapshot.battery
        batteryPercent = battery.level.map(StatusWording.percent)
        batteryText = battery.level.map(Format.percent) ?? "读不到"
        batteryState = StatusWording.batteryState(battery)
        isCharging = battery.state == .charging
        isLowPowerMode = battery.isLowPowerMode

        thermalLevel = snapshot.device.thermal.rawValue
        thermalText = StatusWording.thermal(snapshot.device.thermal)

        cpuPercent = snapshot.cpu.usage.map(StatusWording.percent)
        cpuText = snapshot.cpu.usage.map(Format.percent) ?? "读不到"

        let memory = snapshot.memory
        memoryPercent = memory.total > 0 ? StatusWording.percent(memory.usedFraction) : nil
        memoryText = memory.total > 0 ? Format.percent(memory.usedFraction) : "读不到"

        let storage = snapshot.storage
        storageFreeGB = storage.total > 0 ? StatusWording.decimalGigabytes(storage.available) : nil
        storageFreeText = storage.total > 0 ? Format.bytes(storage.available, base: .decimal).joined : "读不到"

        planUsedMB = plan.map { PlanWording.megabytes($0.used) }
        planUsedText = plan.map(PlanWording.usedText)
        planRemainingMB = plan.map { PlanWording.megabytes($0.remaining) }
        planRemainingText = plan.map(PlanWording.remainingText)

        measuredAt = snapshot.date
    }
}

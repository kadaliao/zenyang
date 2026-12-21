import AppIntents
import Foundation

/// 「查看本期流量」：记一笔账再算本期用量。
///
/// 没设置套餐时不报错，照样返回结果（「已设置套餐」为否，数字都为空），并在对话里说明要先去 App 里设置：
/// 用户的快捷指令可以按「已设置套餐」分支，而不是整条停下来。
struct CheckDataPlanIntent: AppIntent {
    static let title: LocalizedStringResource = "查看本期流量"
    static var description: IntentDescription {
        IntentDescription(
            "按你设的套餐和结算日，算这一期的蜂窝流量用了多少、还剩多少、今天用了多少。本机估算，以运营商为准。",
            categoryName: "流量"
        )
    }

    func perform() async throws -> some IntentResult & ReturnsValue<DataPlanResult> & ProvidesDialog {
        let usage = PlanTracker.shared.refresh()
        let result = DataPlanResult(usage: usage)
        return .result(value: result, dialog: "\(result.spokenSummary)")
    }
}

/// 「查看本期流量」的结果。流量的数字属性单位是 MB（1 GB = 1024 MB，和套餐口径一致），
/// 百分比是整数；同名的文字属性是现成的可读写法。
struct DataPlanResult: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "本期流量"

    @Property(title: "已设置套餐")
    var hasPlan: Bool

    @Property(title: "已用（MB）")
    var usedMB: Int?

    @Property(title: "已用")
    var usedText: String?

    @Property(title: "剩余（MB）")
    var remainingMB: Int?

    @Property(title: "剩余")
    var remainingText: String?

    @Property(title: "已用百分比（%）")
    var usedPercent: Int?

    @Property(title: "已用百分比")
    var usedPercentText: String?

    @Property(title: "今日已用（MB）")
    var todayMB: Int?

    @Property(title: "今日已用")
    var todayText: String?

    @Property(title: "还剩（天）")
    var daysLeft: Int?

    @Property(title: "还剩几天")
    var daysLeftText: String?

    @Property(title: "每天还能用（MB）")
    var dailyAllowanceMB: Int?

    @Property(title: "每天还能用")
    var dailyAllowanceText: String?

    @Property(title: "套餐额度（MB）")
    var quotaMB: Int?

    @Property(title: "套餐额度")
    var quotaText: String?

    @Property(title: "用完了")
    var isOver: Bool

    @Property(title: "记录不全")
    var isPartial: Bool

    @Property(title: "下次结算日")
    var cycleEnd: Date?

    @Property(title: "更新时间")
    var updatedAt: Date?

    /// 朗读、显示用的话。
    var spokenSummary: String = ""

    /// 结果卡片上的两行。
    var headline: String = ""
    var detail: String = ""

    var displayRepresentation: DisplayRepresentation {
        guard hasPlan else { return DisplayRepresentation(title: "还没设置套餐") }
        return DisplayRepresentation(title: "\(headline)", subtitle: "\(detail)")
    }

    init() {}

    /// 没设置套餐时每个可选属性也要显式写成空：没赋过值的属性被系统读取时不保证是 nil。
    init(usage: PlanUsage?) {
        hasPlan = usage != nil
        usedMB = usage.map { PlanWording.megabytes($0.used) }
        usedText = usage.map(PlanWording.usedText)
        remainingMB = usage.map { PlanWording.megabytes($0.remaining) }
        remainingText = usage.map(PlanWording.remainingText)
        usedPercent = usage.map(PlanWording.usedPercent)
        usedPercentText = usage.map(PlanWording.percentText)
        todayMB = usage.map { PlanWording.megabytes($0.usedToday) }
        todayText = usage.map(PlanWording.todayText)
        daysLeft = usage.map(\.daysLeft)
        daysLeftText = usage.map { "\($0.daysLeft) 天" }
        dailyAllowanceMB = usage.map { PlanWording.megabytes($0.dailyAllowance) }
        dailyAllowanceText = usage.map { PlanWording.bytes($0.dailyAllowance) }
        quotaMB = usage.map { PlanWording.megabytes($0.quota) }
        quotaText = usage.map { PlanWording.bytes($0.quota) }
        isOver = usage?.isOver ?? false
        isPartial = usage?.isPartial ?? false
        cycleEnd = usage?.cycleEnd
        updatedAt = usage?.updatedAt
        headline = usage.map(PlanWording.remainingPhrase) ?? ""
        detail = usage.map { "\(PlanWording.usedPhrase($0))，\(PlanWording.todayPhrase($0))" } ?? ""
        spokenSummary = usage.map(Self.summary)
            ?? "还没设置套餐。打开「怎样」，在流量那一行设好额度和结算日，就能算本期用了多少。"
    }

    /// 没记全时，已用是下限、剩余是上限：把「至少」「最多」说进句子里。
    private static func summary(_ usage: PlanUsage) -> String {
        let partial = usage.isPartial
        let used = PlanWording.usedPhrase(usage)
        let today = PlanWording.todayPhrase(usage)
        var text: String
        if usage.isOver {
            text = "本期流量用完了：\(used)，额度 \(PlanWording.bytes(usage.quota))。"
                + "\(today)，离下次结算还有 \(usage.daysLeft) 天。"
        } else {
            text = "本期\(used)（\(PlanWording.usedPercent(usage))%），\(PlanWording.remainingPhrase(usage))，\(today)。"
                + "离下次结算还有 \(usage.daysLeft) 天，"
                + "\(partial ? "平均每天最多还能用" : "平均每天还能用") \(PlanWording.bytes(usage.dailyAllowance))。"
        }
        if partial {
            text += "这一期开头有一段没记到，实际用的比这多；在「怎样」里按运营商的数字校准一下就准了。"
        }
        return text
    }
}

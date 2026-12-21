import Foundation

/// 套餐用量的来源。平时是 `PlanTracker.shared`；调试场景换成假数据，不碰真的存储。
/// 方法和 `PlanTracker` 一一对应，会读写文件，别在主线程上调。
protocol PlanSource: Sendable {
    func refresh() -> PlanUsage?
    func currentUsage() -> PlanUsage?
    var settings: PlanSettings { get }
    func setPlan(_ plan: DataPlan?)
    func calibrate(reportedUsed: UInt64)
    func clearCalibration()
    func setSIMName(_ name: String?, for serviceID: String)
}

extension PlanTracker: PlanSource {}

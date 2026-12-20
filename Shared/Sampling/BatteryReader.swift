import Foundation
import os
import UIKit

struct BatteryReading: Sendable, Equatable {
    var level: Double?
    var state: BatteryState
}

enum BatteryMapping {
    /// UIDevice 读不到时给 -1（模拟器上就是这样）。
    static func level(fromRaw raw: Float) -> Double? {
        guard raw.isFinite, raw >= 0 else { return nil }
        return min(1, Double(raw))
    }

    static func state(from state: UIDevice.BatteryState) -> BatteryState {
        switch state {
        case .unplugged: .unplugged
        case .charging: .charging
        case .full: .full
        case .unknown: .unknown
        @unknown default: .unknown
        }
    }
}

/// 电量缓存。
///
/// UIDevice 是主线程隔离的，而 `sample()` 可能在任意线程被调用：在主线程上就当场读；
/// 不在主线程就派一次到主线程去读（同一时间最多派一次），这一次先用缓存，下一次采样就是新值。
/// 小组件是「创建 → 采样 → 等 1 秒 → 采样」，第二次采样时主线程早已读完。
/// 没有用电量变化通知：每次采样都顺手刷新，效果相同，也不用管通知的注册和注销。
final class BatteryCache: Sendable {
    private struct Storage: Sendable {
        var reading: BatteryReading?
        var refreshPending = false
    }

    private let storage = OSAllocatedUnfairLock(initialState: Storage())

    /// 还没读到过时为 nil。
    var latest: BatteryReading? {
        storage.withLock { $0.reading }
    }

    func refresh() {
        if Thread.isMainThread {
            let reading = MainActor.assumeIsolated { Self.readOnMain() }
            storage.withLock { $0.reading = reading }
            return
        }
        let shouldDispatch = storage.withLock { storage -> Bool in
            guard !storage.refreshPending else { return false }
            storage.refreshPending = true
            return true
        }
        guard shouldDispatch else { return }
        DispatchQueue.main.async { [storage] in
            let reading = MainActor.assumeIsolated { Self.readOnMain() }
            storage.withLock {
                $0.reading = reading
                $0.refreshPending = false
            }
        }
    }

    @MainActor
    private static func readOnMain() -> BatteryReading {
        let device = UIDevice.current
        if !device.isBatteryMonitoringEnabled {
            device.isBatteryMonitoringEnabled = true
        }
        return BatteryReading(
            level: BatteryMapping.level(fromRaw: device.batteryLevel),
            state: BatteryMapping.state(from: device.batteryState)
        )
    }
}

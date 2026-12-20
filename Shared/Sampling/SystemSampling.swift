import Foundation

/// 接口契约：采样器。App 每秒调一次 `sample()`；小组件用 `measure(over:)`。
protocol SystemSampling: Sendable {
    /// 采一次样，立即返回。
    ///
    /// 网速和 CPU 占用是「与上一次 `sample()` 之间的差值」算出来的，
    /// 所以同一个采样器第一次调用时，`traffic.rate`、`traffic.deltaSinceLastSample`、`cpu.usage` 为 nil。
    /// 可以在任意线程调用。
    func sample() -> SystemSnapshot
}

extension SystemSampling {
    /// 连采两次，中间隔 `window`，返回带网速和 CPU 占用的第二次快照。
    /// 小组件每次刷新只有几秒钟时间，用这个拿「此刻」的读数。
    func measure(over window: Duration = .seconds(1)) async -> SystemSnapshot {
        _ = sample()
        try? await Task.sleep(for: window)
        return sample()
    }
}

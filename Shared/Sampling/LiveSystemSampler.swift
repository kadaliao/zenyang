import Foundation

/// 读取真实系统状态的采样器。
///
/// 骨架阶段的占位实现：先返回假数据，让 App 和小组件能跑起来。
/// 真正的实现见 docs/DESIGN.md「采样」一节。
final class LiveSystemSampler: SystemSampling, @unchecked Sendable {
    init() {}

    func sample() -> SystemSnapshot {
        PreviewSampler().sample()
    }
}

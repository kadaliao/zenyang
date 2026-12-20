import Foundation

extension SystemSnapshot {
    /// 一份看起来合理的假数据：SwiftUI 预览、小组件占位、测试都用它。
    static let preview = SystemSnapshot(
        date: Date(timeIntervalSince1970: 1_797_800_000),
        network: NetworkStatus(
            kind: .wifi,
            radioTechnology: nil,
            ipv4Address: "192.168.1.23",
            ipv6Address: "240e:3b7:1c2a:5e00::1f",
            isExpensive: false,
            isConstrained: false,
            isVPNActive: false
        ),
        traffic: TrafficStatus(
            rate: NetworkRate(download: 12.4 * 1024 * 1024, upload: 320 * 1024),
            deltaSinceLastSample: ByteCounts(received: 13_002_342, sent: 327_680),
            wifiSinceBoot: ByteCounts(received: 18_640_000_000, sent: 2_310_000_000),
            cellularSinceBoot: ByteCounts(received: 1_920_000_000, sent: 264_000_000)
        ),
        battery: BatteryStatus(level: 0.82, state: .charging, isLowPowerMode: false),
        cpu: CPUStatus(usage: 0.23, perCoreUsage: [0.41, 0.35, 0.22, 0.18, 0.12, 0.10], coreCount: 6),
        memory: MemoryStatus(
            total: 8 * 1024 * 1024 * 1024,
            active: 2_900_000_000,
            wired: 1_500_000_000,
            compressed: 1_100_000_000
        ),
        storage: StorageStatus(total: 256_000_000_000, available: 68_400_000_000),
        device: DeviceStatus(
            modelName: "iPhone 16 Pro",
            modelIdentifier: "iPhone17,1",
            systemVersion: "iOS 27.2",
            bootDate: Date(timeIntervalSince1970: 1_797_800_000 - 273_600),
            thermal: .nominal
        )
    )
}

/// 不碰系统接口的假采样器：网速和 CPU 占用随时间起伏，其余固定。预览和界面调试用。
struct PreviewSampler: SystemSampling {
    func sample() -> SystemSnapshot {
        let now = Date()
        let t = now.timeIntervalSinceReferenceDate
        // 两个不同周期的正弦叠加，曲线看起来不那么规整。
        let wave = (sin(t / 3.1) + sin(t / 1.3) * 0.5 + 1.5) / 3
        let download = 14 * 1024 * 1024 * wave * wave
        let upload = 600 * 1024 * (1 - wave) * (1 - wave) + 8 * 1024

        var snapshot = SystemSnapshot.preview
        snapshot.date = now
        snapshot.traffic.rate = NetworkRate(download: download, upload: upload)
        snapshot.traffic.deltaSinceLastSample = ByteCounts(received: UInt64(download), sent: UInt64(upload))
        snapshot.cpu.usage = 0.12 + 0.3 * wave
        return snapshot
    }
}

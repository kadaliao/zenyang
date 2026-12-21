import Darwin
import Foundation

/// 读取真实系统状态的采样器。各项指标的读法见同目录下的 *Reader.swift，规则见 docs/DESIGN.md「采样」一节。
///
/// 这个类型只负责把各项读数拼成快照，并记住「上一次采样」，用来算网速和处理器占用。
final class LiveSystemSampler: SystemSampling, @unchecked Sendable {
    // @unchecked Sendable 的理由：唯一的可变存储属性 `state` 只在 `lock` 里读写（包括后台刷新存储容量的回调）。
    // 其余存储属性都是 let：PathObserver、BatteryCache 自身是 Sendable，host 和 device 是不可变的值。
    private let lock = NSLock()
    private var state = State()

    private let path = PathObserver()
    private let battery = BatteryCache()
    private let host: host_t = mach_host_self()
    private let device: DeviceConstants

    /// 存储容量变得慢，又可能读得慢，过这么久才在后台重读一次。
    private static let storageRefreshInterval: Duration = .seconds(30)

    private struct DeviceConstants {
        var modelName: String
        var modelIdentifier: String
        var systemVersion: String
        var bootDate: Date?
    }

    private struct State {
        var lastInstant: ContinuousClock.Instant?
        var counterTracks: [String: CounterTrack] = [:]
        var lastRate: NetworkRate?
        var lastTicks: [CoreTicks]?
        var lastCPU: CPUMath.Usage?
        var storage: StorageStatus?
        var storageReadAt: ContinuousClock.Instant?
        var storageRefreshing = false
        /// 第一次连上蜂窝时才创建：模拟器和只用 Wi-Fi 的场景用不到它，创建它还会打一堆日志。
        var radio: RadioReader?
    }

    init() {
        let identifier = DeviceInfo.modelIdentifier()
        device = DeviceConstants(
            modelName: DeviceModelTable.name(for: identifier),
            modelIdentifier: identifier,
            systemVersion: DeviceInfo.systemVersion(ProcessInfo.processInfo.operatingSystemVersion),
            bootDate: DeviceInfo.bootDate()
        )
        // 越早读越好：小组件创建采样器后马上就要采样。
        battery.refresh()
    }

    deinit {
        // mach_host_self() 每调一次都给端口加一个引用，要还回去。
        mach_port_deallocate(mach_task_self_, host)
    }

    func sample() -> SystemSnapshot {
        battery.refresh()
        let processInfo = ProcessInfo.processInfo
        let batteryReading = battery.latest
        let batteryStatus = BatteryStatus(
            level: batteryReading?.level,
            state: batteryReading?.state ?? .unknown,
            isLowPowerMode: processInfo.isLowPowerModeEnabled
        )
        let thermal = DeviceInfo.thermal(processInfo.thermalState)
        let memory = MemoryReader.read(host: host)
        let isVPNActive = VPNDetection.isActive(scopedInterfaceNames: VPNDetection.scopedInterfaceNames())
        let pathInfo = path.current

        return lock.withLock {
            let now = ContinuousClock.now
            let interval = state.lastInstant.map { Self.seconds(now - $0) }
            state.lastInstant = now

            let scan = InterfaceReader.scan()
            let network = networkStatus(scan: scan, path: pathInfo, isVPNActive: isVPNActive)
            let traffic = trafficStatus(scan: scan, interval: interval)
            let cpu = cpuStatus(interval: interval)
            let storage = storageStatus(now: now)

            return SystemSnapshot(
                date: Date(),
                network: network,
                traffic: traffic,
                battery: batteryStatus,
                cpu: cpu,
                memory: memory,
                storage: storage,
                device: DeviceStatus(
                    modelName: device.modelName,
                    modelIdentifier: device.modelIdentifier,
                    systemVersion: device.systemVersion,
                    bootDate: device.bootDate,
                    thermal: thermal
                )
            )
        }
    }

    // MARK: - 以下方法都只在 lock 里调用

    private func networkStatus(scan: InterfaceReader.Scan, path: PathInfo?, isVPNActive: Bool) -> NetworkStatus {
        let outgoing = AddressPicker.outgoingInterface(preferredNames: path?.interfaceNames ?? [], addresses: scan.addresses)
        let connection = ConnectionMath.resolve(path: path, outgoingInterface: outgoing)
        let addresses = connection.kind == .none ? nil : outgoing.flatMap { scan.addresses[$0] }

        var radioTechnology: String?
        var cellular: CellularStatus?
        if connection.kind == .cellular {
            if state.radio == nil { state.radio = RadioReader() }
            let reading = state.radio?.current()
            radioTechnology = reading?.generation
            cellular = reading?.cellular
        }

        return NetworkStatus(
            kind: connection.kind,
            radioTechnology: radioTechnology,
            ipv4Address: addresses.flatMap { AddressPicker.preferredIPv4($0.ipv4) },
            ipv6Address: addresses.flatMap { AddressPicker.preferredIPv6($0.ipv6) },
            isExpensive: connection.isExpensive,
            isConstrained: connection.isConstrained,
            isVPNActive: isVPNActive,
            cellular: cellular
        )
    }

    private func trafficStatus(scan: InterfaceReader.Scan, interval: Double?) -> TrafficStatus {
        let readings = InterfaceReader.counters(fallback: scan) { InterfaceCategory.of($0) != .ignored }
        let advance = TrafficMath.advance(state.counterTracks, with: readings, interval: interval ?? 0)
        state.counterTracks = advance.tracks

        var rate: NetworkRate?
        var delta: ByteCounts?
        if let interval {
            let sum = advance.deltas.values.reduce(ByteCounts.zero, +)
            delta = sum
            rate = TrafficMath.rate(sum, interval: interval) ?? state.lastRate ?? .zero
            state.lastRate = rate
        }

        let accumulated = advance.tracks.mapValues(\.accumulated)
        return TrafficStatus(
            rate: rate,
            deltaSinceLastSample: delta,
            wifiSinceBoot: TrafficMath.total(accumulated, in: .wifi),
            cellularSinceBoot: TrafficMath.total(accumulated, in: .cellular)
        )
    }

    private func cpuStatus(interval: Double?) -> CPUStatus {
        let ticks = CPUReader.readTicks(host: host)
        var usage: CPUMath.Usage?
        if let ticks, let previous = state.lastTicks, let interval {
            if interval >= TrafficMath.minimumInterval, let fresh = CPUMath.usage(from: previous, to: ticks) {
                usage = fresh
            } else {
                usage = state.lastCPU
            }
        }
        state.lastTicks = ticks
        state.lastCPU = usage
        return CPUStatus(
            usage: usage?.overall,
            perCoreUsage: usage?.perCore ?? [],
            coreCount: ticks?.count ?? ProcessInfo.processInfo.processorCount
        )
    }

    /// 第一次同步读，之后过期了就在后台重读，这一次先用旧值。
    private func storageStatus(now: ContinuousClock.Instant) -> StorageStatus {
        guard let cached = state.storage, let readAt = state.storageReadAt else {
            let fresh = StorageReader.read() ?? StorageStatus(total: 0, available: 0)
            state.storage = fresh
            state.storageReadAt = now
            return fresh
        }
        if now - readAt >= Self.storageRefreshInterval, !state.storageRefreshing {
            state.storageRefreshing = true
            DispatchQueue.global(qos: .utility).async { [weak self] in
                let fresh = StorageReader.read()
                guard let self else { return }
                lock.withLock {
                    if let fresh { state.storage = fresh }
                    state.storageReadAt = ContinuousClock.now
                    state.storageRefreshing = false
                }
            }
        }
        return cached
    }

    private static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

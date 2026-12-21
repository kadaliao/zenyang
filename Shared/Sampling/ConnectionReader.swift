import CFNetwork
import CoreTelephony
import Foundation
import Network
import os

// MARK: - 网络路径

/// 从 NWPath 里抽出来的、采样要用的几样东西。
struct PathInfo: Sendable, Equatable {
    var isSatisfied: Bool
    var usesWiFi: Bool
    var usesCellular: Bool
    var usesWired: Bool
    /// availableInterfaces 的类型，按系统给的优先顺序。
    var interfaceKinds: [ConnectionKind]
    /// availableInterfaces 的名字，按系统给的优先顺序。
    var interfaceNames: [String]
    var isExpensive: Bool
    var isConstrained: Bool
}

extension PathInfo {
    init(_ path: NWPath) {
        self.init(
            // requiresConnection 是按需连接（比如按需 VPN）还没拨起来，当作有网，交给接口类型判断。
            isSatisfied: path.status != .unsatisfied,
            usesWiFi: path.usesInterfaceType(.wifi),
            usesCellular: path.usesInterfaceType(.cellular),
            usesWired: path.usesInterfaceType(.wiredEthernet),
            interfaceKinds: path.availableInterfaces.map { ConnectionMath.kind(of: $0.type) },
            interfaceNames: path.availableInterfaces.map(\.name),
            isExpensive: path.isExpensive,
            isConstrained: path.isConstrained
        )
    }
}

/// 持有一个 NWPathMonitor，把最新的路径存在锁里。
final class PathObserver: Sendable {
    private let monitor = NWPathMonitor()
    private let latest = OSAllocatedUnfairLock<PathInfo?>(initialState: nil)

    init() {
        let latest = self.latest
        monitor.pathUpdateHandler = { path in
            let info = PathInfo(path)
            latest.withLock { $0 = info }
        }
        monitor.start(queue: DispatchQueue(label: "com.kadaliao.zenyang.path", qos: .utility))
    }

    deinit {
        monitor.cancel()
    }

    /// 刚创建时第一次回调还没来，为 nil。
    var current: PathInfo? {
        latest.withLock { $0 }
    }
}

// MARK: - 连接类型（纯函数）

enum ConnectionMath {
    static func kind(of type: NWInterface.InterfaceType) -> ConnectionKind {
        switch type {
        case .wifi: .wifi
        case .cellular: .cellular
        case .wiredEthernet: .wired
        case .loopback, .other: .other
        @unknown default: .other
        }
    }

    static func kind(from path: PathInfo) -> ConnectionKind {
        guard path.isSatisfied else { return .none }
        if path.usesWiFi { return .wifi }
        if path.usesCellular { return .cellular }
        if path.usesWired { return .wired }
        // 只报 other 时多半是 VPN 的 utun 排在最前，看看它底下的物理接口。
        if let physical = path.interfaceKinds.first(where: { $0 != .other && $0 != .none }) { return physical }
        return .other
    }

    struct Connection: Sendable, Equatable {
        var kind: ConnectionKind
        var isExpensive: Bool
        var isConstrained: Bool
    }

    /// 有路径就听路径的；路径回调还没来时，按出口接口推断，别直接报无网络。
    static func resolve(
        path: PathInfo?,
        outgoingInterface: String?,
        simulator: Bool = InterfaceCategory.isSimulator
    ) -> Connection {
        if let path {
            return Connection(kind: kind(from: path), isExpensive: path.isExpensive, isConstrained: path.isConstrained)
        }
        let kind: ConnectionKind
        switch outgoingInterface.map({ InterfaceCategory.of($0, simulator: simulator) }) {
        case .wifi: kind = .wifi
        case .cellular: kind = .cellular
        case .ignored, nil: kind = .none
        }
        return Connection(kind: kind, isExpensive: kind == .cellular, isConstrained: false)
    }
}

// MARK: - 蜂窝制式

enum RadioTechnologyMap {
    private static let prefix = "CTRadioAccessTechnology"

    /// CTRadioAccessTechnology* 常量 → 「5G」「4G」等。认不出的返回 nil。
    static func generation(for technology: String) -> String? {
        let key = technology.hasPrefix(prefix) ? String(technology.dropFirst(prefix.count)) : technology
        switch key {
        case "NR", "NRNSA":
            return "5G"
        case "LTE":
            return "4G"
        case "WCDMA", "HSDPA", "HSUPA", "eHRPD", "CDMAEVDORev0", "CDMAEVDORevA", "CDMAEVDORevB":
            return "3G"
        case "GPRS", "Edge", "CDMA1x":
            return "2G"
        default:
            return nil
        }
    }

    /// 双卡时优先取当前数据卡的制式。
    static func generation(technologies: [String: String], dataService: String?) -> String? {
        currentTechnology(technologies: technologies, dataService: dataService).flatMap(generation(for:))
    }

    /// 决定「当前制式」用的是哪一张卡的那个 CTRadioAccessTechnology* 值：
    /// 当前数据卡的值认得出就用它，否则按服务标识排序取第一个认得出的。
    static func currentTechnology(technologies: [String: String], dataService: String?) -> String? {
        if let dataService, let technology = technologies[dataService], generation(for: technology) != nil {
            return technology
        }
        return technologies.keys.sorted().lazy.compactMap { key in
            technologies[key].flatMap { generation(for: $0) != nil ? $0 : nil }
        }.first
    }

    /// NR 是独立组网，NRNSA 是非独立组网。别的制式返回 nil。
    static func fiveGMode(for technology: String) -> FiveGMode? {
        let key = technology.hasPrefix(prefix) ? String(technology.dropFirst(prefix.count)) : technology
        switch key {
        case "NR": return .standalone
        case "NRNSA": return .nonStandalone
        default: return nil
        }
    }
}

enum CellularDetails {
    /// 由 `serviceCurrentRadioAccessTechnology`（服务标识 → 制式）和 `dataServiceIdentifier` 拼出蜂窝细节。
    /// 卡的编号是服务标识排序后的位置，从 1 开始。一个服务都没有时返回 nil。
    static func status(technologies: [String: String], dataService: String?) -> CellularStatus? {
        guard !technologies.isEmpty else { return nil }
        let services = technologies.keys.sorted()
        let technology = RadioTechnologyMap.currentTechnology(technologies: technologies, dataService: dataService)
        // 系统没给数据卡、又只有一张卡时，上网用的就是这张。
        let dataServiceID = dataService ?? (services.count == 1 ? services[0] : nil)
        var index: Int?
        if services.count > 1, let dataService, let position = services.firstIndex(of: dataService) {
            index = position + 1
        }
        return CellularStatus(
            fiveGMode: technology.flatMap(RadioTechnologyMap.fiveGMode(for:)),
            serviceCount: services.count,
            dataServiceIndex: index,
            dataServiceID: dataServiceID
        )
    }
}

/// CTTelephonyNetworkInfo 不是 Sendable，这个类型也不是：只在 LiveSystemSampler 的锁里创建和使用。
final class RadioReader {
    private let info = CTTelephonyNetworkInfo()

    struct Reading {
        var generation: String?
        var cellular: CellularStatus?
    }

    /// 两项从同一次读到的数据算出来，免得制式和组网方式对不上。
    func current() -> Reading {
        guard let technologies = info.serviceCurrentRadioAccessTechnology, !technologies.isEmpty else {
            return Reading(generation: nil, cellular: nil)
        }
        let dataService = info.dataServiceIdentifier
        return Reading(
            generation: RadioTechnologyMap.generation(technologies: technologies, dataService: dataService),
            cellular: CellularDetails.status(technologies: technologies, dataService: dataService)
        )
    }
}

// MARK: - VPN

enum VPNDetection {
    static let tunnelPrefixes = ["tap", "tun", "ppp", "ipsec", "utun"]

    static func isActive(scopedInterfaceNames names: [String]) -> Bool {
        names.contains { name in tunnelPrefixes.contains { name.hasPrefix($0) } }
    }

    /// 系统代理设置里 `__SCOPED__` 的键是各个接口名，VPN 开着时会多出隧道接口。读不到时返回空数组。
    static func scopedInterfaceNames() -> [String] {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any],
              let scoped = settings["__SCOPED__"] as? [String: Any]
        else { return [] }
        return Array(scoped.keys)
    }
}

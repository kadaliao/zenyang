import Foundation

// 接口契约：App、小组件、测试都依赖这里的类型，改字段会牵动三处。

/// 某一时刻整机状态的快照。纯数据，不含任何系统调用。
struct SystemSnapshot: Sendable, Equatable {
    var date: Date
    var network: NetworkStatus
    var traffic: TrafficStatus
    var battery: BatteryStatus
    var cpu: CPUStatus
    var memory: MemoryStatus
    var storage: StorageStatus
    var device: DeviceStatus
}

// MARK: - 网络

enum ConnectionKind: String, Sendable, Equatable, CaseIterable {
    case wifi
    case cellular
    case wired
    case other
    /// 没有可用网络
    case none
}

struct NetworkStatus: Sendable, Equatable {
    var kind: ConnectionKind
    /// 蜂窝制式，如 "5G"、"4G"。不是蜂窝或读不到时为 nil。
    var radioTechnology: String?
    /// 当前出口接口上的本机 IPv4 地址。
    var ipv4Address: String?
    /// 当前出口接口上的本机 IPv6 地址（优先全局地址，不要 fe80 链路本地地址）。
    var ipv6Address: String?
    /// 系统标记为按流量计费的网络（蜂窝、个人热点）。
    var isExpensive: Bool
    /// 低数据模式。
    var isConstrained: Bool
    var isVPNActive: Bool
    /// 蜂窝网络的细节。不是蜂窝或读不到时为 nil。
    var cellular: CellularStatus? = nil
}

/// 5G 的组网方式。
enum FiveGMode: String, Sendable, Equatable {
    /// 独立组网（SA）。
    case standalone
    /// 非独立组网（NSA）：信令还走 4G。
    case nonStandalone
}

struct CellularStatus: Sendable, Equatable {
    /// 当前是 5G 时的组网方式。不是 5G 或分不出来时为 nil。
    var fiveGMode: FiveGMode?
    /// 有几张卡在服务：单卡 1，双卡 2。
    var serviceCount: Int
    /// 当前上网用的是第几张卡，从 1 开始（按系统给的服务标识排序）。只有一张卡或读不到时为 nil。
    var dataServiceIndex: Int?
    /// 当前数据卡的服务标识，系统给的不透明字符串。用来对上用户给卡起的名字（`PlanSettings.simNames`）。
    var dataServiceID: String?
}

/// 一对收、发字节数。
struct ByteCounts: Sendable, Equatable, Codable {
    var received: UInt64
    var sent: UInt64

    static let zero = ByteCounts(received: 0, sent: 0)

    var total: UInt64 { received &+ sent }

    static func + (lhs: ByteCounts, rhs: ByteCounts) -> ByteCounts {
        ByteCounts(received: lhs.received &+ rhs.received, sent: lhs.sent &+ rhs.sent)
    }
}

/// 网速，单位：字节/秒。
struct NetworkRate: Sendable, Equatable {
    var download: Double
    var upload: Double

    static let zero = NetworkRate(download: 0, upload: 0)
}

struct TrafficStatus: Sendable, Equatable {
    /// 当前网速。由相邻两次采样的差值算出，所以第一次采样时为 nil。
    var rate: NetworkRate?
    /// 本次采样与上一次采样之间实际收发的字节数（已处理计数器回绕）。第一次采样时为 nil。
    var deltaSinceLastSample: ByteCounts?
    /// 开机以来经 Wi-Fi 收发的累计字节数。系统计数器可能回绕，只能尽力而为。
    var wifiSinceBoot: ByteCounts
    /// 开机以来经蜂窝收发的累计字节数。同上。
    var cellularSinceBoot: ByteCounts
}

// MARK: - 电池

enum BatteryState: String, Sendable, Equatable {
    case unknown
    case unplugged
    case charging
    case full
}

struct BatteryStatus: Sendable, Equatable {
    /// 电量 0...1。读不到时为 nil（模拟器上就读不到）。
    var level: Double?
    var state: BatteryState
    var isLowPowerMode: Bool
}

// MARK: - 处理器

struct CPUStatus: Sendable, Equatable {
    /// 整机 CPU 占用 0...1。需要两次采样才能算；第一次采样、或系统不给数据时为 nil。
    var usage: Double?
    /// 每个核心的占用 0...1。拿不到时为空数组。
    var perCoreUsage: [Double]
    var coreCount: Int
}

// MARK: - 内存

struct MemoryStatus: Sendable, Equatable {
    /// 物理内存总量。
    var total: UInt64
    var active: UInt64
    var wired: UInt64
    var compressed: UInt64

    /// 已用 = 活跃 + 联动 + 压缩。
    var used: UInt64 { active &+ wired &+ compressed }
    var available: UInt64 { total > used ? total - used : 0 }
    var usedFraction: Double { total > 0 ? min(1, Double(used) / Double(total)) : 0 }
}

// MARK: - 存储

struct StorageStatus: Sendable, Equatable {
    var total: UInt64
    /// 可用空间，取「重要用途」口径，和系统设置里显示的可用空间接近。
    var available: UInt64

    var used: UInt64 { total > available ? total - available : 0 }
    var usedFraction: Double { total > 0 ? min(1, Double(used) / Double(total)) : 0 }
}

// MARK: - 设备

enum ThermalLevel: Int, Sendable, Equatable, Comparable {
    case nominal
    case fair
    case serious
    case critical

    static func < (lhs: ThermalLevel, rhs: ThermalLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct DeviceStatus: Sendable, Equatable {
    /// 市售名称，如 "iPhone 16 Pro"。型号表里查不到时退回 `modelIdentifier`。
    var modelName: String
    /// 硬件标识，如 "iPhone17,1"。
    var modelIdentifier: String
    /// 如 "iOS 27.2"。
    var systemVersion: String
    /// 开机时间。读不到时为 nil。
    var bootDate: Date?
    var thermal: ThermalLevel
}

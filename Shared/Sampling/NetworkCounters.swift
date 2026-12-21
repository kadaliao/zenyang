import Darwin
import Foundation

// MARK: - 接口归类

/// 一个网络接口的流量算在哪一类。
enum InterfaceCategory: Sendable, Equatable {
    case wifi
    case cellular
    /// lo0、utun*、ipsec*、awdl*、llw*、bridge*、ap* 等。VPN 的流量已经计在物理接口上，再算 utun 会重复。
    case ignored

    static let isSimulator: Bool = {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }()

    /// 模拟器里看到的是 Mac 的网卡（Mac mini 的有线口也叫 en0，Wi-Fi 可能是 en1），所以把所有 en* 都算进 Wi-Fi。
    static func of(_ name: String, simulator: Bool = isSimulator) -> InterfaceCategory {
        if name.hasPrefix("pdp_ip") { return .cellular }
        if simulator { return name.hasPrefix("en") ? .wifi : .ignored }
        return name == "en0" ? .wifi : .ignored
    }
}

// MARK: - 计数器与速率（纯函数）

enum CounterWidth: String, Sendable, Equatable, Codable {
    /// getifaddrs 的 if_data，每 4 GB 回绕一次。
    case bits32
    /// sysctl 的 ifmibdata 里的 if_data64。
    case bits64
}

/// 某个接口某一刻的收发计数器读数。
struct InterfaceCounter: Sendable, Equatable {
    var name: String
    var bytes: ByteCounts
    var width: CounterWidth
}

/// 采样器为每个接口记住的上一次读数。
struct CounterTrack: Sendable, Equatable, Codable {
    var width: CounterWidth
    /// 上一次的原始读数。
    var raw: ByteCounts
    /// 「开机以来」的估计值。64 位计数器直接等于原始读数；
    /// 32 位计数器是第一次看到的读数加上之后每次的增量，这样采样器活着的期间回绕不会让它倒退。
    var accumulated: ByteCounts
}

enum TrafficMath {
    /// 10 Gbit/s。手机上任何接口都到不了，超过它的增量只能是计数器被重置或读错了。
    static let maxPlausibleBytesPerSecond: Double = 1_250_000_000
    /// 两次采样间隔短于它时，速率沿用上一次的。
    static let minimumInterval: Double = 0.05

    /// 单个计数器从 previous 到 current 的增量。
    /// 64 位计数器变小只可能是被重置，返回 nil；32 位计数器变小按回绕一次算。
    static func counterDelta(from previous: UInt64, to current: UInt64, width: CounterWidth) -> UInt64? {
        switch width {
        case .bits64:
            return current >= previous ? current - previous : nil
        case .bits32:
            let p = previous & 0xFFFF_FFFF
            let c = current & 0xFFFF_FFFF
            return c >= p ? c - p : (1 << 32) - p + c
        }
    }

    /// 增量在给定间隔内是否可能真实发生。间隔不足 1 秒时按 1 秒的上限放宽，免得把正常的突发当成错误。
    static func isPlausible(_ delta: UInt64, interval: Double) -> Bool {
        guard interval.isFinite, interval >= 0 else { return false }
        return Double(delta) <= maxPlausibleBytesPerSecond * max(interval, 1)
    }

    /// 处理过回绕、重置和离谱值的增量。拿不准时一律当 0。
    static func sanitizedDelta(from previous: UInt64, to current: UInt64, width: CounterWidth, interval: Double) -> UInt64 {
        guard let delta = counterDelta(from: previous, to: current, width: width),
              isPlausible(delta, interval: interval)
        else { return 0 }
        return delta
    }

    struct Advance: Sendable, Equatable {
        var tracks: [String: CounterTrack]
        /// 每个接口这一次的增量。新出现的接口增量为 0（不能把它整个计数器算成这一秒的流量）。
        var deltas: [String: ByteCounts]
    }

    /// 用这一次的读数推进每个接口的跟踪状态。上一次有、这一次没有的接口直接丢弃。
    static func advance(_ tracks: [String: CounterTrack], with readings: [InterfaceCounter], interval: Double) -> Advance {
        var next: [String: CounterTrack] = [:]
        var deltas: [String: ByteCounts] = [:]
        for reading in readings {
            guard let prior = tracks[reading.name] else {
                next[reading.name] = CounterTrack(width: reading.width, raw: reading.bytes, accumulated: reading.bytes)
                deltas[reading.name] = .zero
                continue
            }
            guard prior.width == reading.width else {
                // 读取方式在 64 位和 32 位之间切换了：两种读数没法相减，这一次不算增量。
                let accumulated = reading.width == .bits64 ? reading.bytes : prior.accumulated
                next[reading.name] = CounterTrack(width: reading.width, raw: reading.bytes, accumulated: accumulated)
                deltas[reading.name] = .zero
                continue
            }
            let delta = ByteCounts(
                received: sanitizedDelta(from: prior.raw.received, to: reading.bytes.received, width: reading.width, interval: interval),
                sent: sanitizedDelta(from: prior.raw.sent, to: reading.bytes.sent, width: reading.width, interval: interval)
            )
            let accumulated = reading.width == .bits64 ? reading.bytes : prior.accumulated + delta
            next[reading.name] = CounterTrack(width: reading.width, raw: reading.bytes, accumulated: accumulated)
            deltas[reading.name] = delta
        }
        return Advance(tracks: next, deltas: deltas)
    }

    /// 字节差 ÷ 间隔。间隔太短或不是有限值时返回 nil，由调用方沿用上一次的速率。
    static func rate(_ delta: ByteCounts, interval: Double) -> NetworkRate? {
        guard interval.isFinite, interval >= minimumInterval else { return nil }
        return NetworkRate(download: Double(delta.received) / interval, upload: Double(delta.sent) / interval)
    }

    /// 某一类接口的合计。
    static func total(_ values: [String: ByteCounts], in category: InterfaceCategory, simulator: Bool = InterfaceCategory.isSimulator) -> ByteCounts {
        values.reduce(into: ByteCounts.zero) { sum, entry in
            if InterfaceCategory.of(entry.key, simulator: simulator) == category { sum = sum + entry.value }
        }
    }
}

// MARK: - 地址挑选（纯函数）

/// 一个接口上的地址，已转成字符串。
struct InterfaceAddresses: Sendable, Equatable {
    var ipv4: [String] = []
    var ipv6: [String] = []
}

enum AddressPicker {
    /// IPv6 地址的优先级，越小越好；nil 表示不要（链路本地、回环、未指定）。
    static func ipv6Rank(_ address: String) -> Int? {
        let lower = address.lowercased()
        if lower == "::1" || lower == "::" { return nil }
        // fe80::/10
        if lower.hasPrefix("fe8") || lower.hasPrefix("fe9") || lower.hasPrefix("fea") || lower.hasPrefix("feb") { return nil }
        // 2000::/3 全局单播
        if lower.hasPrefix("2") || lower.hasPrefix("3") { return 0 }
        // fc00::/7 唯一本地
        if lower.hasPrefix("fc") || lower.hasPrefix("fd") { return 1 }
        return 2
    }

    static func preferredIPv6(_ addresses: [String]) -> String? {
        addresses
            .compactMap { address in ipv6Rank(address).map { (rank: $0, address: address) } }
            .min { $0.rank < $1.rank }?
            .address
    }

    /// 跳过 169.254 自动分配地址，除非只剩它。
    static func preferredIPv4(_ addresses: [String]) -> String? {
        addresses.first { !$0.hasPrefix("169.254.") } ?? addresses.first
    }

    static func hasUsableAddress(_ addresses: InterfaceAddresses) -> Bool {
        addresses.ipv4.contains { !$0.hasPrefix("169.254.") } || preferredIPv6(addresses.ipv6) != nil
    }

    /// 当前出口接口：先按系统给的接口顺序找第一个有地址的物理接口（VPN 开着时排第一的是 utun，要跳过）；
    /// 系统还没给时，按 Wi-Fi、蜂窝的顺序找有地址的接口。iPhone 连着 Wi-Fi 时蜂窝通常也在线，所以 Wi-Fi 必须先找。
    static func outgoingInterface(
        preferredNames: [String],
        addresses: [String: InterfaceAddresses],
        simulator: Bool = InterfaceCategory.isSimulator
    ) -> String? {
        func usable(_ name: String) -> Bool {
            InterfaceCategory.of(name, simulator: simulator) != .ignored
                && addresses[name].map(hasUsableAddress) == true
        }
        if let name = preferredNames.first(where: usable) { return name }
        let names = addresses.keys.sorted()
        if let name = names.first(where: { InterfaceCategory.of($0, simulator: simulator) == .wifi && usable($0) }) { return name }
        return names.first { InterfaceCategory.of($0, simulator: simulator) == .cellular && usable($0) }
    }
}

// MARK: - 读取系统

enum InterfaceReader {
    struct Scan: Sendable, Equatable {
        /// 只收录 up 且 running 的接口上的地址。
        var addresses: [String: InterfaceAddresses] = [:]
        /// getifaddrs 给的 32 位计数器。
        var counters32: [String: ByteCounts] = [:]
    }

    /// 一次 getifaddrs，同时拿到地址和 32 位计数器。失败时返回空结果。
    static func scan() -> Scan {
        var result = Scan()
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return result }
        defer { freeifaddrs(head) }

        let ibytesOffset = MemoryLayout<if_data>.offset(of: \if_data.ifi_ibytes)
        let obytesOffset = MemoryLayout<if_data>.offset(of: \if_data.ifi_obytes)

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let entry = cursor {
            let ifa = entry.pointee
            cursor = ifa.ifa_next
            guard let namePointer = ifa.ifa_name, let address = ifa.ifa_addr else { continue }
            let name = String(cString: namePointer)
            let family = Int32(address.pointee.sa_family)

            if family == AF_LINK {
                // if_data 在头文件里是 #pragma pack(4) 的，按偏移逐个读、不假设对齐。
                guard let data = ifa.ifa_data, let ibytesOffset, let obytesOffset else { continue }
                let raw = UnsafeRawPointer(data)
                let received = raw.loadUnaligned(fromByteOffset: ibytesOffset, as: UInt32.self)
                let sent = raw.loadUnaligned(fromByteOffset: obytesOffset, as: UInt32.self)
                result.counters32[name] = ByteCounts(received: UInt64(received), sent: UInt64(sent))
                continue
            }

            let flags = Int32(bitPattern: ifa.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_RUNNING != 0, flags & IFF_LOOPBACK == 0 else { continue }
            if family == AF_INET, let text = numericHost(address, family: AF_INET) {
                result.addresses[name, default: InterfaceAddresses()].ipv4.append(text)
            } else if family == AF_INET6, let text = numericHost(address, family: AF_INET6) {
                result.addresses[name, default: InterfaceAddresses()].ipv6.append(text)
            }
        }
        return result
    }

    /// 用 inet_ntop 而不是 getnameinfo：后者会给链路本地地址带上「%en0」这样的后缀。
    private static func numericHost(_ address: UnsafeMutablePointer<sockaddr>, family: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
        let raw = UnsafeRawPointer(address)
        let ok: Bool
        if family == AF_INET {
            var sin = raw.loadUnaligned(as: sockaddr_in.self)
            ok = inet_ntop(AF_INET, &sin.sin_addr, &buffer, socklen_t(buffer.count)) != nil
        } else {
            var sin6 = raw.loadUnaligned(as: sockaddr_in6.self)
            ok = inet_ntop(AF_INET6, &sin6.sin6_addr, &buffer, socklen_t(buffer.count)) != nil
        }
        guard ok else { return nil }
        return buffer.withUnsafeBufferPointer { pointer in
            pointer.baseAddress.map { String(cString: $0) }
        }
    }

    // 64 位计数器取自 sysctl net.link.generic.ifdata.<index>.general（struct ifmibdata）。
    // 没用设计里提到的 NET_RT_IFLIST2：实测（macOS 27 本机进程和 iOS 27 模拟器）它给普通进程的 if_data64
    // 字节数被截成了低 32 位，和 getifaddrs 一样会回绕，而 ifmibdata 给的是完整值，和 netstat 一致。
    // iOS SDK 没有 net/if_mib.h，下面的常量和偏移照抄 xnu bsd/net/if_mib.h：
    // ifmd_name[16]、5 个 unsigned int、ifmd_filler[4]，之后是 if_data64（pack(4)，偏移 52），整体 180 字节。
    private static let netlinkGeneric: Int32 = 0
    private static let ifmibIfData: Int32 = 2
    private static let ifdataGeneral: Int32 = 1
    private static let ifmibNameLength = 16
    private static let ifmibDataOffset = 52
    private static let ifmibSize = 180

    /// 一个接口的 64 位计数器。被沙盒拒绝、接口不存在或编号已被别的接口占用时返回 nil。
    static func counter64(for name: String) -> ByteCounts? {
        let index = if_nametoindex(name)
        guard index > 0,
              let ibytesOffset = MemoryLayout<if_data64>.offset(of: \if_data64.ifi_ibytes),
              let obytesOffset = MemoryLayout<if_data64>.offset(of: \if_data64.ifi_obytes)
        else { return nil }
        var mib: [Int32] = [CTL_NET, PF_LINK, netlinkGeneric, ifmibIfData, Int32(bitPattern: index), ifdataGeneral]
        var buffer = [UInt8](repeating: 0, count: ifmibSize + 64)
        var length = buffer.count
        let status = buffer.withUnsafeMutableBytes { bytes in
            sysctl(&mib, UInt32(mib.count), bytes.baseAddress, &length, nil, 0)
        }
        guard status == 0, length >= ifmibDataOffset + obytesOffset + 8 else { return nil }
        return buffer.withUnsafeBytes { bytes -> ByteCounts? in
            // 两次调用之间接口可能被销毁、编号被复用，核对一下名字。
            let nameBytes = bytes.prefix(ifmibNameLength).prefix { $0 != 0 }
            guard String(decoding: nameBytes, as: UTF8.self) == name else { return nil }
            return ByteCounts(
                received: bytes.loadUnaligned(fromByteOffset: ifmibDataOffset + ibytesOffset, as: UInt64.self),
                sent: bytes.loadUnaligned(fromByteOffset: ifmibDataOffset + obytesOffset, as: UInt64.self)
            )
        }
    }

    /// 本次要用的计数器，只读 `include` 认可的接口。每个接口优先取 64 位，拿不到退回 getifaddrs 的 32 位。
    static func counters(fallback scan: Scan, include: (String) -> Bool) -> [InterfaceCounter] {
        scan.counters32.compactMap { name, narrow in
            guard include(name) else { return nil }
            if let wide = counter64(for: name) {
                return InterfaceCounter(name: name, bytes: wide, width: .bits64)
            }
            return InterfaceCounter(name: name, bytes: narrow, width: .bits32)
        }
    }
}

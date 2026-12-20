import Darwin
import Foundation

/// 一个核心开机以来的累计 tick。系统给的是 32 位计数器。
struct CoreTicks: Sendable, Equatable {
    var user: UInt32
    var system: UInt32
    var idle: UInt32
    var nice: UInt32
}

enum CPUMath {
    struct Usage: Sendable, Equatable {
        var overall: Double
        var perCore: [Double]
    }

    /// 两次 tick 读数求差得出占用。核心数对不上、或这段时间一个 tick 都没走时返回 nil。
    static func usage(from previous: [CoreTicks], to current: [CoreTicks]) -> Usage? {
        guard !current.isEmpty, previous.count == current.count else { return nil }
        var busyAll: UInt64 = 0
        var totalAll: UInt64 = 0
        var perCore: [Double] = []
        perCore.reserveCapacity(current.count)
        for (before, after) in zip(previous, current) {
            // &- 让 32 位计数器回绕一次时仍得到正确的差。
            let busy = UInt64(after.user &- before.user) + UInt64(after.system &- before.system) + UInt64(after.nice &- before.nice)
            let total = busy + UInt64(after.idle &- before.idle)
            perCore.append(total > 0 ? Double(busy) / Double(total) : 0)
            busyAll += busy
            totalAll += total
        }
        guard totalAll > 0 else { return nil }
        return Usage(overall: min(1, Double(busyAll) / Double(totalAll)), perCore: perCore)
    }
}

enum CPUReader {
    /// host_processor_info(PROCESSOR_CPU_LOAD_INFO)。失败时返回 nil。
    static func readTicks(host: host_t) -> [CoreTicks]? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let status = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount)
        guard status == KERN_SUCCESS, let info else { return nil }
        defer {
            // 内核把数组映射进本进程的地址空间，用完必须还回去，否则每秒漏一页。
            vm_deallocate(
                mach_task_self_,
                vm_address_t(UInt(bitPattern: info)),
                vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)
            )
        }
        let stride = Int(CPU_STATE_MAX)
        let cores = Int(cpuCount)
        guard cores > 0, Int(infoCount) >= cores * stride else { return nil }
        return (0..<cores).map { core in
            let base = core * stride
            return CoreTicks(
                user: UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]),
                system: UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]),
                idle: UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]),
                nice: UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)])
            )
        }
    }
}

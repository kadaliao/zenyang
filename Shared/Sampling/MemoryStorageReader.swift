import Darwin
import Foundation

enum MemoryReader {
    /// host_statistics64(HOST_VM_INFO64)。失败时只有总量，其余为 0。
    static func read(host: host_t) -> MemoryStatus {
        let total = ProcessInfo.processInfo.physicalMemory
        var status = MemoryStatus(total: total, active: 0, wired: 0, compressed: 0)

        var stats = vm_statistics64()
        // HOST_VM_INFO64_COUNT 是个算式宏，Swift 里拿不到，自己算。
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return status }

        let pageSize = pageSize(host: host)
        guard pageSize > 0 else { return status }
        status.active = UInt64(stats.active_count) &* pageSize
        status.wired = UInt64(stats.wire_count) &* pageSize
        status.compressed = UInt64(stats.compressor_page_count) &* pageSize
        return status
    }

    /// arm64 上是 16 KB。不用全局变量 vm_page_size：Swift 6 把它当成不安全的共享可变状态。
    private static func pageSize(host: host_t) -> UInt64 {
        var size: vm_size_t = 0
        if host_page_size(host, &size) == KERN_SUCCESS, size > 0 { return UInt64(size) }
        let fallback = sysconf(Int32(_SC_PAGESIZE))
        return fallback > 0 ? UInt64(fallback) : 0
    }
}

enum StorageReader {
    /// 主目录所在卷的容量。读不到时返回 nil。
    ///
    /// 「重要用途可用空间」要统计可清除的缓存，在真机上可能要几十毫秒，所以采样器会缓存它，不每秒都读。
    static func read() -> StorageStatus? {
        let url = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        guard let values = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
        ]) else { return nil }
        guard let total = values.volumeTotalCapacity, total > 0 else { return nil }
        let available: Int64
        if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
            available = important
        } else if let plain = values.volumeAvailableCapacity, plain >= 0 {
            available = Int64(plain)
        } else {
            return nil
        }
        let totalBytes = UInt64(total)
        return StorageStatus(total: totalBytes, available: min(UInt64(available), totalBytes))
    }
}

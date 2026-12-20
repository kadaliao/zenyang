import Darwin
import Foundation

enum DeviceModelTable {
    /// iPhone 11 及以后，和 Xcode 27.2 自带的模拟器机型描述（*.simdevicetype 的 modelIdentifier）核对过。
    /// 新机型发布后要补；查不到时界面显示硬件标识本身。
    static let names: [String: String] = [
        "iPhone12,1": "iPhone 11",
        "iPhone12,3": "iPhone 11 Pro",
        "iPhone12,5": "iPhone 11 Pro Max",
        "iPhone12,8": "iPhone SE（第二代）",
        "iPhone13,1": "iPhone 12 mini",
        "iPhone13,2": "iPhone 12",
        "iPhone13,3": "iPhone 12 Pro",
        "iPhone13,4": "iPhone 12 Pro Max",
        "iPhone14,4": "iPhone 13 mini",
        "iPhone14,5": "iPhone 13",
        "iPhone14,2": "iPhone 13 Pro",
        "iPhone14,3": "iPhone 13 Pro Max",
        "iPhone14,6": "iPhone SE（第三代）",
        "iPhone14,7": "iPhone 14",
        "iPhone14,8": "iPhone 14 Plus",
        "iPhone15,2": "iPhone 14 Pro",
        "iPhone15,3": "iPhone 14 Pro Max",
        "iPhone15,4": "iPhone 15",
        "iPhone15,5": "iPhone 15 Plus",
        "iPhone16,1": "iPhone 15 Pro",
        "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone17,1": "iPhone 16 Pro",
        "iPhone17,2": "iPhone 16 Pro Max",
        "iPhone17,3": "iPhone 16",
        "iPhone17,4": "iPhone 16 Plus",
        "iPhone17,5": "iPhone 16e",
        "iPhone18,1": "iPhone 17 Pro",
        "iPhone18,2": "iPhone 17 Pro Max",
        "iPhone18,3": "iPhone 17",
        "iPhone18,4": "iPhone Air",
        "iPhone18,5": "iPhone 17e",
        "iPhone19,2": "iPhone 18 Pro",
        "iPhone19,3": "iPhone 18 Pro Max",
        "iPhone19,4": "iPhone Duo",
    ]

    static func name(for identifier: String) -> String {
        names[identifier] ?? identifier
    }
}

enum DeviceInfo {
    /// 真机读 hw.machine；模拟器的 hw.machine 是 Mac 的「arm64」，要读模拟器给的环境变量。
    static func modelIdentifier(
        simulator: Bool = InterfaceCategory.isSimulator,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> String {
        if simulator, let identifier = environment["SIMULATOR_MODEL_IDENTIFIER"], !identifier.isEmpty {
            return identifier
        }
        return sysctlString("hw.machine") ?? "iPhone"
    }

    static func systemVersion(_ version: OperatingSystemVersion) -> String {
        var text = "iOS \(version.majorVersion).\(version.minorVersion)"
        if version.patchVersion > 0 { text += ".\(version.patchVersion)" }
        return text
    }

    /// sysctl kern.boottime。读不到时为 nil。
    static func bootDate() -> Date? {
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        var value = timeval()
        var size = MemoryLayout<timeval>.stride
        guard sysctl(&mib, UInt32(mib.count), &value, &size, nil, 0) == 0 else { return nil }
        return bootDate(seconds: Int(value.tv_sec), microseconds: Int(value.tv_usec))
    }

    /// 0 或负数说明没读到，别把 1970 年当成开机时间。
    static func bootDate(seconds: Int, microseconds: Int) -> Date? {
        guard seconds > 0, (0..<1_000_000).contains(microseconds) else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(seconds) + TimeInterval(microseconds) / 1_000_000)
    }

    static func thermal(_ state: ProcessInfo.ThermalState) -> ThermalLevel {
        switch state {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .nominal
        }
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size + 1)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let text = buffer.withUnsafeBufferPointer { pointer in
            pointer.baseAddress.map { String(cString: $0) }
        }
        return text?.isEmpty == false ? text : nil
    }
}

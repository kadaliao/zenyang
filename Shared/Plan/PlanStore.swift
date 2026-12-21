import Foundation

enum AppGroup {
    /// App 和小组件共用的容器。要和两个目标的 entitlements 里写的一致（见 project.yml）。
    static let identifier = "group.com.kadaliao.zenyang"
}

/// 接口契约：套餐设置和流量账本的存取。
///
/// 两样东西分开存成两个文件：设置只有 App 写；账本谁采样谁写。
/// 分开是为了让小组件写账本时不会把 App 刚改的设置盖回去。
final class PlanStore: Sendable {
    /// 共用容器里的那一份。拿不到容器（没配 App Group，或在单元测试里）时退回本进程自己的目录，
    /// 那样 App 和小组件就各记各的，`isShared` 为 false。
    static let shared = PlanStore(directory: sharedDirectory ?? privateDirectory)

    static var isShared: Bool { sharedDirectory != nil }

    private static let sharedDirectory: URL? = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier)?
        .appendingPathComponent("Plan", isDirectory: true)

    private static var privateDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Plan", isDirectory: true)
    }

    static let settingsFileName = "settings.json"
    static let ledgerFileName = "ledger.json"

    let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    func loadSettings() -> PlanSettings {
        load(PlanSettings.self, from: Self.settingsFileName) ?? PlanSettings()
    }

    func saveSettings(_ settings: PlanSettings) {
        save(settings, to: Self.settingsFileName)
    }

    func loadLedger() -> PlanLedger {
        load(PlanLedger.self, from: Self.ledgerFileName) ?? PlanLedger()
    }

    func saveLedger(_ ledger: PlanLedger) {
        save(ledger, to: Self.ledgerFileName)
    }

    /// 文件不存在或读不懂都返回 nil：宁可从头记，也不能因为一个坏文件起不来。
    private func load<Value: Decodable>(_ type: Value.Type, from name: String) -> Value? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(name)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func save<Value: Encodable>(_ value: Value, to name: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // 原子写入：另一个进程不会读到写了一半的文件。
        // 设备锁着时小组件也要能读写，所以只要求「开机后解锁过一次」。
        try? data.write(
            to: directory.appendingPathComponent(name),
            options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
    }
}

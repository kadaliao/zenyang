import Foundation

extension PlanStore {
    enum LedgerLoad: Equatable {
        case loaded(PlanLedger)
        /// 还没有账本文件：第一次记账。
        case missing
        /// 文件在、读得出来，但不是一份账本：只能从头记。
        case corrupt
        /// 文件在但读不出来（比如开机后还没解锁过，文件受保护）：这一次不该写，免得用空账本把旧账盖掉。
        case unreadable
    }

    /// 和 `loadLedger()` 一样读账本，但分清「没有」「坏了」「暂时读不了」。
    /// `loadLedger()` 把这几种都当成空账本，记账时用它会在读不了文件的那一刻把历史清空。
    func loadLedgerChecked() -> LedgerLoad {
        let url = directory.appendingPathComponent(Self.ledgerFileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return .missing }
        guard let data = try? Data(contentsOf: url) else { return .unreadable }
        guard let ledger = try? JSONDecoder().decode(PlanLedger.self, from: data) else { return .corrupt }
        return .loaded(ledger)
    }
}

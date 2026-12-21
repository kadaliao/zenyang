import Foundation

// 接口契约：「怎样？」这个问题的答案。

enum VerdictLevel: Int, Sendable, Equatable, Comparable {
    /// 正常，不用操心。
    case good
    /// 值得留意。
    case attention
    /// 需要处理。
    case warning

    static func < (lhs: VerdictLevel, rhs: VerdictLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// 一条具体的说法，比如「电量只剩 12%」。
struct Remark: Sendable, Equatable, Identifiable {
    enum Subject: String, Sendable, Equatable, CaseIterable {
        case network
        case battery
        case thermal
        case storage
        /// 本期套餐流量。
        case dataPlan
        case memory
        case cpu
    }

    var subject: Subject
    var level: VerdictLevel
    /// 短句，不带标点，如「电量只剩 12%」「机身有点烫」。
    var text: String

    var id: String { "\(subject.rawValue)-\(level.rawValue)-\(text)" }
}

struct Verdict: Sendable, Equatable {
    /// 整体结论，取所有 remark 里最严重的一级。
    var level: VerdictLevel
    /// 一两个字的结论：「挺好」「还行」「不太好」。
    var headline: String
    /// 只收录需要留意或处理的事，按严重程度从高到低排。一切正常时为空。
    var remarks: [Remark]

    /// 某一项指标的级别，供界面决定这一行要不要上色。
    func level(for subject: Remark.Subject) -> VerdictLevel {
        remarks.filter { $0.subject == subject }.map(\.level).max() ?? .good
    }

    /// 一句完整的话，如「还行，电量只剩 18%。」。最多带两条说法。
    var sentence: String {
        guard !remarks.isEmpty else { return "\(headline)，没什么要操心的。" }
        let parts = remarks.prefix(2).map(\.text).joined(separator: "，")
        return "\(headline)，\(parts)。"
    }
}

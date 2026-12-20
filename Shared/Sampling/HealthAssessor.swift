import Foundation

/// 把一份快照变成「怎样？」的答案。纯函数，规则见 docs/DESIGN.md「结论」一节。
///
/// 骨架阶段的占位实现：永远回答「挺好」。
enum HealthAssessor {
    static func assess(_ snapshot: SystemSnapshot) -> Verdict {
        Verdict(level: .good, headline: "挺好", remarks: [])
    }
}

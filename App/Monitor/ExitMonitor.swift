import Foundation
import Observation

/// 网络出口：打开时、换网络时、之后每分钟各查一次。
@MainActor
@Observable
final class ExitMonitor {
    /// 切代理节点时本机收不到任何通知，只能定时再查。
    static let interval: Duration = .seconds(60)

    private(set) var results: [ExitRoute: ExitResult] = [:]
    private(set) var isChecking = false

    @ObservationIgnored private let checker: any ExitChecking
    @ObservationIgnored private var task: Task<Void, Never>?

    init(checker: any ExitChecking = ExitChecker.shared) {
        self.checker = checker
    }

    func start() {
        guard task == nil else { return }
        run(after: .zero)
    }

    func stop() {
        task?.cancel()
        task = nil
        isChecking = false
    }

    func recheck() {
        run(after: .zero)
    }

    /// 换了网络或开关了 VPN：旧结果已经不算数，先清掉，等新网络稳一下再查。
    func networkChanged() {
        guard task != nil else { return }
        results = [:]
        run(after: .seconds(1))
    }

    private func run(after delay: Duration) {
        task?.cancel()
        isChecking = true
        task = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            while !Task.isCancelled {
                await self?.checkAll()
                do { try await Task.sleep(for: Self.interval) } catch { return }
            }
        }
    }

    private func checkAll() async {
        isChecking = true
        let checker = self.checker
        await withTaskGroup(of: (ExitRoute, ExitResult).self) { group in
            for route in ExitRoute.allCases {
                group.addTask { (route, await checker.check(route)) }
            }
            for await (route, result) in group {
                // 被取消时请求会以失败收场，那不是真的连不上。
                guard !Task.isCancelled else { continue }
                results[route] = result
            }
        }
        if !Task.isCancelled { isChecking = false }
    }
}

import Foundation

/// 查出口的来源。平时是 `ExitChecker`，调试场景换成假数据。
protocol ExitChecking: Sendable {
    func check(_ route: ExitRoute) async -> ExitResult
}

/// 真的发请求去问：对方看到的地址只有对方知道，在本机上推断不出来。
///
/// claude.ai 和 Cloudflare 自己的 `/cdn-cgi/trace` 会原样报出来访地址和国家，不用登录。
/// 省市要拿这个地址去 ipwho.is 另查，查过的按地址记住，不重复问。
struct ExitChecker: ExitChecking {
    static let shared = ExitChecker()

    func check(_ route: ExitRoute) async -> ExitResult {
        // 每次新建会话：切了节点以后，旧连接还走着原来的出口，复用它会查出旧地址。
        let session = Self.makeSession()
        defer { session.finishTasksAndInvalidate() }
        let found: ExitReading? = switch route {
        case .claude: await trace("claude.ai", session)
        case .abroad: await trace("www.cloudflare.com", session)
        case .domestic: await get("https://myip.ipip.net/json", session).flatMap { ExitParsing.ipip($0, at: .now) }
        }
        guard let found else { return .failed(at: .now) }
        guard route != .domestic, let place = await place(of: found.ip, session) else { return .found(found) }
        return .found(ExitParsing.merge(found, with: place))
    }

    private func trace(_ host: String, _ session: URLSession) async -> ExitReading? {
        guard let data = await get("https://\(host)/cdn-cgi/trace", session) else { return nil }
        return ExitParsing.trace(String(decoding: data, as: UTF8.self), host: host, at: .now)
    }

    private func place(of ip: String, _ session: URLSession) async -> ExitParsing.Place? {
        if let known = PlaceCache.load(ip) { return known }
        guard let data = await get("https://ipwho.is/\(ip)?lang=zh-CN", session),
              let place = ExitParsing.ipwho(data) else { return nil }
        PlaceCache.save(place, for: ip)
        return place
    }

    private func get(_ address: String, _ session: URLSession) async -> Data? {
        guard let url = URL(string: address),
              let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    /// 不带、也不留任何 Cookie、缓存和凭据。小组件刷新的时间有限，超时给短一点。
    private static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 10
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }
}

/// 最近几个地址的归属地，App 和小组件共用。
private enum PlaceCache {
    private struct Entry: Codable {
        var ip: String
        var place: ExitParsing.Place
        var savedAt: Date
    }

    private static let key = "exitPlaces"
    private static let lifetime: TimeInterval = 7 * 86_400
    private static let capacity = 20
    private static var defaults: UserDefaults? { UserDefaults(suiteName: AppGroup.identifier) }

    private static func entries() -> [Entry] {
        guard let data = defaults?.data(forKey: key) else { return [] }
        return ((try? JSONDecoder().decode([Entry].self, from: data)) ?? [])
            .filter { abs($0.savedAt.timeIntervalSinceNow) < lifetime }
    }

    static func load(_ ip: String) -> ExitParsing.Place? { entries().first { $0.ip == ip }?.place }

    static func save(_ place: ExitParsing.Place, for ip: String) {
        let kept = entries().filter { $0.ip != ip }.prefix(capacity - 1)
        let all = [Entry(ip: ip, place: place, savedAt: .now)] + kept
        if let data = try? JSONEncoder().encode(all) { defaults?.set(data, forKey: key) }
    }
}

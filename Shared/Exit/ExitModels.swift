import Foundation
import Network

/// 三条要查的路。开着分流代理时，去不同网站的出口可能不一样，所以要分开查。
enum ExitRoute: String, Codable, Sendable, CaseIterable {
    case claude
    case abroad
    case domestic

    var title: String {
        switch self {
        case .claude: "claude.ai"
        case .abroad: "其他国外网站"
        case .domestic: "国内网站"
        }
    }
}

/// 对方看到的地址，和这个地址在哪里。
struct ExitReading: Codable, Sendable, Equatable {
    var ip: String
    /// 两位国家或地区代码，如 "US"。
    var countryCode: String?
    var region: String?
    var city: String?
    /// 地址属于哪家网络，如 "Google LLC"。
    var network: String?
    var checkedAt: Date

    /// 「美国 加利福尼亚州 圣何塞」。相邻重复的只写一次（「新加坡 新加坡」）。
    var placeText: String {
        var parts: [String] = []
        for part in [countryCode.map(Self.countryName), region, city] {
            guard let part, !part.isEmpty, part != parts.last else { continue }
            parts.append(part)
        }
        return parts.isEmpty ? "地区未知" : parts.joined(separator: " ")
    }

    var countryText: String { countryCode.map(Self.countryName) ?? "地区未知" }

    static func countryName(_ code: String) -> String {
        switch code {
        // 系统给的是「中国大陆」和带「特别行政区」的全称，太长。
        case "CN": "中国"
        case "HK": "中国香港"
        case "MO": "中国澳门"
        default: Locale(identifier: "zh-Hans").localizedString(forRegionCode: code) ?? code
        }
    }
}

enum ExitResult: Codable, Sendable, Equatable {
    case found(ExitReading)
    /// 没连上，或者回来的东西不对。
    case failed(at: Date)

    var reading: ExitReading? {
        if case .found(let reading) = self { reading } else { nil }
    }
}

/// 解析各家返回的内容。都是纯函数。
enum ExitParsing {
    /// Cloudflare 的 `/cdn-cgi/trace`：每行一个 `键=值`。
    /// 核对 `h`，免得把酒店 Wi-Fi 登录页之类的内容当成结果。
    static func trace(_ text: String, host: String, at date: Date) -> ExitReading? {
        var fields: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let pair = line.split(separator: "=", maxSplits: 1)
            if pair.count == 2 { fields[String(pair[0])] = String(pair[1]) }
        }
        guard fields["h"] == host, let ip = fields["ip"], isAddress(ip) else { return nil }
        // XX 是未知，T1 是 Tor。
        let code = fields["loc"].flatMap { $0.count == 2 && $0 != "XX" && $0 != "T1" ? $0 : nil }
        return ExitReading(ip: ip, countryCode: code, checkedAt: date)
    }

    private struct IPIP: Decodable {
        struct Payload: Decodable {
            var ip: String
            var location: [String]
        }
        var data: Payload
    }

    /// ipip.net：`location` 依次是国家、省、市、区、运营商，国家是中文名。
    static func ipip(_ data: Data, at date: Date) -> ExitReading? {
        guard let payload = try? JSONDecoder().decode(IPIP.self, from: data).data, isAddress(payload.ip) else { return nil }
        func field(_ index: Int) -> String? {
            guard payload.location.indices.contains(index) else { return nil }
            let value = payload.location[index]
            return value.isEmpty ? nil : value
        }
        let country = field(0)
        var reading = ExitReading(ip: payload.ip, region: field(1), city: field(2), network: field(4), checkedAt: date)
        if country == "中国" {
            // 港澳台写在「省」那一格。
            switch reading.region {
            case "香港": reading.countryCode = "HK"; reading.region = nil
            case "澳门": reading.countryCode = "MO"; reading.region = nil
            case "台湾": reading.countryCode = "TW"; reading.region = nil
            default: reading.countryCode = "CN"
            }
            if reading.countryCode != "CN", ["香港", "澳门", "台湾"].contains(reading.city ?? "") { reading.city = nil }
        } else {
            reading.countryCode = country.flatMap { name in
                Locale.Region.isoRegions.map(\.identifier).first {
                    $0.count == 2 && ExitReading.countryName($0) == name
                }
            }
        }
        return reading
    }

    struct Place: Codable, Sendable, Equatable {
        var countryCode: String?
        var region: String?
        var city: String?
        var network: String?
    }

    private struct IPWho: Decodable {
        struct Connection: Decodable {
            var org: String?
            var isp: String?
        }
        var success: Bool
        var country_code: String?
        var region: String?
        var city: String?
        var connection: Connection?
    }

    static func ipwho(_ data: Data) -> Place? {
        guard let body = try? JSONDecoder().decode(IPWho.self, from: data), body.success else { return nil }
        return Place(
            countryCode: body.country_code, region: body.region.map(simplified), city: body.city.map(simplified),
            network: body.connection?.isp ?? body.connection?.org
        )
    }

    /// 补上省市和所属网络。国家以 Cloudflare 看到的为准；两边国家对不上时，
    /// 归属地库的省市不可信，只留所属网络。
    static func merge(_ reading: ExitReading, with place: Place) -> ExitReading {
        var merged = reading
        merged.network = place.network
        if reading.countryCode == nil || reading.countryCode == place.countryCode {
            merged.countryCode = reading.countryCode ?? place.countryCode
            merged.region = place.region
            merged.city = place.city
        }
        return merged
    }

    /// 归属地库的中文地名里混着繁体（「聖荷西」）。
    static func simplified(_ text: String) -> String {
        text.applyingTransform(StringTransform("Hant-Hans"), reverse: false) ?? text
    }

    static func isAddress(_ text: String) -> Bool {
        IPv4Address(text) != nil || IPv6Address(text) != nil
    }
}

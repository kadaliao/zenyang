import Foundation
import Testing

@Suite("网络出口")
struct ExitTests {
    let now = Date(timeIntervalSince1970: 1_797_800_000)

    @Test func parsesTrace() {
        let text = "fl=1\nh=claude.ai\nip=203.0.113.24\nuag=a=b\nloc=US\n"
        #expect(ExitParsing.trace(text, host: "claude.ai", at: now)
            == ExitReading(ip: "203.0.113.24", countryCode: "US", checkedAt: now))
        #expect(ExitParsing.trace("h=claude.ai\nip=2001:db8::1\nloc=JP", host: "claude.ai", at: now)?.ip == "2001:db8::1")
    }

    @Test func rejectsWrongPages() {
        #expect(ExitParsing.trace("<html>登录</html>", host: "claude.ai", at: now) == nil)
        #expect(ExitParsing.trace("h=other.com\nip=203.0.113.24", host: "claude.ai", at: now) == nil)
        #expect(ExitParsing.trace("h=claude.ai\nip=oops", host: "claude.ai", at: now) == nil)
    }

    @Test func unknownCountryIsNil() {
        for code in ["XX", "T1"] {
            #expect(ExitParsing.trace("h=claude.ai\nip=203.0.113.24\nloc=\(code)", host: "claude.ai", at: now)?.countryCode == nil)
        }
    }

    private func ipip(_ location: String) -> ExitReading? {
        ExitParsing.ipip(Data(#"{"ret":"ok","data":{"ip":"203.0.113.24","location":\#(location)}}"#.utf8), at: now)
    }

    @Test func parsesDomestic() {
        #expect(ipip(#"["中国","北京","北京","","电信"]"#)?.placeText == "中国 北京")
        #expect(ipip(#"["中国","广东","深圳","","联通"]"#)?.network == "联通")
        #expect(ipip(#"["中国","香港","","",""]"#)?.placeText == "中国香港")
        #expect(ipip(#"["美国","加利福尼亚州","","",""]"#)?.countryCode == "US")
        #expect(ipip("[]")?.placeText == "地区未知")
    }

    @Test func parsesPlaceAndConvertsToSimplified() {
        let json = #"{"success":true,"country_code":"US","region":"加利福尼亚州","city":"聖荷西","connection":{"isp":"Google LLC"}}"#
        let place = ExitParsing.ipwho(Data(json.utf8))
        #expect(place?.city == "圣荷西")
        #expect(place?.network == "Google LLC")
        #expect(ExitParsing.ipwho(Data(#"{"success":false}"#.utf8)) == nil)
    }

    @Test func conflictingCountryDropsRegion() {
        let reading = ExitReading(ip: "203.0.113.24", countryCode: "US", checkedAt: now)
        let place = ExitParsing.Place(countryCode: "JP", region: "东京都", city: "东京", network: "X")
        #expect(ExitParsing.merge(reading, with: place).placeText == "美国")
        #expect(ExitParsing.merge(reading, with: place).network == "X")
    }

    @Test func repeatedNamesAppearOnce() {
        let reading = ExitReading(ip: "203.0.113.24", countryCode: "SG", region: "新加坡", city: "新加坡", checkedAt: now)
        #expect(reading.placeText == "新加坡")
    }
}

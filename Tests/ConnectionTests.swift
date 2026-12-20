import CoreTelephony
import Foundation
import Testing

struct AddressPickerTests {
    @Test func ipv6RankPrefersGlobalThenUniqueLocal() {
        #expect(AddressPicker.ipv6Rank("240e:3b7:1c2a:5e00::1f") == 0)
        #expect(AddressPicker.ipv6Rank("2001:db8::1") == 0)
        #expect(AddressPicker.ipv6Rank("fd12:3456::1") == 1)
        #expect(AddressPicker.ipv6Rank("fe80::1c2b:3cff:fe4d:5e6f") == nil)
        #expect(AddressPicker.ipv6Rank("FE80::1") == nil)
        #expect(AddressPicker.ipv6Rank("febf::1") == nil)
        #expect(AddressPicker.ipv6Rank("::1") == nil)
        #expect(AddressPicker.ipv6Rank("::") == nil)
    }

    @Test func preferredIPv6SkipsLinkLocal() {
        #expect(AddressPicker.preferredIPv6(["fe80::1", "fd00::2", "2408:8000::3"]) == "2408:8000::3")
        #expect(AddressPicker.preferredIPv6(["fe80::1", "fd00::2"]) == "fd00::2")
        #expect(AddressPicker.preferredIPv6(["fe80::1"]) == nil)
        #expect(AddressPicker.preferredIPv6([]) == nil)
    }

    @Test func preferredIPv4SkipsSelfAssigned() {
        #expect(AddressPicker.preferredIPv4(["169.254.3.4", "192.168.1.23"]) == "192.168.1.23")
        #expect(AddressPicker.preferredIPv4(["169.254.3.4"]) == "169.254.3.4")
        #expect(AddressPicker.preferredIPv4([]) == nil)
    }

    private let addresses: [String: InterfaceAddresses] = [
        "en0": InterfaceAddresses(ipv4: ["192.168.1.23"], ipv6: ["fe80::1", "240e::1f"]),
        "pdp_ip0": InterfaceAddresses(ipv4: ["10.12.0.5"], ipv6: []),
        "utun3": InterfaceAddresses(ipv4: ["172.19.0.1"], ipv6: []),
    ]

    @Test func outgoingSkipsTunnelInPathOrder() {
        #expect(AddressPicker.outgoingInterface(preferredNames: ["utun3", "en0"], addresses: addresses, simulator: false) == "en0")
        #expect(AddressPicker.outgoingInterface(preferredNames: ["pdp_ip0"], addresses: addresses, simulator: false) == "pdp_ip0")
    }

    @Test func outgoingWithoutPathPrefersWiFi() {
        #expect(AddressPicker.outgoingInterface(preferredNames: [], addresses: addresses, simulator: false) == "en0")
        var wifiDown = addresses
        wifiDown["en0"] = InterfaceAddresses(ipv4: [], ipv6: ["fe80::1"])
        #expect(AddressPicker.outgoingInterface(preferredNames: [], addresses: wifiDown, simulator: false) == "pdp_ip0")
        #expect(AddressPicker.outgoingInterface(preferredNames: [], addresses: ["utun3": addresses["utun3"]!], simulator: false) == nil)
        #expect(AddressPicker.outgoingInterface(preferredNames: [], addresses: [:], simulator: false) == nil)
    }

    @Test func outgoingOnSimulatorAcceptsAnyEthernet() {
        let mac = ["en1": InterfaceAddresses(ipv4: ["192.168.31.8"], ipv6: [])]
        #expect(AddressPicker.outgoingInterface(preferredNames: [], addresses: mac, simulator: true) == "en1")
        #expect(AddressPicker.outgoingInterface(preferredNames: [], addresses: mac, simulator: false) == nil)
    }
}

struct ConnectionMathTests {
    private func path(
        satisfied: Bool = true,
        wifi: Bool = false,
        cellular: Bool = false,
        wired: Bool = false,
        kinds: [ConnectionKind] = [],
        expensive: Bool = false,
        constrained: Bool = false
    ) -> PathInfo {
        PathInfo(
            isSatisfied: satisfied,
            usesWiFi: wifi,
            usesCellular: cellular,
            usesWired: wired,
            interfaceKinds: kinds,
            interfaceNames: [],
            isExpensive: expensive,
            isConstrained: constrained
        )
    }

    @Test func kindFollowsPath() {
        #expect(ConnectionMath.kind(from: path(wifi: true)) == .wifi)
        #expect(ConnectionMath.kind(from: path(cellular: true)) == .cellular)
        #expect(ConnectionMath.kind(from: path(wired: true)) == .wired)
        #expect(ConnectionMath.kind(from: path(wifi: true, cellular: true)) == .wifi)
        #expect(ConnectionMath.kind(from: path(satisfied: false, wifi: true)) == .none)
    }

    @Test func tunnelOnlyPathLooksAtUnderlyingInterface() {
        #expect(ConnectionMath.kind(from: path(kinds: [.other, .cellular])) == .cellular)
        #expect(ConnectionMath.kind(from: path(kinds: [.other])) == .other)
        #expect(ConnectionMath.kind(from: path(kinds: [])) == .other)
    }

    @Test func resolveUsesPathFlags() {
        let connection = ConnectionMath.resolve(path: path(cellular: true, expensive: true, constrained: true), outgoingInterface: "en0", simulator: false)
        #expect(connection == .init(kind: .cellular, isExpensive: true, isConstrained: true))
    }

    @Test func resolveWithoutPathInfersFromOutgoingInterface() {
        #expect(ConnectionMath.resolve(path: nil, outgoingInterface: "en0", simulator: false) == .init(kind: .wifi, isExpensive: false, isConstrained: false))
        #expect(ConnectionMath.resolve(path: nil, outgoingInterface: "pdp_ip0", simulator: false) == .init(kind: .cellular, isExpensive: true, isConstrained: false))
        #expect(ConnectionMath.resolve(path: nil, outgoingInterface: nil, simulator: false).kind == .none)
        #expect(ConnectionMath.resolve(path: nil, outgoingInterface: "en2", simulator: true).kind == .wifi)
    }
}

struct RadioTechnologyTests {
    @Test func mapsEveryGeneration() {
        let expected: [String: String] = [
            CTRadioAccessTechnologyNR: "5G",
            CTRadioAccessTechnologyNRNSA: "5G",
            CTRadioAccessTechnologyLTE: "4G",
            CTRadioAccessTechnologyWCDMA: "3G",
            CTRadioAccessTechnologyHSDPA: "3G",
            CTRadioAccessTechnologyHSUPA: "3G",
            CTRadioAccessTechnologyeHRPD: "3G",
            CTRadioAccessTechnologyCDMAEVDORev0: "3G",
            CTRadioAccessTechnologyCDMAEVDORevA: "3G",
            CTRadioAccessTechnologyCDMAEVDORevB: "3G",
            CTRadioAccessTechnologyGPRS: "2G",
            CTRadioAccessTechnologyEdge: "2G",
            CTRadioAccessTechnologyCDMA1x: "2G",
        ]
        for (technology, generation) in expected {
            #expect(RadioTechnologyMap.generation(for: technology) == generation, "\(technology)")
        }
        #expect(RadioTechnologyMap.generation(for: "LTE") == "4G")
        #expect(RadioTechnologyMap.generation(for: "CTRadioAccessTechnologySomethingNew") == nil)
        #expect(RadioTechnologyMap.generation(for: "") == nil)
    }

    @Test func prefersDataService() {
        let technologies = ["0000000100000001": CTRadioAccessTechnologyLTE, "0000000100000002": CTRadioAccessTechnologyNR]
        #expect(RadioTechnologyMap.generation(technologies: technologies, dataService: "0000000100000002") == "5G")
        #expect(RadioTechnologyMap.generation(technologies: technologies, dataService: "0000000100000001") == "4G")
        #expect(RadioTechnologyMap.generation(technologies: technologies, dataService: nil) == "4G")
        #expect(RadioTechnologyMap.generation(technologies: technologies, dataService: "missing") == "4G")
        #expect(RadioTechnologyMap.generation(technologies: [:], dataService: nil) == nil)
    }
}

struct VPNDetectionTests {
    @Test func tunnelKeysMeanVPN() {
        #expect(!VPNDetection.isActive(scopedInterfaceNames: []))
        #expect(!VPNDetection.isActive(scopedInterfaceNames: ["en0", "pdp_ip0"]))
        for name in ["utun4", "tun0", "tap0", "ppp0", "ipsec0", "ipsec4"] {
            #expect(VPNDetection.isActive(scopedInterfaceNames: ["en0", name]), "\(name)")
        }
    }
}

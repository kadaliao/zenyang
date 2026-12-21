import CoreTelephony
import Foundation
import Testing

struct CellularDetailsTests {
    private let sim1 = "0000000100000001"
    private let sim2 = "0000000100000002"

    @Test func fiveGModeMapping() {
        #expect(RadioTechnologyMap.fiveGMode(for: CTRadioAccessTechnologyNR) == .standalone)
        #expect(RadioTechnologyMap.fiveGMode(for: CTRadioAccessTechnologyNRNSA) == .nonStandalone)
        #expect(RadioTechnologyMap.fiveGMode(for: "NR") == .standalone)
        #expect(RadioTechnologyMap.fiveGMode(for: "NRNSA") == .nonStandalone)
        #expect(RadioTechnologyMap.fiveGMode(for: CTRadioAccessTechnologyLTE) == nil)
        #expect(RadioTechnologyMap.fiveGMode(for: "CTRadioAccessTechnologySomethingNew") == nil)
        #expect(RadioTechnologyMap.fiveGMode(for: "") == nil)
    }

    @Test func noServicesMeansNoDetails() {
        #expect(CellularDetails.status(technologies: [:], dataService: sim1) == nil)
        #expect(CellularDetails.status(technologies: [:], dataService: nil) == nil)
    }

    @Test func singleSIM() {
        let status = CellularDetails.status(technologies: [sim1: CTRadioAccessTechnologyNR], dataService: sim1)
        #expect(status == CellularStatus(fiveGMode: .standalone, serviceCount: 1, dataServiceIndex: nil, dataServiceID: sim1))
    }

    @Test func singleSIMWithoutDataServiceUsesTheOnlyService() {
        let status = CellularDetails.status(technologies: [sim1: CTRadioAccessTechnologyLTE], dataService: nil)
        #expect(status == CellularStatus(fiveGMode: nil, serviceCount: 1, dataServiceIndex: nil, dataServiceID: sim1))
    }

    @Test func dualSIMNumbersBySortedServiceIdentifier() {
        let technologies = [sim2: CTRadioAccessTechnologyNRNSA, sim1: CTRadioAccessTechnologyNR]
        #expect(
            CellularDetails.status(technologies: technologies, dataService: sim2)
                == CellularStatus(fiveGMode: .nonStandalone, serviceCount: 2, dataServiceIndex: 2, dataServiceID: sim2)
        )
        #expect(
            CellularDetails.status(technologies: technologies, dataService: sim1)
                == CellularStatus(fiveGMode: .standalone, serviceCount: 2, dataServiceIndex: 1, dataServiceID: sim1)
        )
    }

    @Test func dualSIMWithoutDataServiceHasNoIndex() {
        let technologies = [sim1: CTRadioAccessTechnologyLTE, sim2: CTRadioAccessTechnologyNR]
        let status = CellularDetails.status(technologies: technologies, dataService: nil)
        // 制式和组网方式都按排序后的第一张卡，和「蜂窝 4G」的说法一致。
        #expect(status == CellularStatus(fiveGMode: nil, serviceCount: 2, dataServiceIndex: nil, dataServiceID: nil))
        #expect(RadioTechnologyMap.generation(technologies: technologies, dataService: nil) == "4G")
    }

    @Test func dataServiceNotInListKeepsIdentifierButNoIndex() {
        let technologies = [sim1: CTRadioAccessTechnologyLTE, sim2: CTRadioAccessTechnologyLTE]
        let status = CellularDetails.status(technologies: technologies, dataService: "0000000100000009")
        #expect(status?.dataServiceIndex == nil)
        #expect(status?.dataServiceID == "0000000100000009")
        #expect(status?.serviceCount == 2)
    }

    @Test func unrecognisedDataServiceTechnologyFallsBackLikeGeneration() {
        let technologies = [sim1: "CTRadioAccessTechnologySomethingNew", sim2: CTRadioAccessTechnologyNRNSA]
        let status = CellularDetails.status(technologies: technologies, dataService: sim1)
        #expect(status?.fiveGMode == .nonStandalone)
        #expect(status?.dataServiceIndex == 1)
        #expect(RadioTechnologyMap.generation(technologies: technologies, dataService: sim1) == "5G")
    }

    @Test func modeFollowsTheSameServiceAsGeneration() {
        let cases: [([String: String], String?)] = [
            ([sim1: CTRadioAccessTechnologyNR, sim2: CTRadioAccessTechnologyLTE], sim2),
            ([sim1: CTRadioAccessTechnologyNR, sim2: CTRadioAccessTechnologyLTE], sim1),
            ([sim1: CTRadioAccessTechnologyWCDMA, sim2: CTRadioAccessTechnologyNRNSA], nil),
            ([sim1: CTRadioAccessTechnologyNRNSA], nil),
        ]
        for (technologies, dataService) in cases {
            let generation = RadioTechnologyMap.generation(technologies: technologies, dataService: dataService)
            let mode = CellularDetails.status(technologies: technologies, dataService: dataService)?.fiveGMode
            // 只有 5G 才有组网方式。
            #expect((generation == "5G") == (mode != nil), "\(technologies) \(String(describing: dataService))")
        }
    }
}

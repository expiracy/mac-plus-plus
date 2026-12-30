import Foundation
import Testing
@testable import MacPlusPlus

@Suite struct NetworkLimiterTests {
    private let home = NetworkRouter(address: "192.168.1.1", hardwareAddress: "AA:BB:CC:00:11:22")
    private let cafe = NetworkRouter(address: "192.168.1.1", hardwareAddress: "aa:bb:cc:00:11:33")

    private func config(_ scope: NetworkLimiterConfig.Scope, homeLimit: RateLimit = .init(downloadMbps: 5, uploadMbps: 2)) -> NetworkLimiterConfig {
        NetworkLimiterConfig(isEnabled: true, scope: scope, allNetworks: .init(downloadMbps: 20, uploadMbps: nil),
                             networks: [LimitedNetwork(name: "Home", router: home, limit: homeLimit)])
    }

    // MARK: - Which limit

    @Test func onlyListedNetworksAreLimitedWhenChosen() {
        let config = config(.chosen)
        #expect(config.limit(behind: home) == RateLimit(downloadMbps: 5, uploadMbps: 2))
        #expect(config.limit(behind: cafe) == nil)   // the same address, another router
        #expect(config.limit(behind: nil) == nil)
    }

    @Test func everyNetworkIsLimitedAndAListedOneKeepsItsOwn() {
        var config = config(.all)
        #expect(config.limit(behind: home) == RateLimit(downloadMbps: 5, uploadMbps: 2))
        #expect(config.limit(behind: cafe) == RateLimit(downloadMbps: 20))
        #expect(config.limit(behind: nil) == RateLimit(downloadMbps: 20))
        config.networks[0].isEnabled = false
        #expect(config.limit(behind: home) == RateLimit(downloadMbps: 20))
    }

    @Test func aListedNetworkWithNoLimitIsAnException() {
        #expect(config(.all, homeLimit: .init()).limit(behind: home) == nil)
    }

    @Test func switchedOffLimitsNothing() {
        var config = config(.all)
        config.isEnabled = false
        #expect(config.limit(behind: home) == nil && config.limit(behind: cafe) == nil)
    }

    @Test func speedsOutOfRangeInTheFileAreIgnored() {
        #expect(config(.chosen, homeLimit: .init(downloadMbps: -3, uploadMbps: 1e9)).limit(behind: home) == nil)
        #expect(config(.chosen, homeLimit: .init(downloadMbps: 0, uploadMbps: 1)).limit(behind: home) == RateLimit(uploadMbps: 1))
    }

    @Test func theSettingsSurviveTheirFile() throws {
        let written = config(.all, homeLimit: .init(downloadMbps: 0.5))
        #expect(try JSONDecoder().decode(NetworkLimiterConfig.self, from: JSONEncoder().encode(written)) == written)
    }

    // MARK: - Typing a speed

    @Test func aTypedSpeedIsReadOrRefused() {
        #expect(RateLimit.parse(" 2,5 ") == .some(2.5))
        #expect(RateLimit.parse("") == .some(nil))
        for wrong in ["fast", "0", "-1", "1001", "nan"] { #expect(RateLimit.parse(wrong) == nil) }
    }

    @Test func aDraftSaysWhatIsMissing() {
        #expect(NetworkLimitDraft(adding: nil).missing != nil)
        let draft = NetworkLimitDraft(adding: home)
        #expect(draft.missing == "Give the network a name.")
        draft.name = "Home"
        #expect(draft.missing == "Type a speed.")
        draft.download = "5"
        #expect(draft.missing == nil && draft.limit == RateLimit(downloadMbps: 5))
        draft.upload = "x"
        #expect(draft.missing != nil)
    }

    @Test func aSavedDraftReachesTheFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("network-limiter-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("config.json")
        let service = NetworkLimiterService(url: url)
        let draft = NetworkLimitDraft(adding: home)
        draft.name = " Home "
        draft.download = "5"
        draft.save(to: service)
        let saved = try #require(NetworkLimiterService(url: url).config.networks.first)
        #expect(saved.name == "Home" && saved.router == home && saved.limit == RateLimit(downloadMbps: 5))
        // Edited, it is changed in place rather than listed twice.
        let edit = NetworkLimitDraft(editing: saved)
        edit.upload = "1"
        edit.save(to: service)
        #expect(service.config.networks.map(\.limit) == [RateLimit(downloadMbps: 5, uploadMbps: 1)])
        #expect(service.config.networks.map(\.id) == [saved.id])
    }

    // MARK: - The networks the Mac is on

    @Test func onlyPhysicalConnectionsCountAndTheOneInUseLeads() {
        let networks = NetworkReader.networks(services: [
            ["InterfaceName": "utun4", "Addresses": ["10.0.0.2"]],
            ["InterfaceName": "en0", "ARPResolvedIPAddress": "192.168.1.1", "ARPResolvedHardwareAddress": "aa:bb:cc:00:11:22"],
            ["InterfaceName": "en0", "Addresses": ["fe80::1"]],   // its IPv6 half, with no router
            ["InterfaceName": "en7"],
            ["InterfaceName": "en0 all pipe 1\npass"],
        ], primary: "en7")
        #expect(networks == [ActiveNetwork(interface: "en7"), ActiveNetwork(interface: "en0", router: home)])
    }

    // MARK: - The shaper

    @Test func aPlanHasAPipeForEachWayWithALimit() {
        let plan = ShapingPlan(limits: ["en7": .init(downloadMbps: 0.5), "en0": .init(downloadMbps: 5, uploadMbps: 2)])
        #expect(plan.rules == ["dummynet out quick on en0 all pipe 47100", "dummynet in quick on en0 all pipe 47101",
                               "dummynet in quick on en7 all pipe 47102"])
        #expect(plan.pipes.map(\.kilobits) == [2000, 5000, 500])
        // More connections than there are pipes for: the rest go unlimited rather than into a pipe that isn't there.
        let many = ShapingPlan(limits: Dictionary(uniqueKeysWithValues: (0..<10).map { ("en\($0)", RateLimit(downloadMbps: 1, uploadMbps: 1)) }))
        #expect(many.pipes.map(\.number) == Array(ShapingPlan.pipeNumbers) && many.rules.count == 16)
        #expect(ShapingPlan(limits: [:]).isEmpty && ShapingPlan(limits: ["en0": .init()]).isEmpty)
    }

    @Test func queuesStayWithinWhatTheShaperTakes() {
        #expect(ShapingPlan.Pipe(number: 47100, mbps: 0.1).queueKilobytes == 20)
        #expect(ShapingPlan.Pipe(number: 47100, mbps: 1000).queueKilobytes == 1000)
    }

    @Test func theToolsAnswersAreRead() {
        #expect(NetworkShaper.token(in: "No ALTQ support in kernel\npf enabled\nToken : 1234567890\n") == "1234567890")
        #expect(NetworkShaper.token(in: "pf already enabled\nToken : 1; rm\n") == nil)
        #expect(NetworkShaper.rules(in: "No ALTQ support in kernel\ndummynet out quick on en0 all pipe 47100 \n")
                == ["dummynet out quick on en0 all pipe 47100"])
    }

    // MARK: - Installing

    @Test func pathsAreQuotedForTheShellAndAppleScript() {
        #expect(NetworkLimiterInstaller.quoted("/A b/it's") == #"'/A b/it'\''s'"#)
        #expect(NetworkLimiterInstaller.appleScript(#"echo "a\b""#, prompt: "p")
                == #"do shell script "echo \"a\\b\"" with prompt "p" with administrator privileges"#)
    }

    @Test func macOSIsToldToRunTheHelperOnThisUsersSettings() throws {
        let data = try #require(NetworkLimiterInstaller.plist(settings: URL(fileURLWithPath: "/Users/a b/config.json"), user: 501))
        let plist = try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        #expect(plist["ProgramArguments"] as? [String]
                == [NetworkLimiterInstaller.helperPath, "network-limiter-helper", "/Users/a b/config.json", "501"])
    }
}

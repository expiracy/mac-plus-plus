import Foundation
import Testing
@testable import MacPlusPlus

@Suite struct NetworkLimiterTests {
    private let home = NetworkRouter(address: "192.168.1.1", hardwareAddress: "AA:BB:CC:00:11:22")
    private let cafe = NetworkRouter(address: "192.168.1.1", hardwareAddress: "aa:bb:cc:00:11:33")

    private func rule(_ router: NetworkRouter?, _ down: Double?, _ up: Double? = nil) -> LimitRule {
        LimitRule(name: router == nil ? LimitRule.allNetworks : "Home", router: router,
                  limit: .init(downloadMbps: down, uploadMbps: up))
    }

    // MARK: - Which limit

    @Test func aNetworksRuleLimitsOnlyThatNetwork() {
        let config = NetworkLimiterConfig(isEnabled: true, rules: [rule(home, 5, 2)])
        #expect(config.limit(behind: home) == RateLimit(downloadMbps: 5, uploadMbps: 2))
        #expect(config.limit(behind: cafe) == nil)   // the same address, another router
        #expect(config.limit(behind: nil) == nil)
    }

    @Test func aNetworksOwnRuleBeatsOneForAllHoweverNew() {
        var config = NetworkLimiterConfig(isEnabled: true, rules: [rule(home, 5), rule(nil, 20)])
        #expect(config.limit(behind: home) == RateLimit(downloadMbps: 5))
        #expect(config.limit(behind: cafe) == RateLimit(downloadMbps: 20))
        #expect(config.limit(behind: nil) == RateLimit(downloadMbps: 20))
        config.rules[0].isEnabled = false
        #expect(config.limit(behind: home) == RateLimit(downloadMbps: 20))
    }

    @Test func ofTwoAlikeTheNewestThatIsOnWins() {
        var config = NetworkLimiterConfig(isEnabled: true, rules: [rule(nil, 20), rule(home, 5), rule(home, 1), rule(nil, 30)])
        #expect(config.rule(behind: home) == config.rules[2] && config.rule(behind: cafe) == config.rules[3])
        config.rules[2].isEnabled = false
        config.rules[3].isEnabled = false
        #expect(config.rule(behind: home) == config.rules[1] && config.rule(behind: cafe) == config.rules[0])
    }

    @Test func aNetworksRuleWithNoLimitIsAnException() {
        let config = NetworkLimiterConfig(isEnabled: true, rules: [rule(nil, 20), rule(home, nil)])
        #expect(config.limit(behind: home) == nil && config.limit(behind: cafe) != nil)
    }

    @Test func switchedOffLimitsNothing() {
        let config = NetworkLimiterConfig(isEnabled: false, rules: [rule(nil, 20), rule(home, 5)])
        #expect(config.limit(behind: home) == nil && config.limit(behind: cafe) == nil)
    }

    @Test func speedsOutOfRangeInTheFileAreIgnored() {
        #expect(NetworkLimiterConfig(isEnabled: true, rules: [rule(home, -3, 1e9)]).limit(behind: home) == nil)
        #expect(NetworkLimiterConfig(isEnabled: true, rules: [rule(home, 0, 1)]).limit(behind: home) == RateLimit(uploadMbps: 1))
    }

    @Test func theSettingsSurviveTheirFile() throws {
        let written = NetworkLimiterConfig(isEnabled: true, rules: [rule(home, 0.5), rule(nil, 20)])
        #expect(try JSONDecoder().decode(NetworkLimiterConfig.self, from: JSONEncoder().encode(written)) == written)
    }

    @Test func aFileFromBeforeRulesIsRead() throws {
        func read(scope: String) throws -> NetworkLimiterConfig {
            try JSONDecoder().decode(NetworkLimiterConfig.self, from: Data("""
            {"isEnabled": true, "scope": "\(scope)", "allNetworks": {"downloadMbps": 20}, "networks": [
              {"id": "11111111-1111-1111-1111-111111111111", "name": "Home", "isEnabled": true, "limit": {"downloadMbps": 5},
               "router": {"address": "192.168.1.1", "hardwareAddress": "aa:bb:cc:00:11:22"}}]}
            """.utf8))
        }
        let chosen = try read(scope: "chosen")
        #expect(chosen.rules.map(\.name) == ["Home"] && chosen.limit(behind: home) == RateLimit(downloadMbps: 5))
        let all = try read(scope: "all")
        #expect(all.limit(behind: home) == RateLimit(downloadMbps: 5) && all.limit(behind: cafe) == RateLimit(downloadMbps: 20))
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
        let everywhere = NetworkLimitDraft()   // has its name already
        #expect(everywhere.missing == "Type a speed.")
        everywhere.upload = "5"
        #expect(everywhere.missing == nil)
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
        let saved = try #require(NetworkLimiterService(url: url).config.rules.first)
        #expect(saved.name == "Home" && saved.router == home && saved.limit == RateLimit(downloadMbps: 5))
        // Edited, it is changed in place rather than listed twice.
        let edit = NetworkLimitDraft(editing: saved)
        edit.upload = "1"
        edit.save(to: service)
        #expect(service.config.rules.map(\.limit) == [RateLimit(downloadMbps: 5, uploadMbps: 1)])
        #expect(service.config.rules.map(\.id) == [saved.id])
    }

    @Test func aSecondRuleForANetworkIsAddedBesideTheFirst() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("network-limiter-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let service = NetworkLimiterService(url: folder.appendingPathComponent("config.json"))
        for speed in ["5", "1"] {
            let draft = NetworkLimitDraft(adding: home, wifiName: "BT-1")
            draft.download = speed
            draft.save(to: service)
        }
        #expect(service.config.rules.map(\.limit.downloadMbps) == [5, 1])
    }

    // MARK: - Names

    @Test func aNetworkTakesItsWiFiNameUnlessItsNameWasTyped() {
        var config = NetworkLimiterConfig(isEnabled: true, rules: [rule(home, 5)])
        config.rename(behind: cafe, to: "Cafe")
        #expect(config.rules.map(\.name) == ["Home"])
        config.rename(behind: home, to: "BT-1")
        #expect(config.rules.map(\.name) == ["BT-1"])
        config.rules[0].isNamedByHand = true
        config.rename(behind: home, to: "BT-2")
        #expect(config.rules.map(\.name) == ["BT-1"])
    }

    @Test func aDraftStartsWithTheWiFiNameAndATypedOneIsKept() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("network-limiter-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let service = NetworkLimiterService(url: folder.appendingPathComponent("config.json"))
        let draft = NetworkLimitDraft(adding: home, wifiName: "BT-1")
        #expect(draft.name == "BT-1")
        draft.download = "5"
        draft.save(to: service)
        var saved = try #require(service.config.rules.first)
        #expect(saved.name == "BT-1" && saved.isNamedByHand == false)

        let typed = NetworkLimitDraft(editing: saved, wifiName: "BT-1")
        typed.name = "Home"
        typed.save(to: service)
        saved = try #require(service.config.rules.first)
        #expect(saved.name == "Home" && saved.isNamedByHand == true)

        // Changing only the speed, away from the network, leaves whose name it is alone.
        let speed = NetworkLimitDraft(editing: saved)
        speed.download = "6"
        speed.save(to: service)
        #expect(service.config.rules.first?.isNamedByHand == true)

        // Emptied on the network, it goes back to the Wi-Fi name.
        let emptied = NetworkLimitDraft(editing: saved, wifiName: "BT-1")
        emptied.name = ""
        #expect(emptied.missing == nil)
        emptied.save(to: service)
        #expect(service.config.rules.first?.name == "BT-1" && service.config.rules.first?.isNamedByHand == false)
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

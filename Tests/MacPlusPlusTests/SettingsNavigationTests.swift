import CoreGraphics
import Testing
@testable import MacPlusPlus

@Suite struct SettingsNavigationTests {
    private let items = [
        SettingsSearchItem(page: .general, title: "General", icon: "gearshape", keywords: ["Open at login", "Menu size"]),
        SettingsSearchItem(page: .actions, title: "Actions", icon: "bolt", keywords: ["MacsBored", "Settings file"]),
        SettingsSearchItem(page: .windows, title: "Windows", icon: "rectangle", keywords: ["MacsPane", "Settings file"]),
    ]

    @Test func backAndForwardFollowTheVisits() {
        let router = SettingsRouter()
        #expect(!router.canGoBack && !router.canGoForward)
        router.request(.help)
        router.request(.about)
        router.goBack()
        #expect(router.page == .help)
        router.goBack()
        #expect(router.page == .general && !router.canGoBack)
        router.goForward()
        #expect(router.page == .help && router.canGoForward)
    }

    @Test func aNewVisitDropsWhatWasAhead() {
        let router = SettingsRouter()
        router.request(.help)
        router.goBack()
        router.request(.about)
        #expect(!router.canGoForward)
        router.goBack()
        #expect(router.page == .general)
    }

    @Test func theSamePageAgainIsNotAnotherVisit() {
        let router = SettingsRouter()
        let before = router.requestID
        router.request(.general)
        #expect(!router.canGoBack && router.requestID != before)
    }

    @Test func searchFindsASettingUnderItsPage() {
        let groups = SettingsSearchSupport.groupedMatchingItems(query: " LÓGIN ", items: items)
        #expect(groups.map(\.page.page) == [.general])
        #expect(groups.first?.parentMatches == false)
        #expect(groups.first?.suggestions.map(\.title) == ["Open at login"])
    }

    @Test func searchFindsAToolByEitherName() {
        #expect(SettingsSearchSupport.matchingItems(query: "macspane", items: items).map(\.page) == [.windows])
        #expect(SettingsSearchSupport.matchingItems(query: "windows", items: items).map(\.page) == [.windows])
        #expect(SettingsSearchSupport.groupedMatchingItems(query: "settings file", items: items).map(\.page.page)
                == [.actions, .windows])
    }

    @Test func everyPageIsInTheSidebarOnce() {
        #expect(SettingsDirectory.items.map(\.page) == [.general, .windows, .actions, .network, .help, .about])
        #expect(Set(SettingsDirectory.items.map(\.page)) == Set(SettingsPage.allCases))
    }

    @Test func settingsOpensClearOfThePanelOrClosesIt() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 944)
        let panel = CGRect(x: 1000, y: 300, width: 440, height: 640)
        let beside = SettingsWindowSupport.panelPlacement(preferredFrame: CGRect(x: 370, y: 50, width: 772, height: 838),
                                                          panelFrame: panel, visibleFrame: screen)
        #expect(!beside.closesPanel && !beside.frame.intersects(panel) && screen.contains(beside.frame))
        let crowded = SettingsWindowSupport.panelPlacement(preferredFrame: CGRect(x: 100, y: 50, width: 772, height: 838),
                                                           panelFrame: CGRect(x: 400, y: 300, width: 440, height: 640),
                                                           visibleFrame: CGRect(x: 0, y: 0, width: 1100, height: 944))
        #expect(crowded.closesPanel)
    }

    @Test func aBlankOrUnknownSearchFindsNothing() {
        #expect(SettingsSearchSupport.groupedMatchingItems(query: "  ", items: items).isEmpty)
        #expect(SettingsSearchSupport.groupedMatchingItems(query: "zebra", items: items).isEmpty)
    }

    @Test func theArrowsWrapRoundTheResults() {
        #expect(SettingsSearchSupport.moveSelection(index: 2, delta: 1, count: 3) == 0)
        #expect(SettingsSearchSupport.moveSelection(index: 0, delta: -1, count: 3) == 2)
        #expect(SettingsSearchSupport.moveSelection(index: nil, delta: 1, count: 3) == 0)
        #expect(SettingsSearchSupport.moveSelection(index: 0, delta: 1, count: 0) == nil)
    }
}

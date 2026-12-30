import Testing
@testable import MacPlusPlus

@Suite struct SettingsNavigationTests {
    private let items = [
        SettingsSearchItem(page: "general", title: "General", icon: "gearshape", keywords: ["Open at login", "Menu size"]),
        SettingsSearchItem(page: "macsbored", title: "Actions", icon: "bolt", keywords: ["MacsBored", "Settings file"]),
        SettingsSearchItem(page: "macspane", title: "Windows", icon: "rectangle", keywords: ["MacsPane", "Settings file"]),
    ]

    @Test func backAndForwardFollowTheVisits() {
        let router = SettingsRouter(page: "general")
        #expect(!router.canGoBack && !router.canGoForward)
        router.request("help")
        router.request("about")
        router.goBack()
        #expect(router.page == "help")
        router.goBack()
        #expect(router.page == "general" && !router.canGoBack)
        router.goForward()
        #expect(router.page == "help" && router.canGoForward)
    }

    @Test func aNewVisitDropsWhatWasAhead() {
        let router = SettingsRouter(page: "general")
        router.request("help")
        router.goBack()
        router.request("about")
        #expect(!router.canGoForward)
        router.goBack()
        #expect(router.page == "general")
    }

    @Test func theSamePageAgainIsNotAnotherVisit() {
        let router = SettingsRouter(page: "general")
        let before = router.requestID
        router.request("general")
        #expect(!router.canGoBack && router.requestID != before)
    }

    @Test func searchFindsASettingUnderItsPage() {
        let groups = SettingsSearchSupport.groupedMatchingItems(query: " LÓGIN ", items: items)
        #expect(groups.map(\.page.page) == ["general"])
        #expect(groups.first?.parentMatches == false)
        #expect(groups.first?.suggestions.map(\.title) == ["Open at login"])
    }

    @Test func searchFindsAToolByEitherName() {
        #expect(SettingsSearchSupport.matchingItems(query: "macspane", items: items).map(\.page) == ["macspane"])
        #expect(SettingsSearchSupport.matchingItems(query: "windows", items: items).map(\.page) == ["macspane"])
        #expect(SettingsSearchSupport.groupedMatchingItems(query: "settings file", items: items).map(\.page.page)
                == ["macsbored", "macspane"])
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

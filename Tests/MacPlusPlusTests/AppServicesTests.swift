import CoreGraphics
import Testing
@testable import MacPlusPlus

/// The rules under the app's shared services: opening at login, event taps and permission polling.
@Suite struct AppServicesTests {
    @Test func startupRedoesALostLoginItemButNeverOverridesTheUser() {
        #expect(LaunchAtLoginSupport.startupAction(wanted: true, registration: .off, locationIsUnstable: false) == .register)
        #expect(LaunchAtLoginSupport.startupAction(wanted: true, registration: .off, locationIsUnstable: true) == .none)
        #expect(LaunchAtLoginSupport.startupAction(wanted: true, registration: .needsApproval, locationIsUnstable: false) == .none)
        #expect(LaunchAtLoginSupport.startupAction(wanted: false, registration: .enabled, locationIsUnstable: false) == .adoptEnabled)
        #expect(LaunchAtLoginSupport.startupAction(wanted: false, registration: .off, locationIsUnstable: false) == .none)
    }

    @Test func aTapRunsOnlyWithTheToolThePermissionAndTheScreen() {
        #expect(SessionActivitySupport.tapShouldRun(featureWanted: true, accessibilityGranted: true, sessionIsActive: true))
        #expect(!SessionActivitySupport.tapShouldRun(featureWanted: false, accessibilityGranted: true, sessionIsActive: true))
        #expect(!SessionActivitySupport.tapShouldRun(featureWanted: true, accessibilityGranted: false, sessionIsActive: true))
        #expect(!SessionActivitySupport.tapShouldRun(featureWanted: true, accessibilityGranted: true, sessionIsActive: false))
    }

    @Test func aTapSwitchedOffGoesBackOnOnlyWhileItIsStillHeldAndAllowed() {
        #expect(SessionActivitySupport.disabledTapRecovery(tapHeld: true, tapShouldRun: true) == .rearm)
        #expect(SessionActivitySupport.disabledTapRecovery(tapHeld: true, tapShouldRun: false) == .tearDown)
        #expect(SessionActivitySupport.disabledTapRecovery(tapHeld: false, tapShouldRun: true) == .leaveStopped)
    }

    @Test func anUnreadableSessionCountsAsOnScreen() {
        #expect(SessionActivitySupport.isOnConsole(nil))
        #expect(!SessionActivitySupport.isOnConsole([kCGSessionOnConsoleKey as String: false]))
    }

    @Test func accessibilityIsReadQuicklyWhileItMattersAndRarelyOtherwise() {
        #expect(PermissionPollingSupport.interval(visibleSurfaceCount: 0, accessibilityIsGranted: true) == 60)
        #expect(PermissionPollingSupport.interval(visibleSurfaceCount: 1, accessibilityIsGranted: true) == 2.5)
        #expect(PermissionPollingSupport.interval(visibleSurfaceCount: 0, accessibilityIsGranted: false) == 2.5)
    }

    @Test func aPartialGrantIsAGrant() {
        #expect(AccessibilityScope.resolve(trusted: true) { false } == .partial)
        #expect(AccessibilityScope.resolve(trusted: true) { false }.isGranted)
        #expect(AccessibilityScope.resolve(trusted: true) { nil } == .granted)
        #expect(AccessibilityScope.resolve(trusted: false) { true } == .missing)
    }
}

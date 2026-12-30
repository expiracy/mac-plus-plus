// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Modified for mac++ by James Gray, 2026-12-30: a binding for each of mac++'s tools; installing,
// uninstalling and presets removed.

import AppKit

/// Bridges the pure feature catalog to the live singletons. Every binding is
/// a closure, so merely mentioning a feature never instantiates its service:
/// a service only comes to life when its binding runs. Main thread only, like
/// the services it drives.
@MainActor
final class FeatureRuntime {
    static let shared = FeatureRuntime()

    private var relaunchRequested = false

    private init() {}

    private static let bindings: [AppFeature: @MainActor () -> Void] = [
        .windows: { MacsPaneService.shared.syncWithPreferences() },
        .actions: { MacsBoredService.shared.syncWithPreferences() },
        // Its helper does the limiting by itself; the app only reads how it's getting on.
        .network: { NetworkLimiterService.shared.refresh() },
    ]

    func syncAtLaunch() { sync(AppFeature.allCases) }

    /// Brings each feature in line with its settings, the permission it needs and this login session.
    func sync(_ features: [AppFeature]) {
        for feature in features { Self.bindings[feature]?() }
    }

    /// Relaunches the app in place: a detached helper waits for this process
    /// to be gone and only then reopens it. It waits for the process rather
    /// than for a fixed moment because quitting gives macOS its shortcuts back
    /// first: a reopen that arrives while the app is still here does nothing,
    /// and the restart ends as a plain quit.
    func relaunchApp() {
        relaunchRequested = true
        NSApp.terminate(nil)
    }

    /// Called by the termination delegate. False when the helper could not be started.
    func prepareRelaunchIfRequested() -> Bool {
        guard relaunchRequested else { return true }
        relaunchRequested = false
        let path = Bundle.main.bundlePath
        // Its own session: the reopen fires after we terminate, so the child
        // has to outlive the session it was started from. It gives up if we
        // are somehow still here after twenty seconds, so a quit that never
        // happens cannot reopen the app long afterwards.
        let script = """
            waited=0
            while kill -0 "$1" 2>/dev/null && [ "$waited" -lt 100 ]; do
                sleep 0.2
                waited=$((waited + 1))
            done
            kill -0 "$1" 2>/dev/null || /usr/bin/open "$2"
            """
        let pid = String(ProcessInfo.processInfo.processIdentifier)
        // Nothing is quit until the helper is running: without it, terminating
        // would close the app instead of restarting it.
        return (try? DetachedProcess.spawn("/bin/sh", ["-c", script, "mac-plus-plus-relaunch", pid, path])) != nil
    }
}

import AppKit
import SwiftUI

/// mac++: one menu-bar app holding MacsPane (windows), MacsBored (keys) and Network Limiter, each a tab of one
/// panel. One boot path, shared by `swift run mac-plus-plus` and the bundled app; the app itself is `AppDelegate`.
///
///   macspane path | check [file] | schema    MacsPane's settings file, for scripts and agents.
///   macsbored path | check [file] | schema   MacsBored's settings file, for scripts and agents.
///   --smoke-test             Boot, then quit after ~1.5 s: a launch check.
///   --open-menu [macspane|macsbored|network-limiter]   Open the panel once launched, on that tab.
///   --open-onboarding [macspane|macsbored|network-limiter]   Open onboarding, at that tool's lessons.
///   --open-settings [page]   Open Settings, on that page (general, macspane, macsbored,
///                            network-limiter, help, about).
///   --open-help [macspane|macsbored|network-limiter]   Open the panel on that tool's Help, or Settings on mac++'s.
///   --open-new-shortcut      Open the panel on MacsPane's New Shortcut page.
///   --open-editor macspane | action [keys|mouseButton|appOpens|appInFront|typed|time]   Open MacsPane's
///                            box editor, or the panel on a new action (with that trigger chosen).
///   --snapshot-menu <dir>    Write the panel's pages and their Help as PNGs, then quit.
///   --snapshot-windows <dir> Write Settings' pages and every onboarding step as PNGs, then quit.
///   --export-icon <dir>      Write the app icon's faces and marks layer (for scripts/make_icon.sh).
///   --snapshot-macspane, --snapshot-notch-open   MacsPane's developer renders.
enum MacPlusPlusApp {
    static func run(arguments: [String] = CommandLine.arguments) {
        NetworkLimiterHelper.runIfRequested(arguments)
        if let outcome = configCommand(arguments) {
            FileHandle.standardOutput.write(Data((outcome.output + "\n").utf8))
            exit(outcome.status)
        }
        if MainActor.assumeIsolated({ IconExport.runIfRequested(arguments: arguments)
            || DevMacsPaneSnapshot.runIfRequested(arguments: arguments)
            || DevMacsPaneSnapshot.recordOpenIfRequested(arguments: arguments) }) { return }
        let app = NSApplication.shared
        // `NSApplication.delegate` is weak; `run()` never returns, so this frame keeps it alive.
        let delegate = MainActor.assumeIsolated { AppDelegate() }
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            MainActor.assumeIsolated { delegate.runLaunchFlags(arguments) }
        }
        if arguments.contains("--smoke-test") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                NSLog("mac++: smoke-test OK: launched cleanly, shutting down")
                NSApp.terminate(nil)
            }
        }
        app.run()
    }

    /// The settings files' commands for scripts and agents, answered before the app starts. Nil when
    /// `arguments` are the app's own.
    private static func configCommand(_ arguments: [String]) -> (output: String, status: Int32)? {
        let rest = Array(arguments.dropFirst(2))
        switch arguments.dropFirst().first {
        case "macspane":
            return MacsPaneConfigCommand.run(rest, defaultURL: MacsPaneService.configURL)
                ?? ("usage: macspane path | check [file] | schema", 64)
        case "macsbored":
            guard let outcome = ConfigCommand.run(rest, defaultURL: MacsBoredService.configURL) else {
                return ("usage: macsbored path | check [file] | schema", 64)
            }
            return (outcome.output, outcome.status)
        default:
            return nil
        }
    }
}

extension AppDelegate {
    func runLaunchFlags(_ arguments: [String]) {
        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        func feature(after flag: String) -> AppFeature? { value(after: flag).flatMap(AppFeature.init(rawValue:)) }

        if arguments.contains("--open-menu") { openPanel(on: feature(after: "--open-menu")) }
        if arguments.contains("--open-onboarding") { showOnboarding(at: feature(after: "--open-onboarding")) }
        if arguments.contains("--open-settings") {
            openSettingsWindow(on: value(after: "--open-settings").flatMap(SettingsPage.init(rawValue:)))
        }
        if arguments.contains("--open-help") {
            if let tool = feature(after: "--open-help") {
                openPanel(on: tool, page: MenuPanelPage.help)
            } else {
                openSettingsWindow(on: .help)
            }
        }
        if arguments.contains("--open-new-shortcut") { openPanel(on: .windows, page: NewShortcutModel.page) }
        switch value(after: "--open-editor") {
        case nil: break
        case "macspane": MacsPaneService.shared.newPreset()
        case let kind?:
            openPanel(on: .actions)
            let when = (kind == "action" ? value(after: kind) : kind).flatMap(EntryDraft.When.init(rawValue:))
            MacsBoredService.shared.newEntry(when.map { EntryDraft(whens: [$0]) } ?? EntryDraft())
        }
        if let directory = value(after: "--snapshot-menu") {
            MenuPanelSnapshot.write(into: URL(fileURLWithPath: directory))
            NSApp.terminate(nil)
        }
        if let directory = value(after: "--snapshot-windows") {
            WindowsSnapshot.write(into: URL(fileURLWithPath: directory)) { NSApp.terminate(nil) }
        }
    }
}

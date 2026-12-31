import AppKit
import SwiftUI

/// mac++'s own Help: the menu, Settings, Accessibility and Quit, and the menu's keys.
enum AppHelp {
    static let content = HelpContent(
        name: "mac++",
        tagline: "MacsPane, MacsBored and Network Limiter, behind one icon.",
        logo: { AnyView(MacPlusPlusLogo(size: $0)) },
        mark: { AnyView(MacPlusPlusGlyph(filled: true).frame(width: $0, height: $0).foregroundStyle(.primary)) },
        shape: .init("What mac++ is made of", parts: [
            .init("menubar.rectangle", "The menu",
                  "Click the apple in the menu bar. Each tool has a page of it; switch between them at its top."),
            .init("square.stack", "A tool's page",
                  "The tool's switch, what it's doing now, and its lists: MacsPane's layouts, presets and shortcuts, MacsBored's actions, Network Limiter's rules. The + on a list makes a new one; a row's pencil changes it."),
            .init("gearshape", "Settings and Help",
                  "Settings, at the foot of the menu, opens a window: Accessibility, Open at login and the menu's size, each tool's own settings, and every Help. The ? beside a tool's name opens its Help in the menu."),
        ], footnote: "MacsPane decides where windows go; MacsBored decides what happens when you do something; Network Limiter decides how fast a network may go."),
        topics: [
            .init("hand.raised", "Accessibility",
                  "Moving windows and seeing keys both need it. One grant, in System Settings, covers both."),
            .init("power", "Quit mac++",
                  "Stops MacsPane and MacsBored, which gives macOS every shortcut back first. Network Limiter keeps its limits: switch it off to lift them."),
        ],
        keys: [
            .init("⌘1  ⌘2  ⌘3", "Switch between the tools"),
            .init("⌘,", "Open Settings"),
            .init("esc", "Back a page, or close the menu"),
            .init("⌘Q", "Quit mac++"),
        ],
        footnote: "The apple in the menu bar fills in while MacsBored is passing your shortcuts to an app.")
}

/// What MacsPane's Help page says.
enum MacsPaneHelp {
    static let tagline = "Snap windows into place by dragging them to the notch."

    static func content(revealConfigFile: @escaping () -> Void) -> HelpContent { HelpContent(
        name: "MacsPane",
        tagline: tagline,
        logo: { AnyView(MacsPaneLogo(size: $0)) },
        title: "Windows",
        mark: HelpContent.symbolMark("rectangle.split.2x1"),
        shape: .init("What a move is made of", parts: [
            .init("hand.point.up.left", "How",
                  "What starts it: drag a window by its title bar onto the notch and let go on a box, press a shortcut in any app, or click a preset in the menu."),
            .init("macwindow", "Which windows",
                  "The window you're dragging or working in, or for a preset, a whole set of apps, opening any that are closed."),
            .init("rectangle.split.2x1", "Where",
                  "A box of a layout (a half, a third, a quarter, the whole screen, or one you draw), on the screen the window is on. A preset gives each of its apps a box of its own."),
        ], examples: [
            ["Drag to the notch", "The window", "Left half"],
            ["Press ⌃⌥→", "The window you're in", "Right half"],
            ["Click a preset", "Xcode, Terminal and Safari", "Each to its own box"],
        ], footnote: "After a move, Undo at the notch puts the windows back where they were."),
        topics: [
            .init("square.grid.2x2", "Layouts",
                  "A layout is a screen cut into boxes. The notch offers the ones switched on, in the menu's order. The + saves the windows on screen as one, or draws your own."),
            .init("square.stack.3d.up", "Presets",
                  "A preset is a set of apps and where each one goes. The + saves your desktop as one, or draws one."),
            .init("keyboard", "Shortcuts",
                  "A shortcut is keys and one place: a box of a layout, or a preset. Switch one off to let its keys through to your apps for a while."),
            .init("doc.text", "The settings file",
                  "Presets, layouts and shortcuts are all in one JSON file that MacsPane reloads the moment it changes, so you, a script or an AI agent can edit it. Show the settings file, below, finds it in Finder."),
        ],
        keys: [
            .init("⌃⌥← / ⌃⌥→", "The window in front to the left or right half, once those boxes have the keys onboarding suggests."),
        ],
        footnote: "Check the settings file from Terminal: \"/Applications/mac++.app/Contents/MacOS/mac++\" macspane check",
        links: [.init("Show the settings file", action: revealConfigFile)])
    }
}

/// What MacsBored's Help page says.
enum MacsBoredHelp {
    static let tagline = "When something happens, do a few things: your own keys, clicks and routines, and your Mac's shortcuts sent to a remote computer."

    static func content(revealConfigFile: @escaping () -> Void) -> HelpContent { HelpContent(
        name: "MacsBored",
        tagline: tagline,
        logo: { AnyView(MacsBoredLogo(size: $0)) },
        title: "Actions",
        mark: HelpContent.symbolMark("bolt"),
        shape: .init("What an action is made of", parts: [
            .init("bolt", "Trigger",
                  "What starts it: keys you press, hold, double-tap or press in a row, a mouse button, a few letters you type, an app opening or coming to the front, or a time of day. Give it several and any one starts it."),
            .init("list.number", "Steps",
                  "What it does, in order: press other keys, type text, choose a menu item, open an app, a link or a file, run a Shortcut or a script, move the window or arrange a preset, or wait."),
            .init("mappin.and.ellipse", "Where and when",
                  "Limits on it: only in some apps, or only while something is true, such as the window being full screen, its title holding some text, a display being plugged in, the Mac being on battery, a time of day, or Caps Lock being on. Each can be turned round to “unless”."),
        ], examples: [
            ["Press ⌥Space", "Open Terminal"],
            ["Type ;sig", "Type your signature", "Only in Mail"],
            ["Mail opens", "Arrange the “Email” preset", "When a display is plugged in"],
            ["At 9:00", "Open Calendar, wait 2 seconds, then open Slack"],
        ], footnote: "With nothing under Where and when, an action works everywhere, always. The + on the Actions list makes one."),
        topics: [
            .init("shippingbox", "Packs",
                  "Group actions into packs to switch them on or off together. An action can be in several packs, and runs while any of them is on."),
            .init("arrow.right.to.line", "Sending keys to an app",
                  "One trigger is special: “An app is in front”. Pick Windows App, Citrix Viewer or a virtual machine, and while it's in front, ⌘⇥, Spotlight, ⌃←/→, the screenshot keys and the rest go to it, not your Mac. Switch to any other app and macOS has them back; \(MacsBoredConfig.defaultPauseKeys.displayName) gives them back until you do."),
            .init("doc.text", "The settings file",
                  "Everything is in one JSON file that MacsBored reloads the moment it changes, so you, a script or an AI agent can edit it. Show the settings file, below, finds it in Finder."),
        ],
        keys: [
            .init(MacsBoredConfig.defaultPauseKeys.displayName, "Pause passthrough in the app in front."),
        ],
        footnote: "Check the settings file from Terminal: \"/Applications/mac++.app/Contents/MacOS/mac++\" macsbored check",
        links: [.init("Show the settings file", action: revealConfigFile)])
    }
}

/// What Network Limiter's Help page says.
enum NetworkLimiterHelp {
    static let tagline = "Cap how fast your Mac downloads and uploads, on the networks you choose or on every one."

    static let content = HelpContent(
        name: AppFeature.network.tool,
        tagline: tagline,
        logo: HelpContent.symbolMark(AppFeature.network.symbol),
        title: AppFeature.network.title,
        shape: .init("What a rule is made of", parts: [
            .init("wifi", "Network",
                  "Where it applies: one network, or all of them. A network's own rule wins over one for all networks; if it has two, the one you added last wins."),
            .init("arrow.up.arrow.down", "Speeds",
                  "The fastest it may download and upload, in megabits a second (Mbps). 8 Mbps is 1 MB a second. Leave one empty for no limit that way."),
        ], examples: [
            ["At home", "5 Mbps down, 5 Mbps up"],
            ["On your phone's hotspot", "2 Mbps down, no upload limit"],
        ], footnote: "Only one rule works at a time, marked Active. It goes on when you join the network and comes off when you leave it. For no limits anywhere, use the switch at the top of its page."),
        topics: [
            .init("plus", "Adding a network",
                  "Join it, then click the + beside Rules and choose This network. It's listed under its Wi-Fi name if you allow Location, which macOS asks for before giving an app that name; or type a name of your own. mac++ knows the network again by its router, so the same router on a cable counts as the same network. If you change your router, add the network again."),
            .init("speedometer", "What's limited",
                  "Everything this Mac sends and receives on that network, added together: every app, VPNs, and copies to other devices in the house. Other devices aren't slowed."),
            .init("gearshape.2", "The helper",
                  "Only an administrator may limit traffic, so a small helper does it, installed once with your password. It keeps the limits while mac++ is closed and from the moment your Mac starts. Settings › Network removes it. Do that before deleting mac++."),
        ])
}

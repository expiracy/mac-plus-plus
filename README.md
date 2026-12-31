# mac++

Three menu-bar tools for macOS in one app, behind one icon. mac++ is an unofficial fork of
[Vorssaint](https://github.com/vorssaint/vorssaint-utils): it keeps that app's menu-bar panel, Settings
window and onboarding and none of its features, and runs beside it as an app of its own. It is not
affiliated with or endorsed by Vorssaint.

- **MacsPane** snaps windows: drag a window to the notch, hold it there, and drop it into a layout.
  Presets put a set of apps back where you like them. See [docs/MacsPane.md](docs/MacsPane.md).
- **MacsBored** hands macOS's own shortcuts (⌘⇥, ⌘Space, ⌃←/→, the screenshot keys and the rest) to
  Windows App, Citrix Viewer or a virtual machine while it is in front, and runs your own keyboard
  triggers everywhere else. See [docs/MacsBored.md](docs/MacsBored.md).
- **Network Limiter** holds the Mac's download and upload under a speed you set, on the networks you
  choose or on all of them. See [docs/NetworkLimiter.md](docs/NetworkLimiter.md).

mac++'s mark is an apple with "++" inside. Click it in the menu bar and the dropdown opens on the page
you used last. The tabs along its top move between the tools (⌘1, ⌘2 and ⌘3 do the same).
Each page is that tool's own menu, drawn the same way for all: its name, over one card with what it is
doing now beside its main switch, then its lists, each with a *+* on its title to make a new one. Point at
a row for its pencil and bin. Its other settings are in Settings, under its name. Click a list's title to
fold it; each page remembers what is folded. A page taller than the screen allows scrolls between the tabs
and the foot of the dropdown, which belongs to the whole app:

- **Settings** (⌘,) opens mac++'s Settings, in a window.
- **Quit** (⌘Q) stops MacsPane and MacsBored, which gives macOS every shortcut back first. Network
  Limiter keeps its limits.

Settings has a sidebar with a search field, and Back and Forward (⌘[ and ⌘]):

- **General**: Accessibility (one grant covers the tools that need it), Open at login, and Menu size, which draws
  the whole menu Small, Default, Large or Larger.
- **Windows**, **Actions** and **Network**: each tool's own settings. Its main switch stays on its page of the menu.
- **Help**: how mac++ and each tool work, their keys, and the onboarding and lessons again. The ?
  across from a tool's name, at the top of its page, opens its Help in the menu too.
- **About**: which mac++ this is, and its licenses.

A tool's Help and its editors open in the dropdown itself, over the tool's page, and scroll once they
are taller than the screen allows. A back button and the page's title take the tabs' place; the button
and `esc` go back one page. Settings, the onboarding and MacsPane's box editor open windows of their own.

If mac++ doesn't have Accessibility yet, an orange line above every page says so, with a Grant button.
The apple in the menu bar turns solid while MacsBored is handing macOS's shortcuts to the app in front.

On a first run mac++ opens its onboarding: a welcome, the Accessibility grant, MacsPane's lessons,
MacsBored's lessons, what Network Limiter does, then a last step that opens the menu for you, with Open at login.

MacsPane and MacsBored used to be separate apps. Their settings stay where they were
(`~/Library/Application Support/MacsPane` and `~/Library/Application Support/MacsBored`), so mac++
picks up an existing setup as it is. mac++ has its own bundle identifier (`com.jgray.mac-plus-plus`),
so it needs Accessibility granted once, and the old MacsPane and MacsBored apps should be quit before
it starts, since the two copies would otherwise both act on the same drags and keys.

## Settings files

Each tool keeps its settings in one JSON file meant to be edited by people, scripts and AI agents as
much as through the menu. Ask an agent to "add ⌃⌥W to send the window to the left two thirds" and it
can do it in the file; the running app picks the change up as soon as it's saved.

| | MacsPane | MacsBored |
|---|---|---|
| File | `~/Library/Application Support/MacsPane/config.json` | `~/Library/Application Support/MacsBored/config.json` |
| Schema | `config.schema.json` beside it, linked by `$schema` | the same |
| Check an edit | `mac++ macspane check` | `mac++ macsbored check` |
| What's in it | presets, layouts, shortcuts, the hold time | passthrough apps, triggers, the pause keys, Caps Lock as Hyper |

Both write keys the same way (`ctrl+opt+left`, `hyper+N`, `cmd+space`) and apps by bundle ID. `check`
prints each problem as `file:line: error|warning: …` and exits 1 on an error. A file with a mistake is
never written over: the last good settings keep running and the tool's page names the line. Each tool's
Help has *Show the settings file*, which finds it in Finder. Each tool's doc has the details:
[MacsPane](docs/MacsPane.md#the-settings-file), [MacsBored](docs/MacsBored.md#the-settings-file).
Network Limiter keeps a plain JSON file too, without a schema or `check`:
[its doc](docs/NetworkLimiter.md#the-settings-file) describes it.

## Installing a test build

Requires macOS 14 or later, on Apple silicon or Intel.

1. Open the `mac-plus-plus-<version>-<channel>.dmg` made by `scripts/release.sh` and drag mac++ into
   Applications.
2. Open mac++ from Applications. It has no Dock icon: it lives in the menu bar. On a first run its
   onboarding opens.
3. On onboarding's Permissions step, click **Grant Access** and switch mac++ on in System Settings ›
   Privacy & Security › Accessibility.

Test builds are not signed by Apple, so macOS blocks the first open: click **Done**, then open System
Settings › Privacy & Security and click **Open Anyway** under the message about mac++. You do this once.
The disk image has these steps in *How to open mac++.txt*.

To remove mac++, first remove Network Limiter's helper if you installed it (*Settings › Network ›
Remove*): it would otherwise go on limiting. Then quit mac++ from its menu (which gives macOS back all its
shortcuts), and delete it from Applications along with the tools' Application Support folders
(`MacsPane`, `MacsBored` and `NetworkLimiter`).

## Building

The package builds with the Command Line Tools; the signed `.app` uses Xcode and
[XcodeGen](https://github.com/yonaskolb/XcodeGen). The tests need Xcode's toolchain
(`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`); the scripts set it themselves.

```sh
swift build              # build everything
swift test               # run the test suites
scripts/run.sh           # build a mac++.app bundle and open it
```

After changing the logo, `scripts/make_icon.sh` redraws the app icon files from it.

`swift run mac-plus-plus` also works, but Accessibility is granted per signed app, so a bundle signed
with a stable identity (`MACPLUSPLUS_SIGN_IDENTITY=…  scripts/run.sh`) keeps the grant across rebuilds.

For the Xcode project: `xcodegen generate`, then build the `MacPlusPlus` scheme.

The executable also takes these, for scripts, agents and looking at a change:

| Arguments | What they do |
|---|---|
| `macspane path`, `macspane check [file]`, `macspane schema` | MacsPane's settings file, without starting the app. |
| `macsbored path`, `macsbored check [file]`, `macsbored schema` | MacsBored's settings file, without starting the app. |
| `--smoke-test` | Launch, then quit after 1.5 s. |
| `--open-menu [macspane\|macsbored\|network-limiter]` | Open the dropdown, on that page. |
| `--open-onboarding [macspane\|macsbored\|network-limiter]` | Open onboarding, at that tool's lessons. |
| `--open-settings [general\|macspane\|macsbored\|network-limiter\|help\|about]` | Open Settings, on that page. |
| `--open-help [macspane\|macsbored\|network-limiter]` | Open the dropdown on that tool's Help, or Settings on mac++'s. |
| `--open-new-shortcut` | Open the dropdown on MacsPane's New Shortcut page. |
| `--open-editor macspane` | Open MacsPane's box editor on a new preset. |
| `--open-editor remap\|open\|shortcut\|passthrough` | Open the dropdown on MacsBored's editor, on a new entry of that kind. |
| `--snapshot-menu <dir>` | Write the dropdown's pages, their Help and each tool's own pages, light and dark, as PNGs, then quit. |
| `--snapshot-windows <dir>` | Write Settings' pages and every onboarding step as PNGs, then quit. |
| `--export-icon <dir>` | Write the app icon and menu-bar marks as PNGs (`scripts/make_icon.sh` uses it). |
| `--snapshot-macspane <dir>` | Write MacsPane's other surfaces as PNGs, then quit. |

### Releasing

`scripts/release.sh beta.1` runs the tests, builds for Apple silicon and Intel, signs the app and packs
it in `dist/mac-plus-plus-<version>-beta.1.dmg` with its SHA-256. The version is in `VERSION`; the build
number is the commit count, so every release is newer than the last.

To give it to other people, sign it with a Developer ID (from the Apple Developer Program) and have
Apple notarize it:

```sh
xcrun notarytool store-credentials macplusplus --apple-id <email> --team-id <TEAMID>   # once
MACPLUSPLUS_SIGN_IDENTITY="Developer ID Application: <Name> (<TEAMID>)" \
MACPLUSPLUS_NOTARY_PROFILE=macplusplus scripts/release.sh
```

Every release signed with the same Developer ID keeps the Accessibility permission people already gave.
Without an identity the script makes an ad-hoc test build whose signature asks only for mac++'s bundle
identifier, so testers keep Accessibility across test builds; any other ad-hoc app claiming that
identifier would get it too, so use a Developer ID before a wide release.

## How it's put together

mac++ is laid out as Vorssaint is, one module in the same folders, and runs on the same base: its app
delegate and menu-bar item, its popover panel, its permission watch, its Settings window and its login item,
with Vorssaint's own features taken out and its three tools plugged in as the app's features.

| `Sources/MacPlusPlus/` | What it holds |
|---|---|
| `App/` | `AppDelegate`: the menu-bar icon (`StatusItemController`), the panel's popover, the Settings and onboarding windows, the menus, reopening and quitting. `FeatureRuntime` starts each tool's service and keeps it in line with its settings and permission. `LaunchCommands` answers the flags above. |
| `Core/` | What everything stands on, with no windows of its own: the catalogue of features (`AppFeature`), `Permissions`, the keys of saved settings (`DefaultsKey`), and the reader both settings files share (`JSONDocument`, `KeyText`). |
| `Services/` | What the tools do: `MacsPaneService`, `MacsBoredService` and `NetworkLimiterService` with their settings files, geometry, event tap, window moves and speed limits, each in a folder of its own; and the app's shared ones, such as `LaunchAtLogin` and `SessionActivity`. |
| `UI/` | What shows: the panel (`MenuPanelView`, over what `MenuPanelFocus` says it is on) and each tool's tab (`MacsPaneSection`, `MacsBoredSection`, `NetworkLimiterSection`), Settings, onboarding, Help, the editors, the notch and the permission guide. |
| `Support/` | Pictures for development and the icon export. |

A new tool joins as a case of `AppFeature`, with a service bound in `FeatureRuntime`, a `MenuPageTab` for
its tab, a page in `SettingsDirectory` and an `OnboardingPart` for its lessons.

MacsPane's and MacsBored's full histories are in this repository's history: MacsPane from `expiracy/macs-pane` and
MacsBored from `expiracy/macs-key-board`. So is Vorssaint's, up to the commit mac++ forked from.

### Taking changes from Vorssaint

The merge commit "Fork Vorssaint" added the files mac++ uses exactly as they were, and the commit after
it cut them down, so what mac++ changed is the difference between the two. Files it took later are from the
same Vorssaint commit; [NOTICE.md](NOTICE.md) pairs every file with the one it came from. To see what has changed in
them upstream since:

```sh
git remote add vorssaint https://github.com/vorssaint/vorssaint-utils.git   # once
git fetch --no-tags vorssaint main
git diff 21781eed vorssaint/main -- $(grep -oE 'Sources/Vorssaint/[A-Za-z/]+\.swift' NOTICE.md | sort -u)
```

## License

Copyright (C) 2026 James Gray

mac++ is free software: you can redistribute it and/or modify it under the terms of the GNU Affero
General Public License as published by the Free Software Foundation, either version 3 of the License, or
(at your option) any later version. It comes with no warranty. Anything built from it, including a
modified version you only offer to others over a network, must be released under the same license with
its source. See [LICENSE](LICENSE) for the full text.

The files whose first lines say so are modified from Vorssaint, copyright (C) 2026 Vorssaint, and stay
under its license, the GNU General Public License, version 3 or later
([LICENSES/GPL-3.0-or-later.txt](LICENSES/GPL-3.0-or-later.txt)). Section 13 of both licenses allows the
two to be combined in one app. [NOTICE.md](NOTICE.md) lists them. Vorssaint's license doesn't cover
its name, logo or icon, and mac++ uses none of them as its own.

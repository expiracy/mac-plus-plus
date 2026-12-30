import AppKit

/// MacsPane, mac++'s window manager, and everything its panel tab and Settings page can do: apply,
/// save, rename and delete presets and layouts, choose the drag bar's layouts, switch snapping. The
/// only thing at the notch is the drag: a window dragged to the top opens the snap picker there.
/// Window moves go through `SmartWindowsViewModel` (presets) and the drag controller (snaps).
/// `FeatureRuntime` starts it. Main thread only.
final class MacsPaneService: ObservableObject {
    static let shared = MacsPaneService(store: MacsPaneConfigStore(url: configURL))

    /// The settings file. Without Application Support it runs on defaults rather than not at all
    /// (nothing will persist).
    static var configURL: URL {
        (try? MacsPanePaths.configURL())
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("macspane-config.json")
    }

    /// The last time MacsPane moved your windows, with its Undo, for the notch's Undo activity.
    struct LastAction {
        let title: String
        let symbol: String
        let perform: WindowsUndo?
        /// The preset's layout with its apps, for the notch's Undo activity; nil draws `symbol`.
        var glyph: [SnapGlyphBox]?
        let date = Date()
    }

    @Published private(set) var config: MacsPaneConfig
    @Published private(set) var lastAction: LastAction?
    /// How many windows the notch has snapped since launch, so setup can tell a real drag worked.
    @Published private(set) var windowSnaps = 0
    /// What's wrong with `config.json` as it is on disk.
    @Published private(set) var fileIssues: [MacsPaneConfigFile.Issue]
    /// Watches config.json's folder, so an edit made by hand, a script or an agent applies straight away.
    private var watcher: DispatchSourceFileSystemObject?

    let notch: MacsPaneNotchController
    private let store: MacsPaneConfigStore
    private let recents: RecentWindowsService
    private let smart: SmartWindowsViewModel
    private let shortcuts = GlobalShortcutCenter()
    private let mover = WindowControlService()
    private let editor = BoxEditorController()
    private let undoPrompt = UndoPromptController()
    private var isRunning = false

    init(store: MacsPaneConfigStore) {
        self.store = store
        self.config = store.config
        self.fileIssues = store.issues
        let recents = RecentWindowsService()
        self.recents = recents
        self.notch = MacsPaneNotchController(config: store.config, recents: recents)
        self.smart = SmartWindowsViewModel(recents: recents, arranger: AXWindowArranger(),
                                           screenProvider: { MacsPaneService.pointerScreen })
        smart.onArranged = { [weak self] undo, preset in
            guard let self else { return }
            // The notch has the preset's icons drawn already; resolving them again cost the Undo its start.
            let glyph = self.notch.host.windowSnap.presets.first { $0.id == preset.id }?.boxes
                ?? ResolvedPickerPreset(preset).boxes
            self.record(LastAction(title: "\(preset.name) applied", symbol: "square.grid.2x2",
                                   perform: undo, glyph: glyph))
            if let applied = self.lastAction { self.offerUndo(applied) }
        }
        notch.host.onPresetChosen = { [weak self] id, dragged in self?.applyPreset(id, dragged: dragged) }
        notch.host.onPairingTiled = { [weak self] undo in
            guard let self else { return }
            self.record(LastAction(title: "Windows tiled", symbol: "rectangle.split.2x1", perform: undo))
            if let tiled = self.lastAction { self.offerUndo(tiled) }
        }
        notch.host.onWindowSnapped = { [weak self] in self?.windowSnaps += 1 }
        // A new window drag needs the notch: the Undo activity steps out of its way.
        notch.host.onWindowDragStart = { [weak self] in self?.undoPrompt.close() }
        shortcuts.onPress = { [weak self] action in self?.run(action) }
        store.onChange = { [weak self] config in
            self?.config = config
            self?.fileIssues = store.issues
            self?.notch.apply(config)
            self?.registerShortcuts()
        }
    }

    /// Runs MacsPane: the notch, the shortcuts that are on and the watch on the settings file. Its main
    /// switch, like every other setting, is followed by the parts themselves.
    func syncWithPreferences() {
        guard !isRunning else { return }
        isRunning = true
        undoPrompt.prepare()
        recents.start()
        notch.start()
        registerShortcuts()
        watchFile()
    }

    /// The shortcuts that are on, while MacsPane is: its main switch stops them with the drag.
    private func registerShortcuts() {
        shortcuts.register(config.snap.enabled ? config.activeShortcuts : [])
    }

    /// Stops it, leaving its settings as they are: on the way out.
    func suspend() {
        guard isRunning else { return }
        isRunning = false
        undoPrompt.close()
        watcher?.cancel()
        watcher = nil
        shortcuts.register([])
        notch.stop()
        recents.stop()
    }

    // MARK: - The settings file

    private func watchFile() {
        let descriptor = open(store.url.deletingLastPathComponent().path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .rename],
                                                               queue: .main)
        source.setEventHandler { [weak self] in self?.reloadFromDisk() }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        watcher = source
    }

    /// Takes in an edit made outside the app (`store.onChange` applies the settings).
    func reloadFromDisk() {
        guard store.reload() else { return }
        fileIssues = store.issues
    }

    var fileErrors: [MacsPaneConfigFile.Issue] { fileIssues.filter { !$0.isWarning } }

    func openConfigFile() { NSWorkspace.shared.open(store.url) }

    func revealConfigFile() { NSWorkspace.shared.activateFileViewerSelecting([store.url]) }

    // MARK: - State the menu reads

    var isAuthorized: Bool { notch.isAuthorized }

    // MARK: - Switches

    /// MacsPane's main switch: off, neither the drag to the notch nor its shortcuts do anything.
    func setSnapping(_ on: Bool) {
        store.update { $0.snap.enabled = on }
        if on, !isAuthorized { requestAccess() }
    }

    func requestAccess() { Permissions.shared.requestAccessibility() }

    /// Setup was finished or closed: it is not shown at launch again.
    func completeSetup() { store.update { $0.setupCompleted = true } }

    /// How long a dragged window rests on the notch before the picker opens, in milliseconds.
    func setDwell(_ ms: Int) { store.update { $0.dwellMs = ms } }

    /// Whether drawing a box lands its edges on the fine grid.
    func setDrawGrid(_ on: Bool) { store.update { $0.windows.drawGrid = on } }

    func toggleBar(_ layoutID: String) {
        store.update { $0.windows.toggleInBar(layoutID) }
    }

    /// A layout dragged to another place in the menu's list; the notch follows the same order.
    func moveLayout(from source: Int, to destination: Int) {
        store.update { $0.windows.moveLayout(from: source, to: destination) }
    }

    /// A preset dragged to another place in the menu's list.
    func movePreset(from source: Int, to destination: Int) {
        store.update { $0.movePreset(from: source, to: destination) }
    }

    // MARK: - Presets

    /// `dragged`: the window a notch drop carried to the top, which the preset's Undo sends home.
    func applyPreset(_ id: String, dragged: WindowUndoCapture.DraggedHome? = nil) {
        guard let preset = config.presets.first(where: { $0.id == id }) else { return }
        guard isAuthorized else { requestAccess(); return }
        smart.applyLayout(preset, dragged: dragged)
    }

    func renamePreset(_ id: String, to typed: String) {
        store.update { config in
            guard let index = config.presets.firstIndex(where: { $0.id == id }) else { return }
            config.presets[index].name = WindowDefaultName.resolve(
                typed, word: "Preset", taken: config.presets.filter { $0.id != id }.map(\.name))
        }
    }

    /// Delete a preset (the menu has already asked).
    func deletePreset(_ id: String) {
        store.update { _ = $0.removePreset(id) }
    }

    // MARK: - Layouts

    func renameLayout(_ id: String, to typed: String) {
        store.update { config in
            guard let index = config.windows.layouts.firstIndex(where: { $0.id == id }) else { return }
            config.windows.layouts[index].name = WindowDefaultName.resolve(
                typed, word: "Layout", taken: config.windows.layoutCatalog.filter { $0.id != id }.map(\.name))
        }
    }

    /// A deleted layout leaves the drag bar too; presets made from it keep their own boxes.
    /// Delete a layout, yours or a built-in, out of the notch too (the menu has already asked).
    func deleteLayout(_ id: String) {
        store.update { _ = $0.removeLayout(id) }
    }

    // MARK: - Shortcuts

    /// A shortcut was pressed, in whatever app.
    func run(_ action: ShortcutAction) {
        switch action {
        case .preset(let id): applyPreset(id)
        case let .layoutBox(layoutID, box): moveFocusedWindow(toBox: box, ofLayout: layoutID)
        }
    }

    /// Send the window you are in to a box of a layout, on the screen that window is on. Nothing
    /// happens when no window has the keyboard.
    func moveFocusedWindow(toBox box: Int, ofLayout layoutID: String) {
        guard let layout = config.windows.layoutCatalog.first(where: { $0.id == layoutID }),
              layout.boxes.indices.contains(box) else { return }
        guard isAuthorized else { requestAccess(); return }
        guard let window = mover.focusedWindow(), let frame = mover.axFrame(of: window.element) else { return }
        let appKitFrame = AXCoordinateConverter.flipRect(frame, primaryHeight: WindowControlService.primaryHeight)
        let screens = NSScreen.screens
        let screen = WindowScreenCoverage.displayHoldingMost(of: appKitFrame, displays: screens.map(\.frame))
            .map { screens[$0] } ?? Self.pointerScreen
        guard let screen else { return }
        mover.snap(window.element, to: layout.boxes[box].frame(in: screen.visibleFrame))
    }

    /// Send the window you are in to a part of the screen it is on: another tool's step (MacsBored's
    /// "Move the window"). Nothing happens when no window has the keyboard.
    func moveFocusedWindow(to zone: WindowSnapZone) {
        guard isAuthorized else { requestAccess(); return }
        guard let window = mover.focusedWindow(), let frame = mover.axFrame(of: window.element) else { return }
        let appKitFrame = AXCoordinateConverter.flipRect(frame, primaryHeight: WindowControlService.primaryHeight)
        let screens = NSScreen.screens
        let screen = WindowScreenCoverage.displayHoldingMost(of: appKitFrame, displays: screens.map(\.frame))
            .map { screens[$0] } ?? Self.pointerScreen
        guard let screen else { return }
        mover.snap(window.element, to: zone.frame(in: screen.visibleFrame))
    }

    /// Take a shortcut away (the menu's Shortcuts list has already asked).
    func removeShortcut(for action: ShortcutAction) {
        store.update { $0.setShortcut(nil, for: action) }
    }

    /// Switch a shortcut on or off from the menu, keeping its keys.
    func toggleShortcut(_ action: ShortcutAction) {
        store.update { config in
            let on = config.shortcuts.first { $0.action == action }?.isEnabled ?? false
            config.setShortcutEnabled(!on, for: action)
        }
    }

    /// Open what a shortcut runs in the editor, to change it.
    func editShortcut(_ action: ShortcutAction) {
        switch action {
        case .preset(let id): editPreset(id)
        case .layoutBox(let layoutID, _): editLayout(layoutID)
        }
    }

    /// Setup's switch for one of its suggested shortcuts.
    func setSuggestion(_ suggestion: ShortcutSuggestion, on: Bool) {
        store.update { $0.setSuggestion(suggestion, on: on) }
    }

    /// New keys for what a shortcut runs, taken from whatever had them.
    func setShortcut(_ shortcut: KeyShortcut, for action: ShortcutAction) {
        store.update { $0.setShortcut(shortcut, for: action) }
    }

    /// The editor is recording a shortcut: keys already in use must reach it, not run.
    func setShortcutsSuspended(_ suspended: Bool) { shortcuts.isSuspended = suspended }

    /// What a shortcut does now, for the editor to say it will move: "Halves, box 1" or a preset's
    /// name. Nil when it is free.
    func shortcutOwner(_ shortcut: KeyShortcut) -> (action: ShortcutAction, name: String)? {
        guard let action = config.shortcuts.first(where: { $0.shortcut == shortcut })?.action else { return nil }
        switch action {
        case .preset(let id):
            return config.presets.first { $0.id == id }.map { (action, $0.name) }
        case let .layoutBox(layoutID, box):
            return config.windows.layoutCatalog.first { $0.id == layoutID }.map { (action, "\($0.name), box \(box + 1)") }
        }
    }

    /// Bring back the built-in layouts as they first were, deleted or edited, keeping your edits as
    /// layouts of your own.
    func restoreBuiltInLayouts() {
        store.update { $0.restoreBuiltInLayouts() }
    }

    // MARK: - Drawing presets and layouts

    func newPreset() { edit(WindowBoxDraft(kind: .preset)) }

    func newLayout() { edit(WindowBoxDraft(kind: .layout)) }

    private func edit(_ draft: WindowBoxDraft) { editor.show(draft, app: self) }

    /// The menu row being named in place ("preset-…" or "layout-…"): one just saved from the desktop.
    private(set) var renaming: String?

    /// Save the windows on this screen as a preset straight away, each box bound to its app, under the
    /// next free name, which the menu then offers to change in place. With no windows to save it
    /// opens the editor on an empty preset instead.
    func newPresetFromDesktop() {
        guard let screen = Self.pointerScreen, let desktop = desktopPreset(on: screen) else { newPreset(); return }
        let preset = SnapLayout(name: WindowDefaultName.next("Preset", taken: config.presets.map(\.name)),
                                slots: desktop.slots)
        store.update { $0.presets.append(preset) }
        renaming = "preset-\(preset.id)"
    }

    /// Save a layout with a box where each window on this screen is, offered in the notch, under the
    /// next free name, which the menu then offers to change in place. With no windows it opens the
    /// editor on an empty layout instead.
    func newLayoutFromDesktop() {
        guard let screen = Self.pointerScreen, let desktop = desktopPreset(on: screen) else { newLayout(); return }
        var draft = WindowBoxDraft(kind: .layout)
        draft.replaceBoxes(with: desktop.slots.map(\.region))
        let layout = draft.layout(named: WindowDefaultName.next("Layout",
                                                                taken: config.windows.layoutCatalog.map(\.name)))
        store.update { config in
            config.windows.layouts.append(layout)
            if !config.windows.dragBarLayoutIDs.contains(layout.id) { config.windows.toggleInBar(layout.id) }
        }
        renaming = "layout-\(layout.id)"
    }

    /// The name typed for the row being named in place; nil keeps the name it was saved under.
    func finishRenaming(_ key: String, to typed: String?) {
        guard renaming == key else { return }
        renaming = nil
        guard let typed else { return }
        if key.hasPrefix("preset-") { renamePreset(String(key.dropFirst("preset-".count)), to: typed) }
        if key.hasPrefix("layout-") { renameLayout(String(key.dropFirst("layout-".count)), to: typed) }
    }

    func editPreset(_ id: String) {
        guard let preset = config.presets.first(where: { $0.id == id }) else { return }
        edit(WindowBoxDraft(preset: preset, shortcut: config.shortcut(for: .preset(id: id))))
    }

    /// Open a layout to change, yours or a built-in: a built-in saved from the editor stands in for it.
    func editLayout(_ id: String) {
        guard let layout = config.windows.layoutCatalog.first(where: { $0.id == id }) else { return }
        edit(WindowBoxDraft(layout: layout, boxShortcuts: config.boxShortcuts(ofLayout: id)))
    }

    /// The windows on `screen` as an unsaved preset: each one's box, bound to its app.
    func desktopPreset(on screen: NSScreen) -> SnapLayout? {
        WindowDesktopSnapshot.preset(of: rankedWindows(), named: "", visibleFrame: screen.visibleFrame,
                                     primaryHeight: WindowControlService.primaryHeight, bundleID: bundleID)
    }

    /// Save what the editor drew: a new layout or preset, or the one it was opened on. A layout is
    /// offered in the drag picker or not as `offeredInPicker` says.
    func save(_ draft: WindowBoxDraft, offeredInPicker: Bool = true) {
        guard draft.canSave else { return }
        switch draft.kind {
        case .layout: saveLayout(draft, offeredInPicker: offeredInPicker)
        case .preset: savePreset(draft)
        }
    }

    private func saveLayout(_ draft: WindowBoxDraft, offeredInPicker: Bool) {
        let taken = config.windows.layoutCatalog.filter { $0.id != draft.editingID }.map(\.name)
        let layout = draft.layout(named: WindowDefaultName.resolve(draft.name, word: "Layout", taken: taken))
        store.update { config in
            if let index = config.windows.layouts.firstIndex(where: { $0.id == layout.id }) {
                config.windows.layouts[index] = layout
            } else {
                config.windows.layouts.append(layout)
            }
            if offeredInPicker != config.windows.dragBarLayoutIDs.contains(layout.id) {
                config.windows.toggleInBar(layout.id)
            }
            config.setBoxShortcuts(draft.boxShortcuts, ofLayout: layout.id)
        }
    }

    private func savePreset(_ draft: WindowBoxDraft) {
        let taken = config.presets.filter { $0.id != draft.editingID }.map(\.name)
        let name = WindowDefaultName.resolve(draft.name, word: "Preset", taken: taken)
        store.update { config in
            let id: String
            if let index = config.presets.firstIndex(where: { $0.id == draft.editingID }) {
                config.presets[index].name = name
                config.presets[index].slots = draft.slots
                id = config.presets[index].id
            } else {
                let preset = SnapLayout(name: name, slots: draft.slots)
                config.presets.append(preset)
                id = preset.id
            }
            config.setShortcut(draft.shortcut, for: .preset(id: id))
        }
    }

    // MARK: - Helpers

    /// "This screen" for a menu command: the one under the pointer, which is the one with the menu bar
    /// you just clicked.
    static var pointerScreen: NSScreen? { NSScreen.containing(NSEvent.mouseLocation) ?? NSScreen.main }

    private func rankedWindows() -> [ProcessWindowInfo] {
        let windows = recents.orderedRecentWindows(excludingPid: ProcessInfo.processInfo.processIdentifier)
        smart.visuals.cache(for: windows)
        return windows
    }

    private func bundleID(_ window: ProcessWindowInfo) -> String? {
        smart.visuals.bundleID(for: window.ownerPid)
            ?? NSRunningApplication(processIdentifier: window.ownerPid)?.bundleIdentifier
    }

    /// Run `action`'s Undo if it is still the last move, so an old activity can't undo a newer one.
    /// `done` runs once the windows are back (at once when there is nothing to undo).
    func perform(_ action: LastAction, done: @escaping () -> Void) {
        guard let current = lastAction, current.date == action.date, let perform = current.perform else {
            done()
            return
        }
        perform(done)
    }

    /// Offer a move's Undo at the notch.
    private func offerUndo(_ action: LastAction) {
        undoPrompt.show(title: action.title, symbol: action.symbol, glyph: action.glyph,
                        on: Self.pointerScreen) { [weak self] done in
            guard let self else { return done() }
            self.perform(action, done: done)
        }
    }

    /// Undo runs once: it clears the last move, so a second click can't replay an old arrangement.
    private func record(_ action: LastAction) {
        guard let perform = action.perform else { lastAction = action; return }
        lastAction = LastAction(title: action.title, symbol: action.symbol, perform: { [weak self] done in
            self?.lastAction = nil
            perform(done)
        }, glyph: action.glyph)
    }
}

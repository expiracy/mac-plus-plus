import Foundation

/// Everything MacsPane saves: the drag-to-top snap picker's settings, layouts and presets, in one file
/// of its own (`MacsPanePaths.configURL`).
///
/// Every field decodes `decodeIfPresent ?? default` (CLAUDE.md Config safety): an older or partial
/// file must never decode-fail, because a failed decode would reset every saved preset.
struct MacsPaneConfig: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    /// Dragging a window by its title bar to the top of the screen opens the snap picker in the notch.
    /// On by default: snapping is what MacsPane is for.
    var snap: WindowSnapConfig
    /// The user's own layouts and which layouts the drag-to-top picker offers.
    var windows: WindowsConfig
    /// Saved presets: a layout whose boxes are bound to apps, applied in one click from the menu.
    var presets: [SnapLayout]
    /// How long a dragged window must rest on the notch before the picker opens.
    var dwellMs: Int
    /// The first-time setup window was finished (or skipped). Absent in files written before setup
    /// existed, so those users see it once too.
    var setupCompleted: Bool
    /// Keys pressed anywhere that send the window you are in to a layout's box, or apply a preset.
    var shortcuts: [AssignedShortcut]

    init(schemaVersion: Int = MacsPaneConfig.currentSchemaVersion,
                snap: WindowSnapConfig = WindowSnapConfig(enabled: true),
                windows: WindowsConfig = WindowsConfig(),
                presets: [SnapLayout] = [],
                dwellMs: Int = 1000,
                setupCompleted: Bool = false,
                shortcuts: [AssignedShortcut] = []) {
        self.schemaVersion = schemaVersion
        self.snap = snap
        self.windows = windows
        self.presets = presets
        self.dwellMs = dwellMs
        self.setupCompleted = setupCompleted
        self.shortcuts = shortcuts
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = MacsPaneConfig()
        self.schemaVersion = (try? c.decodeIfPresent(Int.self, forKey: .schemaVersion)) ?? d.schemaVersion
        self.snap = (try? c.decodeIfPresent(WindowSnapConfig.self, forKey: .snap)) ?? d.snap
        self.windows = (try? c.decodeIfPresent(WindowsConfig.self, forKey: .windows)) ?? d.windows
        self.presets = (try? c.decodeIfPresent([LossyDecoded<SnapLayout>].self, forKey: .presets))?
            .compactMap(\.value) ?? d.presets
        self.dwellMs = (try? c.decodeIfPresent(Int.self, forKey: .dwellMs)) ?? d.dwellMs
        self.setupCompleted = (try? c.decodeIfPresent(Bool.self, forKey: .setupCompleted)) ?? d.setupCompleted
        self.shortcuts = (try? c.decodeIfPresent([LossyDecoded<AssignedShortcut>].self, forKey: .shortcuts))?
            .compactMap(\.value) ?? d.shortcuts
    }

    static let `default` = MacsPaneConfig()

    /// The hold times the menu offers for opening the picker, in milliseconds.
    static let dwellChoices = [300, 600, 1000, 1500]

    /// Which of `dwellChoices` the stored hold time is, or is nearest to (a hand-edited file may hold
    /// any value).
    var dwellChoiceIndex: Int {
        Self.dwellChoices.indices.min { abs(Self.dwellChoices[$0] - dwellMs) < abs(Self.dwellChoices[$1] - dwellMs) } ?? 0
    }

    /// Drag a preset to another place in the menu's list.
    mutating func movePreset(from source: Int, to destination: Int) {
        ListOrder.move(from: source, to: destination, in: &presets)
    }

    /// A preset deleted from the menu, with where it was, so Undo can put it back.
    struct RemovedPreset: Equatable, Sendable {
        let preset: SnapLayout
        let index: Int
    }

    /// Delete a preset, and its shortcut; nil when there is none with that id.
    mutating func removePreset(_ id: String) -> RemovedPreset? {
        guard let index = presets.firstIndex(where: { $0.id == id }) else { return nil }
        setShortcut(nil, for: .preset(id: id))
        return RemovedPreset(preset: presets.remove(at: index), index: index)
    }

    mutating func restore(_ removed: RemovedPreset) {
        guard !presets.contains(where: { $0.id == removed.preset.id }) else { return }
        presets.insert(removed.preset, at: min(removed.index, presets.count))
    }

    /// Default-value changes since the file was written, applied on load. Value-keyed, so running it
    /// every launch is harmless.
    func migrated() -> MacsPaneConfig {
        var config = self
        config.windows.adoptFiveLayoutDefault()
        return config
    }
}

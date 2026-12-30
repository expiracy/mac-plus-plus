import CoreGraphics
import Foundation

/// A layout or preset while it is being drawn on screen: its name and its boxes, each with what fills
/// it. One editor draws both, a layout is boxes alone; a preset is the same boxes with an app in each.
///
/// Boxes live in the drawing's own space: top-left unit coordinates of the screen's visible frame (the
/// space `WindowDrawGrid` works in). They become `SnapRegion`s, which are bottom-left, only when saved.
struct WindowBoxDraft: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case layout, preset }

    struct Box: Equatable, Sendable, Identifiable {
        let id: String
        /// Top-left unit rect of the visible screen.
        var rect: CGRect
        /// What fills the box when the preset is applied. Always `.empty` in a layout.
        var binding: SnapBinding
        /// For an app: open it when the preset is applied and it isn't running.
        var launchIfClosed: Bool
        /// The layer the box was drawn into (`WindowBoxLayers`); lower is nearer the front.
        var layer: Int
        /// In a layout: the keys that send the window you are in to this box.
        var shortcut: KeyShortcut?

        init(id: String = UUID().uuidString, rect: CGRect, binding: SnapBinding = .empty,
                    launchIfClosed: Bool = true, layer: Int = 0, shortcut: KeyShortcut? = nil) {
            self.id = id
            self.rect = rect
            self.binding = binding
            self.launchIfClosed = launchIfClosed
            self.layer = layer
            self.shortcut = shortcut
        }
    }

    /// A drag shorter than this either way is a click, not a box.
    static let minimumSide: CGFloat = 0.04

    let kind: Kind
    /// The saved layout or preset this edits; nil for a new one.
    let editingID: String?
    var name: String
    private(set) var boxes: [Box]
    /// The box the pointer last picked, which ⌫ removes.
    var selection: String?
    /// In a preset: the keys that apply it.
    var shortcut: KeyShortcut?

    init(kind: Kind, editingID: String? = nil, name: String = "", boxes: [Box] = []) {
        self.kind = kind
        self.editingID = editingID
        self.name = name
        self.boxes = boxes
    }

    /// A saved layout, ready to change, with its boxes' shortcuts by box index.
    init(layout: WindowLayout, boxShortcuts: [Int: KeyShortcut] = [:]) {
        let layers = layout.layers
        self.init(kind: .layout, editingID: layout.id, name: layout.name,
                  boxes: layout.boxes.enumerated().map { index, region in
                      Box(rect: Self.topLeft(region), layer: layers[index], shortcut: boxShortcuts[index])
                  })
    }

    /// A saved preset, ready to change. Boxes the preset had left out stay out.
    init(preset: SnapLayout, shortcut: KeyShortcut? = nil) {
        let layers = WindowPresetBuilder.layers(of: preset)
        let boxes = preset.slots.indices.filter { !preset.slots[$0].isRemoved }.map { index in
            let slot = preset.slots[index]
            return Box(rect: Self.topLeft(slot.region), binding: slot.binding,
                       launchIfClosed: slot.launchIfClosed, layer: layers[index] ?? 0)
        }
        self.init(kind: .preset, editingID: preset.id, name: preset.name, boxes: boxes)
        self.shortcut = shortcut
    }

    // MARK: - Reading

    var isNew: Bool { editingID == nil }

    /// A layout needs a box; a preset needs a box with something to put in it.
    var canSave: Bool {
        switch kind {
        case .layout: return !boxes.isEmpty
        case .preset: return boxes.contains { $0.binding != .empty }
        }
    }

    var selectedBox: Box? { boxes.first { $0.id == selection } }

    func box(_ id: String) -> Box? { boxes.first { $0.id == id } }

    /// The box under a point, as drawn: the front-most layer wins, then the one drawn last.
    func box(at point: CGPoint) -> Box? {
        boxes.enumerated()
            .filter { $0.element.rect.contains(point) }
            .min { a, b in
                a.element.layer != b.element.layer ? a.element.layer < b.element.layer : a.offset > b.offset
            }?.element
    }

    /// The boxes in the order to draw them: deepest layer first, so the front ones paint over it.
    var paintOrder: [Box] {
        boxes.enumerated()
            .sorted { a, b in a.element.layer != b.element.layer ? a.element.layer > b.element.layer : a.offset < b.offset }
            .map(\.element)
    }

    // MARK: - Drawing

    /// The box a drag from `start` to `end` draws: added in the layer below whatever it covers, and
    /// selected. Nil (and nothing added) when the drag was too short to mean a box.
    @discardableResult
    mutating func draw(from start: CGPoint, to end: CGPoint, grid: Bool) -> Box? {
        let rect = WindowDrawGrid.rect(from: start, to: end, grid: grid)
        guard rect.width >= Self.minimumSide, rect.height >= Self.minimumSide else { return nil }
        let layer = WindowBoxLayers.layerForNewBox(rect, over: boxes.map(\.rect), layers: boxes.map(\.layer))
        let box = Box(rect: rect, binding: .empty, layer: layer)
        boxes.append(box)
        selection = box.id
        return box
    }

    /// Move a box from where the drag picked it up (`start`) by the drag so far.
    mutating func move(_ id: String, from start: CGRect, by delta: CGSize, grid: Bool) {
        update(id) { $0.rect = WindowDrawGrid.moved(start, by: delta, grid: grid) }
    }

    /// Resize a box from where the drag picked it up (`start`) by pulling `edges`.
    mutating func resize(_ id: String, from start: CGRect, edges: WindowDrawGrid.Edges, by delta: CGSize,
                                grid: Bool) {
        update(id) { $0.rect = WindowDrawGrid.resized(start, edges: edges, by: delta, grid: grid) }
    }

    mutating func remove(_ id: String) {
        boxes.removeAll { $0.id == id }
        if selection == id { selection = nil }
    }

    mutating func removeSelected() {
        if let selection { remove(selection) }
    }

    mutating func bind(_ binding: SnapBinding, to id: String) {
        update(id) { $0.binding = binding }
    }

    mutating func setLaunchIfClosed(_ launch: Bool, for id: String) {
        update(id) { $0.launchIfClosed = launch }
    }

    // MARK: - Layers

    /// How many layers there are: one past the deepest box (none for no boxes). Layers between can be
    /// empty: a box keeps the layer it is given.
    var layerCount: Int { (boxes.map(\.layer).max() ?? -1) + 1 }

    /// The deepest layer a box can go to, "Layer 999".
    static let deepestLayer = 998

    /// The layers that have a box on them, front first.
    var layersInUse: [Int] { Array(Set(boxes.map(\.layer))).sorted() }

    /// Whether `id` can go `step` layers back (+1, down to `deepestLayer`) or forward (−1, not past
    /// the front layer).
    func canShiftLayer(_ id: String, by step: Int) -> Bool {
        guard let box = box(id), step != 0 else { return false }
        return step > 0 ? box.layer < Self.deepestLayer : box.layer > 0
    }

    /// Move `id` a layer back (+1) or forward (−1). Nothing else is renumbered.
    mutating func shiftLayer(_ id: String, by step: Int) {
        guard canShiftLayer(id, by: step) else { return }
        update(id) { $0.layer += step > 0 ? 1 : -1 }
    }

    /// Put `id` on `layer` (0 is the front), as typed, kept between the front and `deepestLayer`.
    mutating func setLayer(_ id: String, to layer: Int) {
        update(id) { $0.layer = min(max(0, layer), Self.deepestLayer) }
    }

    /// Start again from other boxes, a built-in layout, the windows on screen, or none. Bindings line up
    /// with `regions`; missing ones are empty.
    mutating func replaceBoxes(with regions: [SnapRegion], bindings: [SnapBinding] = []) {
        let layers = WindowBoxLayers.resolve(regions.map(\.unitRect))
        boxes = regions.enumerated().map { index, region in
            Box(rect: Self.topLeft(region),
                binding: kind == .preset && bindings.indices.contains(index) ? bindings[index] : .empty,
                layer: layers[index] ?? 0)
        }
        selection = nil
    }

    /// Give a box a shortcut, or take its shortcut away (nil). A combo does one thing: another box
    /// that had it loses it.
    mutating func setShortcut(_ shortcut: KeyShortcut?, forBox id: String) {
        if let shortcut {
            for index in boxes.indices where boxes[index].shortcut == shortcut { boxes[index].shortcut = nil }
        }
        update(id) { $0.shortcut = shortcut }
    }

    private mutating func update(_ id: String, _ change: (inout Box) -> Void) {
        guard let index = boxes.firstIndex(where: { $0.id == id }) else { return }
        change(&boxes[index])
    }

    // MARK: - Saving

    /// The boxes as a layout's regions and layers.
    var regions: [SnapRegion] { boxes.map { Self.region($0.rect) } }

    /// A layout with these boxes, keeping the edited layout's id.
    func layout(named name: String) -> WindowLayout {
        WindowLayout(id: editingID ?? UUID().uuidString, name: name, boxes: regions, boxLayers: boxes.map(\.layer))
    }

    /// The boxes' shortcuts by box index, as the layout saves them.
    var boxShortcuts: [Int: KeyShortcut] {
        Dictionary(uniqueKeysWithValues: boxes.enumerated().compactMap { index, box in
            box.shortcut.map { (index, $0) }
        })
    }

    /// The preset's slots, one per box.
    var slots: [SnapLayoutSlot] {
        boxes.map { box in
            SnapLayoutSlot(region: Self.region(box.rect), binding: box.binding,
                           launchIfClosed: box.launchIfClosed, layer: box.layer)
        }
    }

    // MARK: - Spaces

    /// A saved region in the drawing's top-left unit space.
    static func topLeft(_ region: SnapRegion) -> CGRect {
        let r = region.unitRect
        return CGRect(x: r.minX, y: 1 - r.maxY, width: r.width, height: r.height)
    }

    /// A drawn rect as a saved region (bottom-left). Exact, so opening a preset and saving it unchanged
    /// keeps every box where it was.
    static func region(_ rect: CGRect) -> SnapRegion {
        .custom(NormalizedRect(x: rect.minX, y: 1 - rect.maxY, width: rect.width, height: rect.height))
    }
}

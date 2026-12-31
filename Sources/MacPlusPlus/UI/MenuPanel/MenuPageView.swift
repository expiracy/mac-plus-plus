import AppKit
import SwiftUI

/// A tool's page of the dropdown, drawn the same for every tool: its name, with its Help across from it;
/// any warning with its fix; then one card for everything else: what the tool is doing beside its main
/// switch, and under that its lists, each under a title that folds it, their rows faded while the main
/// switch is off. All of it scrolls together, once it is taller than the screen leaves room for. A row
/// of a list that can be reordered is dragged by its picture: the other rows slide aside (VoiceOver finds
/// Move up and Move down among the row's actions). A row ends with its keys and its switch, and before
/// them, under the pointer, its pencil and bin. The dropdown around it adds the switcher, the bubble and
/// the footer shared by every page.
struct MenuPageView: View {
    @ObservedObject var model: MenuPageModel
    /// The tallest the page draws before it scrolls.
    let maxHeight: CGFloat
    @Environment(\.openHelp) private var openHelp
    /// The pack card a dragged row is over: outlined, as where it would go.
    @State private var dropTarget: String?
    @State private var hoveredRow: String?
    @State private var hoveredTrash: String?
    @State private var hoveredEdit: String?
    @State private var hoveredAdd: String?
    @State private var drag: RowDrag?

    init(model: MenuPageModel, maxHeight: CGFloat = .infinity) {
        self.model = model
        self.maxHeight = maxHeight
    }

    /// The row being dragged by its picture: which list, where it started, and how far the pointer has gone.
    private struct RowDrag: Equatable {
        let group: String
        let from: Int
        var height: CGFloat
    }

    enum Metric {
        static let edge: CGFloat = 12
        static let row: CGFloat = CardStyle.rowHeight
        /// Between a pack's card and the cards around it.
        static let gap: CGFloat = CardStyle.rowGap
        static let rowCorner: CGFloat = CardStyle.rowCorner
        static let corner: CGFloat = CardStyle.corner
        static let tile: CGFloat = 24
        /// Where a row's choices bubble puts its nub: over the row's icon, which sits 10 pt in from the
        /// row and the bubble 4 pt.
        static let submenuNubX: CGFloat = 10 + tile / 2 + 1 - 4
        static let submenuWidth: CGFloat = 230
    }

    var body: some View {
        let content = model.content
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    title
                    if !content.live.isEmpty || model.brand.emptyLive != nil { liveCard(content.live) }
                    ForEach(content.warnings) { warningCard($0) }
                    pageCard(content)
                }
                .padding(.horizontal, Metric.edge)
                .overlayScroller()
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            // A row just added to be named may be out of view: bring it in.
            .onChange(of: content.renaming, initial: true) { _, id in
                guard let id else { return }
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id) }
            }
        }
        .overlayPreferenceValue(SubmenuAnchorKey.self) { anchors in
            submenuLayer(anchors)
        }
        .padding(.vertical, Metric.edge)
    }

    // MARK: - A row's choices

    /// The open row's choices in a small bubble of the dropdown's own kind, its nub pointing up at the
    /// row's icon. A click anywhere else in the dropdown closes it.
    @ViewBuilder private func submenuLayer(_ anchors: [String: Anchor<CGRect>]) -> some View {
        GeometryReader { proxy in
            if let id = model.openSubmenu, let anchor = anchors[id],
               let entry = model.content.groups.flatMap({ $0.actions + [$0.add].compactMap { $0 } })
                   .first(where: { $0.id == id }) {
                let row = proxy[anchor]
                // From a row, the bubble lines up with its icon; from a + at a title's end, it keeps
                // inside the page, its nub pointing at the +.
                let x = min(row.minX + 4, proxy.size.width - Metric.submenuWidth - 4)
                let nubX = row.width > 60 ? Metric.submenuNubX : row.midX - x
                // Under the row, unless that would run past the foot of the page (into the dropdown's
                // footer, or off it): then over the row, its nub pointing down at it.
                let height = submenuHeight(entry)
                let up = row.maxY - 6 + height > proxy.size.height && row.minY + 6 - height >= 0
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { withAnimation(.easeOut(duration: 0.12)) { model.openSubmenu = nil } }
                    submenuBubble(entry, up: up, nubX: nubX)
                        .offset(x: x, y: up ? row.minY + 6 - height : row.maxY - 6)
                        .transition(.scale(scale: 0.85, anchor: up ? .bottomLeading : .topLeading).combined(with: .opacity))
                }
            }
        }
    }

    /// What an open row stands for, under it on its card: each section's heading and its chips.
    private func peekDetails(_ entry: MenuEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(entry.peek.enumerated()), id: \.offset) { _, section in
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel(section.title)
                    PeekChips(spacing: 4) {
                        ForEach(Array(section.items.enumerated()), id: \.offset) { index, item in
                            Text(section.numbered ? "\(index + 1)  \(item)" : item)
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                                .foregroundStyle(section.numbered ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary))
                                .padding(.horizontal, 7)
                                .frame(height: 22)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(section.numbered ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.07)))
                        }
                    }
                }
            }
        }
        .padding(.leading, entry.hasIcon ? PanelRowMetrics.separatorInset : PanelRowMetrics.horizontalInset)
        .padding([.trailing, .bottom], PanelRowMetrics.horizontalInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// The bubble's height: its rows, its padding and its nub.
    private func submenuHeight(_ entry: MenuEntry) -> CGFloat {
        CGFloat(entry.submenu.count) * (Metric.row - 4) + 12 + SpeechBubbleShape.standardNub.height
    }

    private func submenuBubble(_ entry: MenuEntry, up: Bool, nubX: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(entry.submenu.enumerated()), id: \.element.id) { index, item in
                Button { model.run(item) } label: {
                    HStack(spacing: PanelRowMetrics.iconSpacing) {
                        PanelRowIcon(item.symbol ?? "circle")
                        Text(item.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .frame(height: Metric.row - 4)
                    .background(PanelRowHighlight(isVisible: hoveredRow == item.id))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hover(item, $0) }
                .panelRowSeparator(first: index == 0, leading: 8 + PanelRowMetrics.iconWidth + PanelRowMetrics.iconSpacing)
            }
        }
        .padding(6)
        .padding(up ? .bottom : .top, SpeechBubbleShape.standardNub.height)
        .frame(width: Metric.submenuWidth)
        .background(SpeechBubbleShape(nubX: nubX, corner: Metric.corner, pointsDown: up)
            .fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(SpeechBubbleShape(nubX: nubX, corner: Metric.corner, pointsDown: up)
            .stroke(PanelSurface.outline, lineWidth: 1))
        .compositingGroup()
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(entry.title)
    }

    // MARK: - Bands

    private var name: String { model.brand.feature ?? model.brand.name }

    /// The tool's name, its Help across from it.
    private var title: some View {
        HStack {
            SectionLabel(name)
            Spacer()
            if let openHelp { HelpButton(subject: model.brand.name, action: openHelp) }
        }
    }

    /// The page's one card: what the tool is doing and its main switch, then its lists, a hairline over each.
    private func pageCard(_ content: MenuPageContent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let primary = content.primary, let isOn = primary.switchedOn {
                HStack {
                    Text(content.liveFact ?? primary.title)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Toggle(name, isOn: Binding(get: { isOn }, set: { _ in model.run(primary) }))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .help(isOn ? "Turn \(name) off" : "Turn \(name) on")
                }
                .padding(10)
            }
            ForEach(content.groups) { groupSection($0, stopped: content.primary?.switchedOn == false) }
        }
        .panelCard(padded: false)
    }

    /// What a section's title counts: how many of its switches are on, out of how many ("4/7"), or
    /// how many rows it has when they have no switches.
    private func tally(_ entries: [MenuEntry]) -> String? {
        var counted = Set<String>()
        let entries = entries.flatMap { $0.pack?.rows ?? [$0] }   // a pack counts what it holds,
            .filter { counted.insert($0.countsAs ?? $0.id).inserted }   // and a row in two packs once
        guard !entries.isEmpty else { return nil }
        let switches = entries.compactMap(\.switchedOn)
        return switches.isEmpty ? "\(entries.count)" : "\(switches.filter { $0 }.count)/\(switches.count)"
    }

    /// What is happening now: its icon (an app's own, when it is about an app), what and one fact,
    /// and the one button, drawn in the accent when it is the point of the line.
    private func liveCard(_ live: [MenuEntry]) -> some View {
        TitledCard(model.brand.liveTitle) {
            if live.isEmpty, let empty = model.brand.emptyLive {
                Text(empty).font(.system(size: 11)).foregroundStyle(.secondary)
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(live) { entry in
                if case let .live(fact, actionTitle, accent) = entry.kind {
                    HStack(spacing: PanelRowMetrics.iconSpacing) {
                        if case let .appIcon(image) = entry.leading {
                            Image(nsImage: image).resizable().interpolation(.high).frame(width: 26, height: 26)
                        } else {
                            PanelRowIcon(entry.symbol ?? "clock", tint: accent ? .accentColor : .secondary)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(entry.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            if !fact.isEmpty {
                                Text(fact).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        Spacer(minLength: 6)
                        if let actionTitle {
                            Button(actionTitle) { model.run(entry) }
                                .buttonStyle(.borderedProminent)
                                .tint(accent ? .accentColor : .gray)
                                .controlSize(.small)
                        }
                    }
                    .padding(10)
                    .contentShape(Rectangle())
                    .onTapGesture { model.open(entry) }
                }
            }
        }
    }

    /// A feature that can't run yet: the reason, and the one click that fixes it.
    private func warningCard(_ entry: MenuEntry) -> some View {
        var button: String?
        if case let .warning(actionTitle) = entry.kind { button = actionTitle }
        return PanelAttentionRow(title: entry.title, caption: nil, buttonTitle: button) { model.run(entry) }
    }

    /// A titled list of the page's card: a hairline, its title, then its rows, or its empty line, and the
    /// commands that always show at its foot. An empty list starts folded. While the tool is `stopped`,
    /// rows with switches fade; a list of things to click works all the same.
    private func groupSection(_ group: MenuGroup, stopped: Bool) -> some View {
        let folded = model.isFolded(group.title, isEmpty: group.rows.isEmpty)
        let faded = stopped && group.rows.contains { $0.switchedOn != nil }
        return VStack(alignment: .leading, spacing: 0) {
            Divider().padding(.horizontal, PanelRowMetrics.horizontalInset)
            groupTitle(group, folded: folded)
            if !folded {
                VStack(alignment: .leading, spacing: 0) {
                    if group.rows.isEmpty, let empty = group.empty {
                        Text(empty)
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, PanelRowMetrics.horizontalInset).padding(.bottom, 6)
                    } else {
                        rows(group.rows, in: group)
                    }
                    if !group.actions.isEmpty { rows(group.actions) }
                }
                .padding(.bottom, 4)
                .opacity(faded ? 0.55 : 1)
            }
        }
        .dropDestination(for: String.self) { items, _ in
            guard let dropOut = group.dropOut else { return false }
            items.forEach(dropOut)
            return true
        }
    }

    /// A list's title: a click folds the list to it, or opens it again. At its end, how many rows are on,
    /// and the + that makes a new one.
    private func groupTitle(_ group: MenuGroup, folded: Bool) -> some View {
        HStack(spacing: 4) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { model.toggleCollapsed(group.title, isEmpty: group.rows.isEmpty) }
            } label: {
                HStack(spacing: 7) {
                    FoldChevron(folded: folded).frame(width: 12)
                    Text(group.title).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(folded ? "Show \(group.title)" : "Hide \(group.title)")
            .accessibilityLabel(group.title)
            .accessibilityValue(folded ? "Collapsed" : "Expanded")
            if let tally = tally(group.rows) {
                Text(tally)
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(tally.hasPrefix("0") ? Color.secondary : Color.accentColor)
                    .accessibilityLabel(tally.contains("/") ? "\(tally.replacingOccurrences(of: "/", with: " of ")) on" : "\(tally) items")
            }
            if let add = group.add { addButton(add, to: group, folded: folded) }
        }
        .padding(.leading, PanelRowMetrics.horizontalInset)
        // The + lines up with the switches under it.
        .padding(.trailing, group.add == nil ? PanelRowMetrics.horizontalInset : 5)
        .frame(height: 34)
    }

    // MARK: - Cards and rows

    /// What `rows` draws together: a run of plain rows, or a pack.
    private struct RowBlock: Identifiable {
        /// A row and its place in the whole list.
        struct Row: Identifiable {
            let index: Int
            let entry: MenuEntry
            var id: String { entry.id }
        }

        var rows: [Row]
        var id: String { rows[0].id }
    }

    private func blocks(_ entries: [MenuEntry]) -> [RowBlock] {
        entries.enumerated().reduce(into: []) { blocks, item in
            if item.element.pack == nil, let last = blocks.last, last.rows[0].entry.pack == nil {
                blocks[blocks.count - 1].rows.append(.init(index: item.offset, entry: item.element))
            } else {
                blocks.append(RowBlock(rows: [.init(index: item.offset, entry: item.element)]))
            }
        }
    }

    /// A list's rows, straight on the card they are in; a pack is a card of its own. In a list that can
    /// be reordered (`group.move`), a row is dragged by its picture: it lifts, and the others slide aside.
    private func rows(_ entries: [MenuEntry], in group: MenuGroup? = nil) -> some View {
        let movable = group?.move != nil && entries.count > 1 ? group : nil
        let dragging = movable != nil && drag?.group == movable?.id
        return VStack(spacing: Metric.gap) {
            ForEach(blocks(entries)) { block in
                if let pack = block.rows[0].entry.pack {
                    packCard(block.rows[0].entry, pack)
                        .padding(.horizontal, 8).padding(.bottom, 4)
                        .id(block.id)
                } else {
                    VStack(spacing: 0) {
                        ForEach(block.rows) { item in
                            groupedRow(item.entry, at: item.index, count: entries.count, movable: movable,
                                       dragging: dragging)
                        }
                    }
                }
            }
        }
    }

    /// One row, and what it stands for under it while it is open.
    private func groupedRow(_ entry: MenuEntry, at index: Int, count: Int, movable: MenuGroup?, dragging: Bool) -> some View {
        let lifted = dragging && drag?.from == index
        let open = model.peeking == entry.id
        return VStack(spacing: 0) {
            row(entry, handle: movable.map { RowHandle(group: $0, index: index, count: count) })
            if open { peekDetails(entry) }
        }
        .background(PanelRowHighlight(isVisible: open || hoveredRow == entry.id && !lifted))
        .modifier(LiftedRow(lifted: lifted))
        .id(entry.id)
        .modifier(PackDraggable(id: entry.dragID, title: entry.title))
        .offset(y: rowOffset(index, count: count, dragging: dragging))
        .animation(lifted ? nil : .easeOut(duration: 0.15),
                   value: rowOffset(index, count: count, dragging: dragging))
        .zIndex(lifted ? 1 : 0)
    }

    private func foldPack(_ entry: MenuEntry) {
        withAnimation(.easeOut(duration: 0.15)) { model.toggleCollapsed(entry.id, isEmpty: false) }
    }

    /// A pack: a card holding its rows, under a line with its chevron, picture, name and what it works
    /// in, its pencil and bin, how many of its rows are on, and its switch. A click on the line folds it
    /// to that line, as a list's title does. Switched off, its rows fade: none of them runs.
    private func packCard(_ entry: MenuEntry, _ pack: MenuPack) -> some View {
        let isOn = entry.switchedOn ?? true
        let folded = model.isFolded(entry.id, isEmpty: false)
        let shape = RoundedRectangle(cornerRadius: Metric.rowCorner + 2, style: .continuous)
        return VStack(spacing: Metric.gap) {
            HStack(spacing: 8) {
                if renaming(entry) {
                    FoldChevron(folded: folded)
                    icon(entry, tint: .accentColor)
                    MenuNameField(model: model, title: entry.title)
                } else {
                    // The chevron, picture and name fold it, as a section's title does.
                    Button { foldPack(entry) } label: {
                        HStack(spacing: 8) {
                            FoldChevron(folded: folded)
                            icon(entry, tint: .accentColor)
                            Text(entry.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            if let detail = pack.detail {
                                Text(detail).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(folded ? "Show what's in \(entry.title)" : "Fold \(entry.title)")
                    .accessibilityLabel("Pack \(entry.title)")
                    .accessibilityValue(folded ? "Collapsed" : "Expanded")
                }
                Spacer(minLength: 4)
                rowEnd(entry, dim: !isOn)
                if let tally = tally(pack.rows), tally.contains("/") {
                    Text(tally)
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(Color.accentColor)
                        .accessibilityLabel("\(tally.replacingOccurrences(of: "/", with: " of ")) on")
                }
                switchControl(entry, isOn: isOn)
            }
            .padding(.horizontal, 6)
            .frame(height: Metric.row - 6)
            .contentShape(Rectangle())
            .onTapGesture { if !renaming(entry) { foldPack(entry) } }
            .onHover { hover(entry, $0) }
            if !folded {
                if pack.rows.isEmpty {
                    Text(pack.empty)
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 6).padding(.bottom, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    // Type-erased: rows draw packs, which draw rows.
                    AnyView(rows(pack.rows)).opacity(isOn ? 1 : 0.55)
                }
            }
        }
        .padding(6)
        .background(shape.fill(CardStyle.fill))
        .overlay(shape.strokeBorder(dropTarget == entry.id ? Color.accentColor : CardStyle.stroke,
                                    lineWidth: dropTarget == entry.id ? 2 : 1))
        .dropDestination(for: String.self) { items, _ in
            guard let drop = pack.drop else { return false }
            items.forEach(drop)
            return true
        } isTargeted: { over in
            dropTarget = over ? entry.id : (dropTarget == entry.id ? nil : dropTarget)
        }
    }

    /// Where a dragged row would land: the pointer's travel in whole rows, kept inside the list.
    private func target(_ drag: RowDrag, count: Int) -> Int {
        min(max(drag.from + Int((drag.height / Metric.row).rounded()), 0), count - 1)
    }

    /// The dragged row follows the pointer; the rows between its start and where it would land slide
    /// one row the other way to make room.
    private func rowOffset(_ index: Int, count: Int, dragging: Bool) -> CGFloat {
        guard dragging, let drag else { return 0 }
        let to = target(drag, count: count)
        if index == drag.from {
            return min(max(drag.height, -CGFloat(drag.from) * Metric.row), CGFloat(count - 1 - drag.from) * Metric.row)
        }
        if drag.from < to, index > drag.from, index <= to { return -Metric.row }
        if to < drag.from, index >= to, index < drag.from { return Metric.row }
        return 0
    }

    /// Moving a row one place up or down, for VoiceOver (the pointer drags the row's picture).
    private func moves(_ handle: RowHandle?) -> RowMoves? {
        guard let handle else { return nil }
        let (group, index, count) = (handle.group, handle.index, handle.count)
        return RowMoves(up: index > 0 ? { model.move(group, from: index, to: index - 1) } : nil,
                        down: index < count - 1 ? { model.move(group, from: index, to: index + 1) } : nil)
    }

    /// A row's picture, which drags the row when its list can be reordered: an open hand under the
    /// pointer, a closed one while dragging. A click (no drag) runs `tap`, as clicking the row would.
    @ViewBuilder
    private func picture(_ entry: MenuEntry, tint: Color, handle: RowHandle?, tap: (() -> Void)? = nil) -> some View {
        if let handle {
            icon(entry, tint: tint)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
                }
                .onTapGesture { tap?() }
                .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .onChanged { value in
                        if drag == nil {
                            NSCursor.closedHand.push()
                            model.closePeek()   // rows are dragged a row's height at a time
                        }
                        drag = RowDrag(group: handle.group.id, from: handle.index, height: value.translation.height)
                    }
                    .onEnded { _ in
                        guard let current = drag else { return }
                        NSCursor.pop()
                        let to = target(current, count: handle.count)
                        withAnimation(.easeOut(duration: 0.15)) {
                            drag = nil
                            if to != current.from { model.move(handle.group, from: current.from, to: to) }
                        }
                    })
                .help("Drag to reorder")
                .accessibilityHidden(true)
        } else {
            icon(entry, tint: tint)
        }
    }

    /// The end of a row, before its switch: its pencil and bin, which show under the pointer, then its keys.
    private func rowEnd(_ entry: MenuEntry, dim: Bool) -> some View {
        HStack(spacing: 4) {
            HStack(spacing: 0) {
                if let secondary = entry.secondary {
                    secondaryButton(entry, secondary, hovered: hoveredEdit == entry.id)
                }
                if entry.trash != nil { trashButton(entry) }
            }
            if let trailing = entry.trailing {
                if entry.peek.isEmpty {
                    Text(trailing)
                        .foregroundStyle(dim ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
                        .lineLimit(1)
                        .fixedSize()
                        .panelShortcutHint()
                        .accessibilityLabel(entry.trailingLabel.map { "\($0) \(trailing)" } ?? trailing)
                } else {
                    peekButton(entry, trailing, dim: dim)
                }
            }
        }
    }

    /// A row's pencil or bin at rest: clear until the pointer is on the row, yet still there for VoiceOver.
    private func quiet(_ entry: MenuEntry) -> AnyShapeStyle {
        hoveredRow == entry.id ? AnyShapeStyle(.secondary) : AnyShapeStyle(.clear)
    }

    @ViewBuilder private func row(_ entry: MenuEntry, handle: RowHandle? = nil) -> some View {
        switch entry.kind {
        case .section:
            Text(entry.title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        case let .toggle(isOn, disabled, _):
            HStack(spacing: PanelRowMetrics.iconSpacing) {
                picture(entry, tint: isOn ? .accentColor : .secondary, handle: handle)
                if renaming(entry) {
                    MenuNameField(model: model, title: entry.title)
                } else {
                    Text(entry.title).font(.system(size: 12, weight: .semibold)).lineLimit(1).truncationMode(.tail)
                        .modifier(RowActions(moves: moves(handle)))
                    if entry.isActive { activeBadge }
                    Spacer(minLength: 4)
                    rowEnd(entry, dim: !isOn)
                }
                switchControl(entry, isOn: isOn)
            }
            .padding(.horizontal, 10)
            .frame(height: Metric.row)
            .contentShape(Rectangle())
            // A row that peeks opens in place wherever it's clicked (its buttons and switch keep
            // their own clicks).
            .onTapGesture {
                guard !entry.peek.isEmpty, !renaming(entry) else { return }
                withAnimation(.easeOut(duration: 0.15)) { model.togglePeek(entry) }
            }
            .onHover { hover(entry, $0) }
            .disabled(disabled)
        case let .command(danger):
            commandRow(entry, danger: danger, handle: handle)
        case .live, .warning:
            EmptyView()
        }
    }

    /// Beside the name of the row in force now.
    private var activeBadge: some View {
        HStack(spacing: 4) {
            Circle().frame(width: 5, height: 5)
            Text("Active")
        }
        .font(.system(size: 10, weight: .semibold))
        .foregroundStyle(.green)
        .padding(.horizontal, 6)
        .frame(height: 17)
        .background(Capsule().fill(Color.green.opacity(0.15)))
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    /// A row you click: the whole line is the target and lights under the pointer. A command that adds
    /// something ("New preset…", a plus or a symbol badged with one) is drawn in the accent, like the
    /// app's other primary actions. Its keys, then its pencil and bin, sit at the end.
    /// The row just added and being named shows its name field in place of the title and buttons.
    private func commandRow(_ entry: MenuEntry, danger: Bool, handle: RowHandle?) -> some View {
        let adds = (entry.symbol == "plus" || entry.symbol?.hasSuffix(".badge.plus") == true) && entry.leadsWithSymbol
        let tint: Color = danger ? .red : .accentColor
        if renaming(entry) {
            return AnyView(HStack(spacing: PanelRowMetrics.iconSpacing) {
                picture(entry, tint: tint, handle: handle)
                MenuNameField(model: model, title: entry.title)
            }
            .padding(.horizontal, 10)
            .frame(height: Metric.row))
        }
        // A row that drags keeps its picture out of the button, so a drag never clicks it.
        let label = HStack(spacing: PanelRowMetrics.iconSpacing) {
            if handle == nil { icon(entry, tint: tint) }
            Text(entry.title).font(.system(size: 12, weight: .semibold)).lineLimit(1).truncationMode(.tail)
                .foregroundStyle(danger ? AnyShapeStyle(.red) : adds ? AnyShapeStyle(Color.accentColor)
                                 : AnyShapeStyle(.primary))
            Spacer(minLength: 4)
        }
        .padding(.leading, handle == nil ? 10 : 0)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        return AnyView(HStack(spacing: 0) {
            if handle != nil {
                picture(entry, tint: tint, handle: handle) { model.run(entry) }
                    .padding(.leading, 10).padding(.trailing, PanelRowMetrics.iconSpacing)
            }
            if entry.submenu.isEmpty {
                Button { model.run(entry) } label: { label }
                    .buttonStyle(.plain)
                    .modifier(RowActions(moves: moves(handle)))
            } else {
                // A choice of how: its choices hang under the row in a bubble (`submenuLayer`).
                Button { withAnimation(.bouncy(duration: 0.25)) { model.toggleSubmenu(entry) } } label: { label }
                    .buttonStyle(.plain)
                    .anchorPreference(key: SubmenuAnchorKey.self, value: .bounds) { [entry.id: $0] }
            }
            rowEnd(entry, dim: false).padding(.trailing, 10)
        }
        .frame(height: Metric.row)
        .onHover { hover(entry, $0) })
    }

    /// Whether `entry` is the row being named in place.
    private func renaming(_ entry: MenuEntry) -> Bool {
        model.content.renaming == entry.id && entry.rename != nil
    }

    private func hover(_ entry: MenuEntry, _ inside: Bool) {
        hoveredRow = inside ? entry.id : (hoveredRow == entry.id ? nil : hoveredRow)
        if !inside { withAnimation(.bouncy(duration: 0.3)) { model.cancelTrash(entry) } }
    }

    /// A row's trigger label that opens the row in place: "Hyper W +2", a shade deeper while the row
    /// is open.
    private func peekButton(_ entry: MenuEntry, _ text: String, dim: Bool) -> some View {
        let open = model.peeking == entry.id
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { model.togglePeek(entry) }
        } label: {
            Text(text)
                .foregroundStyle(dim ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
                .lineLimit(1)
                .fixedSize()
                .panelShortcutHint(isLit: open)
                .frame(height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Show everything that starts it and what it does")
        .accessibilityLabel((entry.trailingLabel.map { "\($0) \(text)" } ?? text) + ", show details")
    }

    /// A row's second button (Edit): quiet until it is under the pointer.
    private func secondaryButton(_ entry: MenuEntry, _ secondary: (symbol: String, help: String, action: () -> Void),
                                 hovered: Bool) -> some View {
        Button { model.runSecondary(entry) } label: {
            Image(systemName: secondary.symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(hovered ? AnyShapeStyle(Color.accentColor) : quiet(entry))
                .frame(width: 26, height: 24)
                .background {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.accentColor.opacity(hovered ? 0.13 : 0))
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in hoveredEdit = inside ? entry.id : (hoveredEdit == entry.id ? nil : hoveredEdit) }
        .help(secondary.help)
        .accessibilityLabel("\(secondary.help) \(entry.title)")
    }

    /// A row's trash button: quiet beside the pencil, red under the pointer. Clicked once, the bin
    /// grows a little into a red pill asking "bin?", and a second click deletes; leaving the row
    /// shrinks it back.
    private func trashButton(_ entry: MenuEntry) -> some View {
        let hot = hoveredTrash == entry.id
        let asking = model.confirmingTrash == entry.id
        return Button { withAnimation(.bouncy(duration: 0.3, extraBounce: 0.15)) { model.runTrash(entry) } } label: {
            HStack(spacing: 1) {
                Image(systemName: "trash")
                if asking {
                    Text("?").transition(.scale(scale: 0.3, anchor: .leading).combined(with: .opacity))
                }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(asking ? AnyShapeStyle(Color.white) : hot ? AnyShapeStyle(Color.red) : quiet(entry))
            .frame(width: asking ? 44 : 26, height: asking ? 22 : 24)
            .background {
                RoundedRectangle(cornerRadius: asking ? 11 : 6, style: .continuous)
                    .fill(Color.red.opacity(asking ? 1 : hot ? 0.13 : 0))
            }
            .padding(.trailing, asking ? 4 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in hoveredTrash = inside ? entry.id : (hoveredTrash == entry.id ? nil : hoveredTrash) }
        .help(asking ? "Click again to delete" : entry.trash?.help ?? "Delete")
        .accessibilityLabel(asking ? "Confirm delete \(entry.title)" : "Delete \(entry.title)")
    }

    /// The + at the end of a list's title: it opens the list, then makes a new row (or opens its choices,
    /// in a bubble hanging from it). It takes the accent under the pointer and while its choices are open.
    @ViewBuilder
    private func addButton(_ add: MenuEntry, to group: MenuGroup, folded: Bool) -> some View {
        let hot = hoveredAdd == add.id || model.openSubmenu == add.id
        let button = Button {
            if folded { model.toggleCollapsed(group.title, isEmpty: group.rows.isEmpty) }
            if add.submenu.isEmpty { model.run(add) }
            else { withAnimation(.bouncy(duration: 0.25)) { model.toggleSubmenu(add) } }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(hot ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
                .frame(width: 26, height: 24)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.accentColor.opacity(hot ? 0.13 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in hoveredAdd = inside ? add.id : (hoveredAdd == add.id ? nil : hoveredAdd) }
        .help(add.title)
        .accessibilityLabel(add.title)
        if add.submenu.isEmpty { button }
        else { button.anchorPreference(key: SubmenuAnchorKey.self, value: .bounds) { [add.id: $0] } }
    }

    /// The system switch, wired to the entry's own action so the registry stays the one source of state.
    private func switchControl(_ entry: MenuEntry, isOn: Bool) -> some View {
        Toggle(entry.title, isOn: Binding(get: { isOn }, set: { _ in model.run(entry) }))
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
    }

    /// A row's icon: a drawing of the tool's own, an app's icon, or a tinted symbol.
    @ViewBuilder private func icon(_ entry: MenuEntry, tint: Color) -> some View {
        switch entry.leading {
        case let .drawing(view, width):
            view.frame(width: max(Metric.tile + 2, width), height: Metric.tile)
        case let .appIcon(image):
            Image(nsImage: image).resizable().interpolation(.high)
                .frame(width: Metric.tile, height: Metric.tile)
                .frame(width: Metric.tile + 2)
        case .symbol:
            PanelRowIcon(entry.symbol ?? "circle", tint: tint)
        case .none:
            EmptyView()
        }
    }
}

/// A row of a list that can be reordered: which list, and where in it.
private struct RowHandle {
    let group: MenuGroup
    let index: Int
    let count: Int
}

/// Moving a row of a reorderable list one place; nil at that end of the list.
private struct RowMoves {
    let up: (() -> Void)?
    let down: (() -> Void)?
}

/// Moving a row of a reorderable list, as VoiceOver actions on its name: the pointer drags its picture.
private struct RowActions: ViewModifier {
    let moves: RowMoves?

    func body(content: Content) -> some View {
        content.accessibilityActions {
            if let up = moves?.up { Button("Move up", action: up) }
            if let down = moves?.down { Button("Move down", action: down) }
        }
    }
}

/// A row being dragged: it stands off its card on a tint of the accent, with a shadow.
private struct LiftedRow: ViewModifier {
    let lifted: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: MenuPageView.Metric.rowCorner, style: .continuous)
        content
            .background {
                if lifted {
                    shape.fill(Color(nsColor: .windowBackgroundColor)).overlay(shape.fill(Color.accentColor.opacity(0.08)))
                        .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
                }
            }
            .overlay { if lifted { shape.strokeBorder(Color.accentColor.opacity(0.45)) } }
    }
}

/// "+ Add" at the end of an editor's section title.
struct PanelAddLabel: View {
    let isLit: Bool

    init(isLit: Bool) { self.isLit = isLit }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "plus").font(.system(size: 9, weight: .bold))
            Text("Add")
        }
        .panelButtonFace(hovering: isLit, height: 20)
        .animation(.easeOut(duration: 0.12), value: isLit)
    }
}

/// An empty list: a line of text on a card.
struct PanelEmptyNote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panelCard()
    }
}

extension MenuEntry {
    var leadsWithSymbol: Bool {
        if case .symbol = leading { return true }
        return false
    }

    var hasIcon: Bool {
        if case .none = leading { return false }
        return true
    }

    /// Whether the row's switch is on; nil for a row with no switch.
    var switchedOn: Bool? {
        if case let .toggle(isOn, _, _) = kind { return isOn }
        return nil
    }
}

/// Chips in lines, wrapping, for an open row.
private struct PeekChips: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 260
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += line + spacing; line = 0 }
            x += size.width + spacing
            line = max(line, size.height)
        }
        return CGSize(width: width, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let fitted = CGSize(width: min(size.width, bounds.width), height: size.height)
            if x > bounds.minX, x + fitted.width > bounds.maxX { x = bounds.minX; y += line + spacing; line = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(fitted))
            x += fitted.width + spacing
            line = max(line, fitted.height)
        }
    }
}

/// Where each row with choices sits, so its bubble can hang under it.
private struct SubmenuAnchorKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// A row's name being typed in place, focused with its text selected: Return keeps it, esc keeps the
/// name it had, and clicking away or closing the dropdown keeps what was typed.
private struct MenuNameField: View {
    @ObservedObject var model: MenuPageModel
    let title: String
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Name", text: $model.renameDraft)
            .textFieldStyle(.roundedBorder)
            .focused($focused)
            .onSubmit { model.finishRename() }
            .onChange(of: focused) { _, now in if !now { model.finishRename() } }
            .onAppear {
                model.renameDraft = title
                DispatchQueue.main.async { focused = true }
            }
            .accessibilityLabel("Name")
    }
}
/// A row that can be dragged into a pack: picked up anywhere but its buttons, shown as its name.
private struct PackDraggable: ViewModifier {
    let id: String?
    let title: String

    func body(content: Content) -> some View {
        if let id {
            content.draggable(id) {
                Text(title).font(.callout).padding(.horizontal, 10).frame(height: 28)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(nsColor: .windowBackgroundColor)))
            }
        } else {
            content
        }
    }
}

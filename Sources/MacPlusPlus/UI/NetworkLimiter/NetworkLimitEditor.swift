import SwiftUI

/// A rule being added or edited, as typed: its network's name, unless it is for every network, and its limit.
final class NetworkLimitDraft: ObservableObject {
    /// The rule as it was; nil when adding one for the network in use, and there is none.
    let rule: LimitRule?
    let isNew: Bool
    /// The network's Wi-Fi name, when the Mac is on it and may know.
    let wifiName: String?
    @Published var name = ""
    @Published var download = ""
    @Published var upload = ""

    /// A new rule for the network behind `router`.
    init(adding router: NetworkRouter?, wifiName: String? = nil) {
        rule = router.map { LimitRule(name: "", router: $0, limit: RateLimit()) }
        isNew = true
        self.wifiName = wifiName
        name = wifiName ?? ""
    }

    /// A new rule for every network.
    init() {
        rule = LimitRule(name: LimitRule.allNetworks, limit: RateLimit())
        isNew = true
        wifiName = nil
    }

    init(editing rule: LimitRule, wifiName: String? = nil) {
        self.rule = rule
        isNew = false
        self.wifiName = wifiName
        name = rule.name
        show(rule.limit)
    }

    private func show(_ limit: RateLimit) {
        // Without grouping, which reads back as another number.
        let format = FloatingPointFormatStyle<Double>.number.grouping(.never)
        download = limit.downloadMbps.map { $0.formatted(format) } ?? ""
        upload = limit.uploadMbps.map { $0.formatted(format) } ?? ""
    }

    var title: String {
        if isNew { return isForAllNetworks ? "Limit All Networks" : "Limit This Network" }
        return rule?.name ?? ""
    }

    var isForAllNetworks: Bool { rule.map { $0.router == nil } ?? false }

    /// The limit typed, or nil while a field holds something that isn't a speed.
    var limit: RateLimit? {
        guard let down = RateLimit.parse(download), let up = RateLimit.parse(upload) else { return nil }
        return RateLimit(downloadMbps: down, uploadMbps: up)
    }

    /// The name typed; left empty, the Wi-Fi name if it is known.
    private var chosenName: String {
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? wifiName ?? "" : typed
    }

    /// What is still to be filled in before it can be saved.
    var missing: String? {
        if rule == nil { return "Join a network first." }
        if !isForAllNetworks, chosenName.isEmpty { return "Give the network a name." }
        if limit == nil { return "Speeds are from \(RateLimit.range.lowerBound.formatted()) to \(RateLimit.range.upperBound.formatted()) Mbps." }
        // A network's rule with no limit is an exception to one for every network; any other is a slip.
        if limit?.isEmpty == true, isNew || isForAllNetworks { return "Type a speed." }
        return nil
    }

    func save(to model: NetworkLimiterService) {
        guard missing == nil, var rule, let limit else { return }
        rule.limit = limit
        if !isForAllNetworks, chosenName != rule.name {
            rule.name = chosenName
            rule.isNamedByHand = chosenName != wifiName
        }
        model.save(rule)
    }
}

/// A rule's page: the network's name, then its fastest download and upload.
struct NetworkLimitEditor: View {
    @ObservedObject var draft: NetworkLimitDraft
    @FocusState private var naming: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if draft.rule == nil {
                PanelEmptyNote("Your Mac isn't on a network. Join the one to limit, then come back.")
            } else {
                if !draft.isForAllNetworks {
                    FormGroup(title: "Network", caption: nameNote) {
                        FormRow(label: "Name", divider: false) {
                            TextField(draft.wifiName ?? "Home", text: $draft.name).textFieldStyle(.roundedBorder).focused($naming)
                        }
                    }
                }
                FormGroup(title: "Fastest speed", caption: speedNote) {
                    speed("Download", $draft.download, divider: false)
                    speed("Upload", $draft.upload)
                }
            }
        }
        .padding(12)
        .onAppear { if draft.isNew, !draft.isForAllNetworks, draft.wifiName == nil { naming = true } }
    }

    private var nameNote: String? {
        if draft.isNew, let router = draft.rule?.router {
            return "The network you're on now, known by its router (\(router.address))."
        }
        return draft.wifiName.map { "Leave it empty to use the Wi-Fi name, \($0)." }
    }

    private var speedNote: String {
        let units = "8 Mbps is 1 MB a second. Leave one empty for no limit that way."
        return draft.isForAllNetworks ? units + " A network with a rule of its own uses that instead." : units
    }

    private func speed(_ label: String, _ text: Binding<String>, divider: Bool = true) -> some View {
        FormRow(label: label, divider: divider) {
            TextField("No limit", text: text)
                .textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).monospacedDigit().frame(width: 90)
                .accessibilityLabel("\(label), megabits a second")
            Text("Mbps").foregroundStyle(.secondary)
        }
    }
}

/// The page's bar: what is still missing, then Cancel and Save.
struct NetworkLimitEditorBar: View {
    @ObservedObject var draft: NetworkLimitDraft
    let onSave: (NetworkLimitDraft) -> Void
    @Environment(\.closePage) private var closePage

    var body: some View {
        HStack(spacing: 8) {
            if let missing = draft.missing {
                Text(missing).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 8)
            Button("Cancel") { closePage?() }
            Button("Save") { onSave(draft); closePage?() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.missing != nil)
        }
    }
}

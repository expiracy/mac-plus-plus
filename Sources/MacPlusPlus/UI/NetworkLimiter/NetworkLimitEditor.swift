import SwiftUI

/// A limit being edited, as typed: a network's (its name too), or the one for every network.
final class NetworkLimitDraft: ObservableObject {
    enum Subject {
        case new(NetworkRouter)
        case network(LimitedNetwork)
        case allNetworks
        /// Adding, with no network to add.
        case offline
    }

    let subject: Subject
    @Published var name = ""
    @Published var download = ""
    @Published var upload = ""

    init(adding router: NetworkRouter?) {
        subject = router.map(Subject.new) ?? .offline
    }

    init(editing network: LimitedNetwork) {
        subject = .network(network)
        name = network.name
        show(network.limit)
    }

    init(allNetworks limit: RateLimit) {
        subject = .allNetworks
        show(limit)
    }

    private func show(_ limit: RateLimit) {
        // Without grouping, which reads back as another number.
        let format = FloatingPointFormatStyle<Double>.number.grouping(.never)
        download = limit.downloadMbps.map { $0.formatted(format) } ?? ""
        upload = limit.uploadMbps.map { $0.formatted(format) } ?? ""
    }

    var title: String {
        switch subject {
        case .new, .offline: "Add Network"
        case let .network(network): network.name
        case .allNetworks: "All Networks"
        }
    }

    var hasName: Bool { if case .allNetworks = subject { false } else { true } }

    /// The limit typed, or nil while a field holds something that isn't a speed.
    var limit: RateLimit? {
        guard let down = RateLimit.parse(download), let up = RateLimit.parse(upload) else { return nil }
        return RateLimit(downloadMbps: down, uploadMbps: up)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// What is still to be filled in before it can be saved.
    var missing: String? {
        if case .offline = subject { return "Join a network first." }
        if hasName, trimmedName.isEmpty { return "Give the network a name." }
        if limit == nil { return "Speeds are from \(RateLimit.range.lowerBound.formatted()) to \(RateLimit.range.upperBound.formatted()) Mbps." }
        // A listed network with no limit is an exception to the one for every network; a new one is a slip.
        if case .new = subject, limit?.isEmpty == true { return "Type a speed." }
        return nil
    }

    func save(to model: NetworkLimiterService) {
        guard missing == nil, let limit else { return }
        switch subject {
        case let .new(router): model.save(LimitedNetwork(name: trimmedName, router: router, limit: limit))
        case var .network(network):
            network.name = trimmedName
            network.limit = limit
            model.save(network)
        case .allNetworks: model.setAllNetworks(limit)
        case .offline: break
        }
    }
}

/// The page a limit is set on: the network's name, then its fastest download and upload.
struct NetworkLimitEditor: View {
    @ObservedObject var draft: NetworkLimitDraft
    @FocusState private var naming: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if case .offline = draft.subject {
                PanelEmptyNote("Your Mac isn't on a network. Join the one to limit, then come back.")
            } else {
                if draft.hasName {
                    FormGroup(title: "Network", caption: nameNote) {
                        FormRow(label: "Name", divider: false) {
                            TextField("Home", text: $draft.name).textFieldStyle(.roundedBorder).focused($naming)
                        }
                    }
                }
                FormGroup(title: "Fastest speed", caption: "8 Mbps is 1 MB a second. Leave one empty for no limit that way.") {
                    speed("Download", $draft.download, divider: false)
                    speed("Upload", $draft.upload)
                }
            }
        }
        .padding(12)
        .onAppear { if case .new = draft.subject { naming = true } }
    }

    private var nameNote: String? {
        if case let .new(router) = draft.subject {
            return "The network you're on now, known by its router (\(router.address)). macOS keeps its Wi-Fi name from apps, so give it one."
        }
        return nil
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

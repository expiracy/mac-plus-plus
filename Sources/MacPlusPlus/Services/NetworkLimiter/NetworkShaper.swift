import Foundation

/// The limits to hold, by interface, as macOS's own traffic shaper takes them: a `dummynet` pipe for
/// each way with a limit, and the firewall rules that send an interface's traffic through its pipes.
struct ShapingPlan: Equatable {
    struct Pipe: Equatable {
        let number: Int
        let mbps: Double

        var kilobits: Int { Int((mbps * 1000).rounded()) }

        /// What waits its turn before packets are dropped: about 100 ms' worth, enough to reach the speed
        /// while a full connection still answers.
        var queueKilobytes: Int { min(max(Int(mbps * 12.5), 20), 1000) }
    }

    /// The numbers mac++ gives its pipes, enough for eight connections at once. Others belong to someone
    /// else and are left alone.
    static let pipeNumbers = 47100..<47116

    private(set) var pipes: [Pipe] = []
    private(set) var rules: [String] = []

    var isEmpty: Bool { rules.isEmpty }

    init(limits: [String: RateLimit]) {
        for (interface, limit) in limits.sorted(by: { $0.key < $1.key }) {
            for (way, mbps) in [("out", limit.uploadMbps), ("in", limit.downloadMbps)] {
                let number = Self.pipeNumbers.lowerBound + pipes.count
                guard let mbps, Self.pipeNumbers.contains(number) else { continue }
                pipes.append(Pipe(number: number, mbps: mbps))
                rules.append("dummynet \(way) quick on \(interface) all pipe \(number)")
            }
        }
    }
}

/// Holds a `ShapingPlan` with `dnctl` and `pfctl`. Runs as root, in the helper. The rules go in an anchor
/// of mac++'s own under Apple's, so the Mac's firewall settings are never edited, and the firewall is
/// switched on through a counted reference, so handing it back leaves on what someone else switched on.
struct NetworkShaper {
    struct Failure: Error { let message: String }

    static let anchor = "com.apple/mac-plus-plus.network-limiter"

    /// A folder only root can write.
    let folder: URL
    private var token: URL { folder.appendingPathComponent("pf-token") }

    func apply(_ plan: ShapingPlan) throws {
        guard !plan.isEmpty else { try clear(); return }
        guard try pfctl("-s", "dummynet").contains("dummynet-anchor \"com.apple/*\"") else {
            throw Failure(message: "This Mac's firewall settings (/etc/pf.conf) leave out Apple's, which the limiter needs.")
        }
        try setPipes(plan)
        let rules = folder.appendingPathComponent("rules.pf")
        try Data((plan.rules.joined(separator: "\n") + "\n").utf8).write(to: rules, options: .atomic)
        try pfctl("-a", Self.anchor, "-f", rules.path)
        deletePipes(from: plan.pipes.count)
        try holdFirewall()
    }

    /// Sees that a plan applied before is still in force: something else may have flushed the rules or the
    /// pipes, or switched the firewall off. The pipes are set again rather than looked for, because
    /// macOS's `dnctl pipe show` leaves some out.
    func renew(_ plan: ShapingPlan) throws {
        try setPipes(plan)
        guard try !firewallIsOn() || Self.rules(in: pfctl("-a", Self.anchor, "-s", "dummynet")) != plan.rules else { return }
        try apply(plan)
    }

    func clear() throws {
        try pfctl("-a", Self.anchor, "-f", "/dev/null")
        deletePipes(from: 0)
        guard let held = try? String(contentsOf: token, encoding: .utf8) else { return }
        // A reference the firewall no longer knows (it was reset) is as good as given back.
        _ = try? pfctl("-X", held)
        try FileManager.default.removeItem(at: token)
    }

    // MARK: - The firewall's switch

    private func firewallIsOn() throws -> Bool { try pfctl("-s", "info").contains("Status: Enabled") }

    private func holdFirewall() throws {
        if FileManager.default.fileExists(atPath: token.path) {
            if try firewallIsOn() { return }
            try FileManager.default.removeItem(at: token)
        }
        guard let held = Self.token(in: try pfctl("-E")) else {
            throw Failure(message: "macOS's firewall couldn't be switched on.")
        }
        try Data(held.utf8).write(to: token, options: .atomic)
    }

    /// The reference `pfctl -E` answers with: "Token : 1234".
    static func token(in output: String) -> String? {
        output.split(separator: "\n").first { $0.hasPrefix("Token") }?
            .split(separator: ":").last.map { $0.trimmingCharacters(in: .whitespaces) }
            .flatMap { !$0.isEmpty && $0.allSatisfy(\.isNumber) ? $0 : nil }
    }

    /// The rules in a listing, without the notes `pfctl` prints around them.
    static func rules(in listing: String) -> [String] {
        listing.split(separator: "\n").map { $0.split(separator: " ").joined(separator: " ") }
            .filter { $0.hasPrefix("dummynet ") }
    }

    // MARK: - Pipes

    private func setPipes(_ plan: ShapingPlan) throws {
        for pipe in plan.pipes {
            try run("/usr/sbin/dnctl", "pipe", "\(pipe.number)", "config", "bw", "\(pipe.kilobits)Kbit/s",
                    "delay", "0", "queue", "\(pipe.queueKilobytes)Kbytes")
        }
    }

    /// Deletes mac++'s pipes but its first `count`. One that isn't there is refused, which is no matter.
    private func deletePipes(from count: Int) {
        for number in ShapingPlan.pipeNumbers.dropFirst(count) {
            _ = try? run("/usr/sbin/dnctl", "pipe", "delete", "\(number)")
        }
    }

    // MARK: - Commands

    @discardableResult private func pfctl(_ arguments: String...) throws -> String { try run("/sbin/pfctl", arguments) }

    @discardableResult private func run(_ tool: String, _ arguments: String...) throws -> String { try run(tool, arguments) }

    private func run(_ tool: String, _ arguments: [String]) throws -> String {
        let outcome = BoundedProcess.run(tool, arguments, timeout: 8, mergeErrors: true)
        let output = String(decoding: outcome.output, as: UTF8.self)
        guard !outcome.timedOut, outcome.status == 0 else {
            let name = (tool as NSString).lastPathComponent
            throw Failure(message: "\(name) failed: \(output.split(separator: "\n").last.map(String.init) ?? "no answer")")
        }
        return output
    }
}

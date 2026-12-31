import Foundation
import SystemConfiguration

/// What the helper tells the app, in a file anyone can read.
struct NetworkLimiterStatus: Codable, Equatable {
    struct Applied: Codable, Equatable {
        let interface: String
        let limit: RateLimit
    }

    let version: Int
    let pid: Int32
    var applied: [Applied] = []
    /// Why the limits couldn't be set.
    var problem: String?
}

/// Network Limiter's helper: mac++'s own program, copied where only root can change it and kept running
/// by macOS as root, since only root may shape traffic. It reads the settings the app writes, watches
/// which network the Mac is on and holds the limit for it, from before login and with the app closed.
/// All it takes from the settings is numbers and routers to compare, both checked, so nothing the app or
/// anyone else writes there can make it do more than set a speed.
///
///     <helper> network-limiter-helper <settings file> <user ID that must own it>
final class NetworkLimiterHelper {
    static let command = "network-limiter-helper"
    static let label = "com.jgray.mac-plus-plus.network-limiter"
    /// Raised when the installed copy must be replaced to work with this app.
    static let version = 2
    static let folder = URL(fileURLWithPath: "/var/run/\(label)")
    static let statusURL = folder.appendingPathComponent("status.json")

    /// The settings file's largest sensible size.
    private static let longestSettings = 256 * 1024
    /// How often the limits are checked to be still in force.
    private static let checkInterval = 30

    private let settings: URL
    private let owner: uid_t
    private let shaper = NetworkShaper(folder: NetworkLimiterHelper.folder)
    private let queue = DispatchQueue(label: NetworkLimiterHelper.label)
    private var config = NetworkLimiterConfig()
    private var held: ShapingPlan?
    private var status = NetworkLimiterStatus(version: version, pid: getpid())
    private var store: SCDynamicStore?
    private var watcher: DispatchSourceFileSystemObject?
    private var sources: [DispatchSourceProtocol] = []

    /// Runs the helper if `arguments` ask for it, and never returns then.
    static func runIfRequested(_ arguments: [String]) {
        guard arguments.dropFirst().first == command else { return }
        guard geteuid() == 0, arguments.count == 4, let owner = uid_t(arguments[3]) else {
            FileHandle.standardError.write(Data("mac++ runs this itself, as root, for Network Limiter.\n".utf8))
            exit(64)
        }
        let helper = NetworkLimiterHelper(settings: URL(fileURLWithPath: arguments[2]), owner: owner)
        withExtendedLifetime(helper) {
            helper.start()
            dispatchMain()
        }
    }

    private init(settings: URL, owner: uid_t) {
        self.settings = settings
        self.owner = owner
    }

    private func start() {
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o755])
        for number in [SIGTERM, SIGINT] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: queue)
            source.setEventHandler { [self] in
                try? shaper.clear()
                try? FileManager.default.removeItem(at: Self.statusURL)
                exit(0)
            }
            source.resume()
            sources.append(source)
        }
        watchNetworks()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .seconds(Self.checkInterval), leeway: .seconds(5))
        timer.setEventHandler { [self] in
            if watcher == nil { watchSettings() }
            sync(checking: true)
        }
        timer.resume()
        sources.append(timer)
    }

    /// Joining, leaving and changing networks.
    private func watchNetworks() {
        var context = SCDynamicStoreContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                            retain: nil, release: nil, copyDescription: nil)
        store = SCDynamicStoreCreate(nil, Self.label as CFString, { _, _, info in
            guard let info else { return }
            Unmanaged<NetworkLimiterHelper>.fromOpaque(info).takeUnretainedValue().sync()
        }, &context)
        guard let store else { return }
        SCDynamicStoreSetNotificationKeys(store, nil, NetworkReader.watchedKeys as CFArray)
        SCDynamicStoreSetDispatchQueue(store, queue)
    }

    /// The settings file's folder, where each save puts a new file in the old one's place. A folder that
    /// is moved or deleted is looked for again at the next check.
    private func watchSettings() {
        let descriptor = open(settings.deletingLastPathComponent().path, O_EVTONLY | O_CLOEXEC)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor,
                                                               eventMask: [.write, .rename, .delete], queue: queue)
        source.setEventHandler { [self] in
            if !source.data.isDisjoint(with: [.rename, .delete]) {
                source.cancel()
                watcher = nil
            }
            sync()
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        watcher = source
    }

    // MARK: - Holding the limits

    /// Brings the limits in line with the settings and the networks. `checking`: also see that they are
    /// still in force.
    private func sync(checking: Bool = false) {
        readSettings()
        var limits: [String: RateLimit] = [:]
        for network in NetworkReader.current(store) { limits[network.interface] = config.limit(behind: network.router) }
        let plan = ShapingPlan(limits: limits)
        do {
            if plan != held {
                held = nil
                try shaper.apply(plan)
                held = plan
            } else if checking, !plan.isEmpty {
                try shaper.renew(plan)
            }
            status.applied = limits.sorted { $0.key < $1.key }.map { .init(interface: $0.key, limit: $0.value) }
            status.problem = nil
        } catch {
            // Tried again at the next check; until then nothing is half limited.
            held = nil
            try? shaper.clear()
            status.applied = []
            status.problem = (error as? NetworkShaper.Failure)?.message ?? error.localizedDescription
        }
        report()
    }

    /// Takes in the settings. No file is no limits; one that can't be read leaves the last good ones.
    private func readSettings() {
        let descriptor = open(settings.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard descriptor >= 0 else {
            if errno == ENOENT { config = NetworkLimiterConfig() }
            return
        }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == owner,
              info.st_size <= Self.longestSettings,
              let data = try? file.read(upToCount: Self.longestSettings),
              let read = try? JSONDecoder().decode(NetworkLimiterConfig.self, from: data) else { return }
        config = read
    }

    private var reported: NetworkLimiterStatus?

    private func report() {
        guard status != reported, let data = try? JSONEncoder().encode(status),
              (try? data.write(to: Self.statusURL, options: .atomic)) != nil else { return }
        chmod(Self.statusURL.path, 0o644)
        reported = status
    }
}

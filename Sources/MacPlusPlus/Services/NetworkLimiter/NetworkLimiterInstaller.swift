import Foundation

/// Puts Network Limiter's helper in place, or takes it away, with one administrator password. macOS's own
/// way of doing this (`SMAppService`) ties the helper to the app's signing certificate, which mac++'s
/// test builds don't have.
enum NetworkLimiterInstaller {
    enum Outcome: Equatable { case done, cancelled, failed(String) }

    static let helperPath = "/Library/PrivilegedHelperTools/\(NetworkLimiterHelper.label)"
    static let plistPath = "/Library/LaunchDaemons/\(NetworkLimiterHelper.label).plist"

    static func install(program: URL, settings: URL, user: uid_t = getuid()) -> Outcome {
        guard let plist = plist(settings: settings, user: user) else { return .failed("The helper couldn't be described to macOS.") }
        return asAdministrator(installScript(program: program, plist: plist),
                               prompt: "mac++ wants to install Network Limiter's helper, which sets the speed limits.")
    }

    static func remove() -> Outcome {
        asAdministrator(removeScript, prompt: "mac++ wants to remove Network Limiter's helper. Every speed limit is lifted.")
    }

    // MARK: - What runs as root

    static func plist(settings: URL, user: uid_t) -> Data? {
        try? PropertyListSerialization.data(fromPropertyList: [
            "Label": NetworkLimiterHelper.label,
            "ProgramArguments": [helperPath, NetworkLimiterHelper.command, settings.path, "\(user)"],
            "RunAtLoad": true,
            "KeepAlive": true,
            "ProcessType": "Background",
        ] as [String: Any], format: .xml, options: 0)
    }

    /// The copy is signed again as a program of its own: outside the app its signature no longer matches.
    static func installScript(program: URL, plist: Data) -> String {
        """
        set -e
        umask 022
        /bin/mkdir -p /Library/PrivilegedHelperTools
        /usr/bin/install -o root -g wheel -m 755 \(quoted(program.path)) \(helperPath).new
        /usr/bin/codesign --force --sign - --identifier \(NetworkLimiterHelper.label) \(helperPath).new
        /bin/echo \(plist.base64EncodedString()) | /usr/bin/base64 -D > \(plistPath).new
        /bin/launchctl bootout system/\(NetworkLimiterHelper.label) 2>/dev/null || true
        /bin/mv -f \(helperPath).new \(helperPath)
        /bin/mv -f \(plistPath).new \(plistPath)
        /bin/launchctl enable system/\(NetworkLimiterHelper.label)
        for attempt in 1 2 3 4 5 6 7 8 9; do
          /bin/launchctl bootstrap system \(plistPath) 2>/dev/null && exit 0
          /bin/sleep 0.5
        done
        /bin/launchctl bootstrap system \(plistPath)
        """
    }

    /// The helper lifts its limits as it stops.
    static let removeScript = """
        /bin/launchctl bootout system/\(NetworkLimiterHelper.label) 2>/dev/null
        /bin/rm -f \(plistPath) \(helperPath)
        /bin/rm -rf \(NetworkLimiterHelper.folder.path)
        """

    static func quoted(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    static func appleScript(_ script: String, prompt: String) -> String {
        func literal(_ text: String) -> String {
            "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
        }
        return "do shell script \(literal(script)) with prompt \(literal(prompt)) with administrator privileges"
    }

    /// Asks for the password in a process of its own: asked from the app, everything it does (its keyboard
    /// shortcuts too) would stop until the answer.
    private static func asAdministrator(_ script: String, prompt: String) -> Outcome {
        let outcome = BoundedProcess.run("/usr/bin/osascript", ["-e", appleScript(script, prompt: prompt)],
                                         timeout: 300, mergeErrors: true)
        if outcome.status == 0 { return .done }
        let output = String(decoding: outcome.output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if outcome.timedOut || output.contains("(-128)") { return .cancelled }
        return .failed(output.isEmpty ? "macOS gave no reason." : output)
    }
}

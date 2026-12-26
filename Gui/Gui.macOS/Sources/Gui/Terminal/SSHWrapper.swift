import Darwin
import Foundation

private enum ConfigBool {
    static func parse(_ raw: String) -> Bool? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "true", "yes", "1", "on": return true
        case "false", "no", "0", "off": return false
        default: return nil
        }
    }
}

/// Result of running a child process to completion.
public struct SSHProcessResult: Equatable, Sendable {
    public var status: Int32
    public var stdout: Data
    public var stderr: Data

    public init(status: Int32, stdout: Data = Data(), stderr: Data = Data()) {
        self.status = status
        self.stdout = stdout
        self.stderr = stderr
    }
}

/// Runs a child process with captured stdout/stderr and optional stdin.
public typealias SSHCaptureRunner = (
    _ executable: String,
    _ arguments: [String],
    _ environment: [String: String]?,
    _ stdin: Data?
) -> SSHProcessResult

/// Runs `ssh` attached to the terminal's stdio and returns its exit status.
public typealias SSHExecRunner = (
    _ executable: String,
    _ arguments: [String],
    _ environment: [String: String]?
) -> Int32

public enum SSHParseError: Error, Equatable {
    case unknownFlag(String)
    case invalidValue(String)
    case help
}

public struct SSHOptions: Equatable, Sendable {
    public var forwardEnv: Bool = true
    public var terminfo: Bool = true
    public var cache: Bool = true
    public var ssh: String = "ssh"
    public var verbose: Bool = false
    public var sshArgs: [String] = []

    public init() {}
}

/// SSH options that take a value, matching OpenSSH's `ssh.c` getopt string.
private let sshValueOptions: Set<Character> = Set("BbcDEeFIiJLlmOoPpQRSWw")
/// SSH options that do not open a remote session (`-G`, `-Q`, `-V`, `-O`).
private let sshSessionlessOptions: Set<Character> = Set("GOQV")

public struct SSHConnectionArgs: Equatable, Sendable {
    public var args: [String]
    public var command: Bool = false
    public var session: Bool = true
    public var optionsEnd: Int? = nil

    public init(args: [String]) {
        self.args = args
    }

    private static func hasCommand(_ args: [String]) -> Bool {
        return args.count > 1 || (args.count == 1 && !args[0].isEmpty)
    }

    /// Parses ssh arguments the way ssh does: options may appear before and
    /// after the destination; the remote command starts at the next
    /// non-option argument or after `--`.
    public static func parse(_ args: [String]) -> SSHConnectionArgs {
        var result = SSHConnectionArgs(args: args)
        var foundDest = false
        var skipValue = false
        var i = 0
        while i < args.count {
            let arg = args[i]
            if skipValue {
                skipValue = false
                i += 1
                continue
            }
            if arg == "--" {
                let rest = Array(args[(i + 1)...])
                if foundDest {
                    result.args = Array(args[0..<i])
                    result.command = hasCommand(rest)
                } else {
                    let take = min(rest.count, 1)
                    result.args = Array(args[0..<(i + 1 + take)])
                    result.command = hasCommand(Array(rest.dropFirst(take)))
                    result.optionsEnd = i
                }
                return result
            }
            if arg.count < 2 || !arg.hasPrefix("-") {
                if foundDest {
                    result.args = Array(args[0..<i])
                    result.command = hasCommand(Array(args[i...]))
                    return result
                }
                foundDest = true
                i += 1
                continue
            }

            let chars = Array(arg)
            var idx = 1
            while idx < chars.count {
                let c = chars[idx]
                if sshSessionlessOptions.contains(c) {
                    result.session = false
                }
                if sshValueOptions.contains(c) {
                    skipValue = idx == chars.count - 1
                    break
                }
                idx += 1
            }
            i += 1
        }
        return result
    }
}

public struct SSHConfiguration: Equatable, Sendable {
    public var destination: String = ""
    public var sessionType: String = "default"
    public var requestTTY: String = "auto"
    public var stdinNull: Bool = false
    public var forkAfterAuthentication: Bool = false
    public var remoteCommand: Bool = false

    public init() {}

    public func opensTerminal(command: Bool, stdinTTY: Bool) -> Bool {
        if sessionType != "default" { return false }
        if forkAfterAuthentication { return false }
        switch requestTTY {
        case "force": return true
        case "true": return stdinTTY
        case "auto": return stdinTTY && !command && !remoteCommand
        default: return false
        }
    }

    /// Parses `ssh -G` output. Returns nil when user or hostname is missing.
    public static func parse(_ stdout: String) -> SSHConfiguration? {
        var config = SSHConfiguration()
        var user = ""
        var host = ""
        var port = ""
        for rawLine in stdout.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = String(rawLine)
            guard let space = line.firstIndex(of: " ") else { continue }
            let key = line[..<space].lowercased()
            let value = String(line[line.index(after: space)...])
            switch key {
            case "user": user = value
            case "hostname": host = value
            case "port": port = value
            case "sessiontype": config.sessionType = value
            case "requesttty": config.requestTTY = value
            case "stdinnull": config.stdinNull = (value == "yes")
            case "forkafterauthentication": config.forkAfterAuthentication = (value == "yes")
            case "remotecommand": config.remoteCommand = true
            default: break
            }
        }
        guard !user.isEmpty, !host.isEmpty else { return nil }
        if port.isEmpty || port == "22" {
            config.destination = "\(user)@\(host)"
        } else if host.contains(":") {
            config.destination = "\(user)@[\(host)]:\(port)"
        } else {
            config.destination = "\(user)@\(host):\(port)"
        }
        return config
    }
}

/// Runs `ssh -G` and parses the result.
func SSHResolveConfiguration(
    ssh: String,
    args: [String],
    environment: [String: String]?,
    runner: SSHCaptureRunner
) -> SSHConfiguration? {
    guard let executable = SSHWrapper.resolveExecutable(ssh, environment: environment) else { return nil }
    let result = runner(executable, ["-G"] + args, environment, nil)
    guard result.status == 0 else { return nil }
    return SSHConfiguration.parse(String(decoding: result.stdout, as: UTF8.self))
}

public enum SSHWrapper {
    public static let usage = """
    Usage: Gui +ssh [flags] [--] <ssh args...>

    Flags:
      --forward-env[=bool]  Send Gui env vars to the remote. Default: true.
      --terminfo[=bool]     Install Gui terminfo on first connect. Default: true.
      --cache[=bool]        Use the terminfo install cache. Default: true.
      --ssh=<path>          Path to the ssh binary. Default: first `ssh` on PATH.
      --verbose             Print +ssh status lines to stderr.
      --help                Show this message.

    ssh flags and the destination go after +ssh's own flags (or after `--`).
    """

    // MARK: - Argument parsing

    public static func parseArguments(_ args: [String]) -> Result<SSHOptions, SSHParseError> {
        var options = SSHOptions()
        var i = 0
        while i < args.count {
            let arg = args[i]
            if arg == "--" {
                options.sshArgs = Array(args[(i + 1)...])
                return .success(options)
            }
            if !arg.hasPrefix("--") {
                options.sshArgs = Array(args[i...])
                return .success(options)
            }
            var name = arg
            var value: String? = nil
            if let eq = arg.firstIndex(of: "=") {
                name = String(arg[..<eq])
                value = String(arg[arg.index(after: eq)...])
            }
            switch name {
            case "--help":
                return .failure(.help)
            case "--forward-env", "--no-forward-env":
                guard let parsed = parseOptionalBool(name: name, value: value) else {
                    return .failure(.invalidValue(arg))
                }
                options.forwardEnv = parsed
            case "--terminfo", "--no-terminfo":
                guard let parsed = parseOptionalBool(name: name, value: value) else {
                    return .failure(.invalidValue(arg))
                }
                options.terminfo = parsed
            case "--cache", "--no-cache":
                guard let parsed = parseOptionalBool(name: name, value: value) else {
                    return .failure(.invalidValue(arg))
                }
                options.cache = parsed
            case "--verbose", "--no-verbose":
                guard let parsed = parseOptionalBool(name: name, value: value) else {
                    return .failure(.invalidValue(arg))
                }
                options.verbose = parsed
            case "--ssh":
                if let value {
                    guard !value.isEmpty else { return .failure(.invalidValue(arg)) }
                    options.ssh = value
                } else {
                    guard i + 1 < args.count else { return .failure(.invalidValue(arg)) }
                    i += 1
                    options.ssh = args[i]
                }
            default:
                return .failure(.unknownFlag(name))
            }
            i += 1
        }
        return .success(options)
    }

    private static func parseOptionalBool(name: String, value: String?) -> Bool? {
        if name.hasPrefix("--no-") {
            if let value {
                guard let flag = ConfigBool.parse(value) else { return nil }
                return !flag
            }
            return false
        }
        guard let value else { return true }
        return ConfigBool.parse(value)
    }

    // MARK: - Executable resolution

    public static func resolveExecutable(_ name: String, environment: [String: String]?) -> String? {
        let fm = FileManager.default
        if name.contains("/") {
            return fm.isExecutableFile(atPath: name) ? name : nil
        }
        let path = environment?["PATH"] ?? ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        for entry in path.split(separator: ":", omittingEmptySubsequences: false) {
            let dir = entry.isEmpty ? "." : String(entry)
            let candidate = dir + "/" + name
            if fm.isExecutableFile(atPath: candidate) { return candidate }
        }
        return nil
    }

    // MARK: - Entry point

    /// Runs the `+ssh` action. Returns the process exit code.
    public static func run(
        arguments: [String],
        environment: [String: String],
        cachePath: String? = nil,
        terminfoData: Data? = nil,
        terminfoVersion: String? = nil,
        stdinIsTTY: Bool = false,
        stderr: (String) -> Void,
        captureRunner: SSHCaptureRunner,
        execRunner: SSHExecRunner
    ) -> Int32 {
        let options: SSHOptions
        switch parseArguments(arguments) {
        case .success(let parsed):
            options = parsed
        case .failure(.help):
            stderr(usage + "\n")
            return 0
        case .failure(let error):
            switch error {
            case .unknownFlag(let name):
                stderr("Error: unknown flag `\(name)`.\n")
            case .invalidValue(let value):
                stderr("Error: invalid flag value `\(value)`.\n")
            case .help:
                break
            }
            stderr("\n" + usage + "\n")
            return 2
        }

        if options.sshArgs.isEmpty {
            stderr("Error: no ssh arguments provided.\n\n" + usage + "\n")
            return 2
        }

        func emit(_ line: String) {
            stderr(line + "\n")
        }
        func verbose(_ line: String) {
            if options.verbose { emit("+ssh: " + line) }
        }
        func warn(_ line: String) {
            emit("Warning: " + line)
        }

        let data = terminfoData ?? GuiTerminfo.bundledData()
        let version = terminfoVersion ?? GuiTerminfo.version(for: data)
        let resolvedCachePath = cachePath ?? SSHWrapper.defaultCachePath(environment: environment)

        var sessionTerm = "xterm-256color"
        var toCache: (cache: String, dest: String)? = nil

        session: if options.terminfo {
            let connectionArgs = SSHConnectionArgs.parse(options.sshArgs)
            if !connectionArgs.session {
                verbose("no remote session; skipping terminfo install")
                break session
            }
            guard let config = SSHResolveConfiguration(
                ssh: options.ssh,
                args: options.sshArgs,
                environment: environment,
                runner: captureRunner
            ) else {
                warn("could not resolve ssh destination; skipping terminfo install")
                break session
            }
            let dest = config.destination

            var cacheFile: String? = nil
            if options.cache {
                if let path = resolvedCachePath {
                    cacheFile = path
                } else {
                    warn("Gui terminfo cache unavailable")
                    break session
                }
            }

            if let cache = cacheFile {
                var cached = false
                do {
                    cached = try SSHDiskCache.contains(path: cache, key: dest, version: version)
                } catch {
                    warn("unable to read the cache '\(cache)': \(error)")
                    break session
                }
                if cached {
                    verbose("dest: \(dest) (cached, skipping install)")
                    sessionTerm = "xterm-ghostty"
                    break session
                } else {
                    verbose("dest: \(dest) (not cached)")
                }
            } else {
                verbose("dest: \(dest) (cache disabled)")
            }

            if !config.opensTerminal(command: connectionArgs.command, stdinTTY: stdinIsTTY) {
                verbose("no remote terminal; skipping terminfo install")
                break session
            }
            if config.stdinNull {
                verbose("stdin is null; skipping terminfo install")
                break session
            }

            guard let terminfo = data else {
                warn("failed to install terminfo: bundled terminfo is missing")
                break session
            }

            emit("Setting up xterm-ghostty terminfo on \(dest)...")
            let installed = installRemoteTerminfo(
                ssh: options.ssh,
                connectionArgs: connectionArgs,
                config: config,
                environment: environment,
                verbose: options.verbose,
                terminfo: terminfo,
                stderr: stderr,
                captureRunner: captureRunner
            )
            guard installed else {
                warn("failed to install terminfo")
                break session
            }
            sessionTerm = "xterm-ghostty"
            if let cache = cacheFile {
                toCache = (cache, dest)
            }
        }

        var finalEnvironment: [String: String]? = nil
        if options.forwardEnv || options.terminfo {
            var env = environment
            env["TERM"] = sessionTerm
            finalEnvironment = env
        } else {
            finalEnvironment = environment
        }

        var forwarded: [String] = []
        if options.forwardEnv {
            forwarded = [
                "-o", "SendEnv=COLORTERM",
                "-o", "SendEnv=TERM_PROGRAM",
                "-o", "SendEnv=TERM_PROGRAM_VERSION",
            ]
        }
        let finalArgs = forwarded + options.sshArgs

        guard let sshExecutable = resolveExecutable(options.ssh, environment: environment) else {
            stderr("Error: failed to run \(options.ssh): executable not found\n")
            return 1
        }
        verbose("exec: " + ([sshExecutable] + finalArgs).joined(separator: " "))
        let exitCode = execRunner(sshExecutable, finalArgs, finalEnvironment)
        verbose("exit: \(exitCode)")

        if exitCode == 0, let entry = toCache {
            do {
                try SSHDiskCache.add(path: entry.cache, key: entry.dest, version: version, timestamp: Int64(Date().timeIntervalSince1970))
                verbose("cache: wrote \(entry.dest)")
            } catch {
                warn("unable to add '\(entry.dest)' to the cache '\(entry.cache)': \(error)")
            }
        }
        return exitCode
    }

    private static func installRemoteTerminfo(
        ssh: String,
        connectionArgs: SSHConnectionArgs,
        config: SSHConfiguration,
        environment: [String: String],
        verbose: Bool,
        terminfo: Data,
        stderr: (String) -> Void,
        captureRunner: SSHCaptureRunner
    ) -> Bool {
        guard let sshExecutable = resolveExecutable(ssh, environment: environment) else {
            return false
        }
        let tmpDir = environment["TMPDIR"] ?? NSTemporaryDirectory()
        let controlPath = (tmpDir as NSString).appendingPathComponent("gui-ssh-\(UUID().uuidString.prefix(8))")
        let remoteScript = verbose
            ? "sh -c 'tic -x -o ~/.terminfo - && infocmp -x xterm-ghostty >/dev/null'"
            : "sh -c 'tic -x -o ~/.terminfo - 2>/dev/null && infocmp -x xterm-ghostty >/dev/null 2>&1'"
        var args: [String] = [
            "-o", "ControlMaster=yes",
            "-o", "ControlPersist=no",
            "-o", "ControlPath=\(controlPath)",
            "-o", "ClearAllForwardings=yes",
        ]
        if config.remoteCommand {
            args += ["-o", "RemoteCommand=none"]
        }
        let connectionArgsList = connectionArgs.args
        let optionsEnd = connectionArgs.optionsEnd ?? connectionArgsList.count
        args += Array(connectionArgsList[0..<optionsEnd])
        args.append("-T")
        args += Array(connectionArgsList[optionsEnd...])
        args.append(remoteScript)
        if verbose {
            stderr("+ssh: exec: " + ([sshExecutable] + args).joined(separator: " ") + "\n")
        }
        let result = captureRunner(sshExecutable, args, environment, terminfo)
        if verbose, !result.stderr.isEmpty {
            stderr(String(decoding: result.stderr, as: UTF8.self))
        }
        return result.status == 0
    }

    // MARK: - Default paths and process runners

    public static func defaultCachePath(environment: [String: String]) -> String? {
        if let override = environment["GUI_SSH_CACHE"], !override.isEmpty {
            return override
        }
        if let stateHome = environment["XDG_STATE_HOME"], !stateHome.isEmpty {
            return (stateHome as NSString).appendingPathComponent("gui/ssh_cache")
        }
        if let home = environment["HOME"], !home.isEmpty {
            return (home as NSString).appendingPathComponent(".local/state/gui/ssh_cache")
        }
        return nil
    }

    public static func defaultCaptureRunner(
        executable: String,
        arguments: [String],
        environment: [String: String]?,
        stdin: Data?
    ) -> SSHProcessResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let environment { process.environment = environment }
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        let inPipe: Pipe?
        if stdin != nil {
            let pipe = Pipe()
            process.standardInput = pipe
            inPipe = pipe
        } else {
            inPipe = nil
        }
        do {
            try process.run()
        } catch {
            return SSHProcessResult(status: 127, stderr: Data("\(error)".utf8))
        }
        if let stdin, let inPipe {
            inPipe.fileHandleForWriting.write(stdin)
            try? inPipe.fileHandleForWriting.close()
        }
        let out = outPipe.fileHandleForReading.readDataToEndOfFile()
        let err = errPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let status: Int32
        if process.terminationReason == .exit {
            status = process.terminationStatus
        } else {
            status = 128 + process.terminationStatus
        }
        return SSHProcessResult(status: status, stdout: out, stderr: err)
    }

    public static func defaultExecRunner(
        executable: String,
        arguments: [String],
        environment: [String: String]?
    ) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let environment { process.environment = environment }
        process.standardInput = FileHandle.standardInput
        process.standardOutput = FileHandle.standardOutput
        process.standardError = FileHandle.standardError
        do {
            try process.run()
        } catch {
            FileHandle.standardError.write(Data("Error: failed to run \(executable): \(error)\n".utf8))
            return 1
        }
        process.waitUntilExit()
        if process.terminationReason == .exit {
            return process.terminationStatus
        }
        return 128 + process.terminationStatus
    }
}

// MARK: - Terminfo resource

public enum GuiTerminfo {
    public static func bundledData() -> Data? {
        guard let dir = ShellIntegration.defaultTerminfoDirectory() else { return nil }
        let base = URL(fileURLWithPath: dir, isDirectory: true)
        let fm = FileManager.default
        for relative in ["78/xterm-ghostty", "67/ghostty"] {
            let url = base.appendingPathComponent(relative)
            if fm.fileExists(atPath: url.path), let data = try? Data(contentsOf: url) {
                return data
            }
        }
        return nil
    }

    public static func version(for data: Data?) -> String {
        guard let data else { return "xterm-ghostty" }
        var value: UInt32 = 2166136261
        for byte in data {
            value ^= UInt32(byte)
            value = value &* 16777619
        }
        return "xterm-ghostty-\(String(value, radix: 16))"
    }
}

// MARK: - Disk cache

public enum SSHDiskCacheError: Error, Equatable, CustomStringConvertible {
    case invalidKey
    case io(String)

    public var description: String {
        switch self {
        case .invalidKey: return "invalid destination"
        case .io(let message): return message
        }
    }
}

public struct SSHDiskCacheEntry: Equatable, Sendable {
    public var hostname: String
    public var timestamp: Int64
    public var version: String

    public init(hostname: String, timestamp: Int64, version: String) {
        self.hostname = hostname
        self.timestamp = timestamp
        self.version = version
    }
}

public enum SSHDiskCache {
    public static func isValidCacheKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let parts = trimmed.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return false }
        var hostPort = trimmed
        if parts.count == 2 {
            let user = String(parts[0])
            guard !user.isEmpty else { return false }
            hostPort = String(parts[1])
            guard !hostPort.hasPrefix(".") else { return false }
            guard !user.contains(":") else { return false }
        }
        if hostPort.hasPrefix(".") || hostPort.isEmpty { return false }
        let hp = splitHostPort(hostPort)
        // A bracketed IPv6 host is only valid with an explicit port
        // (`user@[::1]` is rejected, `user@[::1]:2222` is accepted).
        if hostPort.hasPrefix("["), hp.port == nil { return false }
        guard isValidHost(hp.host) else { return false }
        if let port = hp.port, !isValidPort(port) { return false }
        return true
    }

    public static func splitHostPort(_ value: String) -> (host: String, port: String?) {
        if value.hasPrefix("[") {
            if let close = value.firstIndex(of: "]") {
                let host = String(value[value.index(after: value.startIndex)..<close])
                let rest = value[value.index(after: close)...]
                if rest.hasPrefix(":") {
                    return (host, String(rest.dropFirst()))
                }
                if rest.isEmpty { return (host, nil) }
                return (value, nil)
            }
            return (value, nil)
        }
        let colonCount = value.filter { $0 == ":" }.count
        if colonCount == 1, let colon = value.firstIndex(of: ":") {
            return (String(value[..<colon]), String(value[value.index(after: colon)...]))
        }
        return (value, nil)
    }

    private static func isValidHost(_ host: String) -> Bool {
        guard !host.isEmpty, !host.hasPrefix(".") else { return false }
        if host.contains(":") {
            let allowed = Set("0123456789abcdefABCDEF:")
            return host.allSatisfy { allowed.contains($0) }
        }
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_")
        return host.allSatisfy { allowed.contains($0) } && !host.hasSuffix(".")
    }

    private static func isValidPort(_ port: String) -> Bool {
        guard !port.isEmpty, port.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        if port.count > 1 && port.hasPrefix("0") { return false }
        guard let value = Int(port), value >= 1, value <= 65535 else { return false }
        return true
    }

    static func parseEntry(_ line: String) -> SSHDiskCacheEntry? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: "|", omittingEmptySubsequences: false)
        guard parts.count >= 2 else { return nil }
        let hostname = String(parts[0])
        guard let timestamp = Int64(parts[1]) else { return nil }
        let version = parts.count >= 3 ? String(parts[2]) : "xterm-ghostty"
        return SSHDiskCacheEntry(hostname: hostname, timestamp: timestamp, version: version)
    }

    public static func entries(path: String) throws -> [SSHDiskCacheEntry] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: path) else { return [] }
        let text: String
        do {
            text = try String(contentsOfFile: path, encoding: .utf8)
        } catch {
            throw SSHDiskCacheError.io(String(describing: error))
        }
        return text.split(separator: "\n", omittingEmptySubsequences: false).compactMap { parseEntry(String($0)) }
    }

    public static func contains(path: String, key: String, version: String) throws -> Bool {
        guard isValidCacheKey(key) else { throw SSHDiskCacheError.invalidKey }
        let list = try entries(path: path)
        return list.contains { $0.hostname == key && $0.version == version }
    }

    public static func add(path: String, key: String, version: String, timestamp: Int64) throws {
        guard isValidCacheKey(key) else { throw SSHDiskCacheError.invalidKey }
        let fm = FileManager.default
        let dir = (path as NSString).deletingLastPathComponent
        if !dir.isEmpty {
            do {
                try fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
            } catch {
                throw SSHDiskCacheError.io(String(describing: error))
            }
        }
        var list = try entries(path: path)
        if let index = list.firstIndex(where: { $0.hostname == key }) {
            list[index].timestamp = timestamp
            list[index].version = version
        } else {
            list.append(SSHDiskCacheEntry(hostname: key, timestamp: timestamp, version: version))
        }
        let content = list.map { "\($0.hostname)|\($0.timestamp)|\($0.version)" }.joined(separator: "\n") + (list.isEmpty ? "" : "\n")
        do {
            try content.write(toFile: path, atomically: true, encoding: .utf8)
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
        } catch {
            throw SSHDiskCacheError.io(String(describing: error))
        }
    }

    public static func remove(path: String, key: String) throws -> Bool {
        guard isValidCacheKey(key) else { throw SSHDiskCacheError.invalidKey }
        var list = try entries(path: path)
        let before = list.count
        list.removeAll { $0.hostname == key }
        guard list.count != before else { return false }
        let fm = FileManager.default
        do {
            if list.isEmpty {
                if fm.fileExists(atPath: path) { try fm.removeItem(atPath: path) }
            } else {
                let content = list.map { "\($0.hostname)|\($0.timestamp)|\($0.version)" }.joined(separator: "\n") + "\n"
                try content.write(toFile: path, atomically: true, encoding: .utf8)
            }
        } catch {
            throw SSHDiskCacheError.io(String(describing: error))
        }
        return true
    }

    public static func prune(path: String, maxAgeSeconds: Int64, now: Int64) throws -> Int {
        var list = try entries(path: path)
        let before = list.count
        list.removeAll { now - $0.timestamp > maxAgeSeconds }
        let removed = before - list.count
        if removed > 0 {
            let content = list.map { "\($0.hostname)|\($0.timestamp)|\($0.version)" }.joined(separator: "\n") + (list.isEmpty ? "" : "\n")
            do {
                try content.write(toFile: path, atomically: true, encoding: .utf8)
            } catch {
                throw SSHDiskCacheError.io(String(describing: error))
            }
        }
        return removed
    }
}

// MARK: - +ssh-cache CLI

public enum SSHCacheCLI {
    public static let usage = """
    Usage: Gui +ssh-cache [flags] [destination]

    Flags:
      --clear               Clear the entire cache
      --add=<dest>          Add a destination
      --remove=<dest>       Remove a destination
      --prune=<duration>    Remove entries older than a duration (e.g. 30d)
    """

    public static func run(
        arguments: [String],
        environment: [String: String],
        cachePath: String? = nil,
        stdout: (String) -> Void,
        stderr: (String) -> Void
    ) -> Int32 {
        guard let path = cachePath ?? SSHWrapper.defaultCachePath(environment: environment) else {
            stderr("Error: unable to determine the cache path\n")
            return 1
        }
        var query: String? = nil
        var clear = false
        var add: String? = nil
        var remove: String? = nil
        var prune: String? = nil
        var i = 0
        while i < arguments.count {
            let arg = arguments[i]
            if arg == "--help" {
                stdout(usage + "\n")
                return 0
            }
            if arg == "--clear" {
                clear = true
            } else if arg.hasPrefix("--add=") {
                add = String(arg.dropFirst("--add=".count))
            } else if arg.hasPrefix("--remove=") {
                remove = String(arg.dropFirst("--remove=".count))
            } else if arg.hasPrefix("--prune=") {
                prune = String(arg.dropFirst("--prune=".count))
            } else if arg.hasPrefix("-") {
                stderr("Error: unknown flag \(arg).\n")
                return 2
            } else {
                if query != nil {
                    stderr("Error: only one destination may be specified.\n")
                    return 2
                }
                query = arg
            }
            i += 1
        }
        let actionCount = (clear ? 1 : 0) + (add != nil ? 1 : 0) + (remove != nil ? 1 : 0) + (prune != nil ? 1 : 0) + (query != nil ? 1 : 0)
        if actionCount > 1 {
            stderr("Error: only one of a destination, --clear, --add, --remove, or --prune may be specified.\n")
            return 2
        }
        do {
            if clear {
                if FileManager.default.fileExists(atPath: path) {
                    try FileManager.default.removeItem(atPath: path)
                }
                return 0
            }
            if let dest = add {
                guard SSHDiskCache.isValidCacheKey(dest) else {
                    stderr("Error: invalid destination '\(dest)' (expected [user@]hostname[:port])\n")
                    return 2
                }
                try SSHDiskCache.add(
                    path: path,
                    key: dest,
                    version: GuiTerminfo.version(for: GuiTerminfo.bundledData()),
                    timestamp: Int64(Date().timeIntervalSince1970)
                )
                return 0
            }
            if let dest = remove {
                guard SSHDiskCache.isValidCacheKey(dest) else {
                    stderr("Error: invalid destination '\(dest)' (expected [user@]hostname[:port])\n")
                    return 2
                }
                let removed = try SSHDiskCache.remove(path: path, key: dest)
                if !removed {
                    stderr("Error: '\(dest)' is not in the cache.\n")
                    return 1
                }
                return 0
            }
            if let duration = prune {
                guard let seconds = parseDuration(duration), seconds > 0 else {
                    stderr("Error: invalid --prune duration '\(duration)'.\n")
                    return 2
                }
                let removed = try SSHDiskCache.prune(
                    path: path,
                    maxAgeSeconds: seconds,
                    now: Int64(Date().timeIntervalSince1970)
                )
                stdout("Pruned cache entries: \(removed)\n")
                return 0
            }
            let list = try SSHDiskCache.entries(path: path)
            var filtered = list
            if let query {
                guard SSHDiskCache.isValidCacheKey(query) else {
                    stderr("Error: invalid destination '\(query)' (expected [user@]hostname[:port])\n")
                    return 2
                }
                filtered = list.filter { matchesQuery(key: $0.hostname, query: query) }
                if filtered.isEmpty { return 1 }
            }
            for entry in filtered.sorted(by: { $0.hostname < $1.hostname }) {
                stdout("\(entry.hostname) \(entry.timestamp) \(entry.version)\n")
            }
            return 0
        } catch let error as SSHDiskCacheError where error == .invalidKey {
            stderr("Error: invalid destination\n")
            return 2
        } catch {
            stderr("Error: \(error)\n")
            return 1
        }
    }

    public static func matchesQuery(key: String, query: String) -> Bool {
        let keyAt = key.firstIndex(of: "@")
        let queryAt = query.firstIndex(of: "@")
        if let qAt = queryAt {
            guard let kAt = keyAt, key[..<kAt] == query[..<qAt] else { return false }
        }
        let keyHostPort = SSHDiskCache.splitHostPort(keyAt.map { String(key[key.index(after: $0)...]) } ?? key)
        let queryHostPort = SSHDiskCache.splitHostPort(queryAt.map { String(query[query.index(after: $0)...]) } ?? query)
        guard keyHostPort.host == queryHostPort.host else { return false }
        if queryAt == nil && queryHostPort.port == nil { return true }
        return (keyHostPort.port ?? "22") == (queryHostPort.port ?? "22")
    }

    private static func parseDuration(_ raw: String) -> Int64? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }
        var digits = ""
        var unit: Character = "s"
        if let last = trimmed.last, last.isLetter {
            unit = last
            digits = String(trimmed.dropLast())
        } else {
            digits = trimmed
        }
        guard let value = Int64(digits), value > 0 else { return nil }
        let multiplier: Int64
        switch unit {
        case "s": multiplier = 1
        case "m": multiplier = 60
        case "h": multiplier = 3600
        case "d": multiplier = 86400
        case "w": multiplier = 604800
        case "y": multiplier = 31536000
        default: return nil
        }
        return value * multiplier
    }
}

/// Process-wide CLI dispatch used by `AppDelegate.main` before AppKit starts.
public enum GuiCLI {
    @discardableResult
    public static func run(_ arguments: [String]) -> Int32 {
        let environment = ProcessInfo.processInfo.environment
        let writeErr: (String) -> Void = { FileHandle.standardError.write(Data($0.utf8)) }
        let writeOut: (String) -> Void = { FileHandle.standardOutput.write(Data($0.utf8)) }
        if arguments.first == "+ssh" {
            return SSHWrapper.run(
                arguments: Array(arguments.dropFirst()),
                environment: environment,
                stdinIsTTY: isatty(STDIN_FILENO) != 0,
                stderr: writeErr,
                captureRunner: SSHWrapper.defaultCaptureRunner,
                execRunner: SSHWrapper.defaultExecRunner
            )
        }
        if arguments.first == "+ssh-cache" {
            return SSHCacheCLI.run(
                arguments: Array(arguments.dropFirst()),
                environment: environment,
                stdout: writeOut,
                stderr: writeErr
            )
        }
        writeErr("Error: unknown action \(arguments.first ?? "")\n")
        return 2
    }
}

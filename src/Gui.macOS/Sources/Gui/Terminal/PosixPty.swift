import Darwin
import Foundation

public final class PosixPty: @unchecked Sendable {
    private var masterFd: Int32 = -1
    private var childPid: pid_t = -1
    private let ioQueue = DispatchQueue(label: "com.gui.mac.pty.io", qos: .userInteractive)
    private var readSource: DispatchSourceRead?
    private var closed = false
    private var _integrationInjected = false
    private let lock = NSLock()
    private let ioQueueKey = DispatchSpecificKey<Void>()

    private var _onOutput: ((Data) -> Void)?
    private var _onExit: ((Int32) -> Void)?
    public var onOutput: ((Data) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onOutput }
        set { lock.lock(); _onOutput = newValue; lock.unlock() }
    }
    public var onExit: ((Int32) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onExit }
        set { lock.lock(); _onExit = newValue; lock.unlock() }
    }
    public private(set) var executablePath: String = "/bin/zsh"

    /// Whether the last successful launch planned by `PosixPty` injected
    /// Gui's own shell prompt integration (bash/zsh/fish). This is derived
    /// from the launch plan, never from the child environment, so nested
    /// shells that inherit `GHOSTTY_SHELL_FEATURES` or user `env` overrides
    /// cannot flip it. Reset at the start of every `start`/launch.
    public var integrationInjected: Bool {
        lock.lock(); defer { lock.unlock() }
        return _integrationInjected
    }

    public init() {
        ioQueue.setSpecific(key: ioQueueKey, value: ())
    }

    deinit {
        close()
    }

    /// Drops the host callbacks before the PTY is torn down so a late read
    /// handler cannot enter a closing session.
    public func detachCallbacks() {
        lock.lock()
        _onOutput = nil
        _onExit = nil
        lock.unlock()
    }

    private func deliverOutput(_ data: Data) {
        lock.lock()
        let callback = _onOutput
        lock.unlock()
        callback?(data)
    }

    private func deliverExit(_ code: Int32) {
        lock.lock()
        let callback = _onExit
        lock.unlock()
        callback?(code)
    }

    @discardableResult
    public func start(
        command: String,
        workingDirectory: String,
        cols: UInt16,
        rows: UInt16,
        widthPx: UInt16 = 0,
        heightPx: UInt16 = 0,
        shellIntegration: String = "detect",
        shellIntegrationFeatures: ShellIntegrationFeatures = .defaults,
        term: String = "xterm-256color",
        environment: [String: String] = [:],
        initialInput: Data? = nil,
        binDirectory: String? = nil,
        terminfoDirectory: String? = nil
    ) -> Bool {
        lock.lock()
        _integrationInjected = false
        lock.unlock()
        var master: Int32 = -1
        var slave: Int32 = -1
        var slaveNameBuf = [CChar](repeating: 0, count: 1024)
        var ws = winsize(ws_row: rows, ws_col: cols, ws_xpixel: widthPx, ws_ypixel: heightPx)

        guard openpty(&master, &slave, &slaveNameBuf, nil, &ws) == 0 else {
            return false
        }
        let slavePath = String(cString: slaveNameBuf)

        let trimmedCmd = command.trimmingCharacters(in: .whitespacesAndNewlines)
        let shell = trimmedCmd.isEmpty ? (ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh") : trimmedCmd
        let argvParts = Self.splitCommand(shell)
        let execPath = argvParts.first ?? "/bin/zsh"

        let resolved = Self.resolveEnvironment(
            base: ProcessInfo.processInfo.environment,
            term: term,
            shellIntegration: shellIntegration,
            shellIntegrationFeatures: shellIntegrationFeatures,
            executablePath: execPath,
            shellArguments: Array(argvParts.dropFirst()),
            userEnvironment: environment,
            binDirectory: binDirectory,
            terminfoDirectory: terminfoDirectory
        )
        let plan = resolved.plan
        let envDict = resolved.environment
        self.executablePath = plan.executable
        let args = [plan.argv0] + plan.arguments

        let envStrings = envDict.map { "\($0.key)=\($0.value)" }

        var cArgs: [UnsafeMutablePointer<CChar>?] = args.map { strdup($0) }
        cArgs.append(nil)
        var cEnv: [UnsafeMutablePointer<CChar>?] = envStrings.map { strdup($0) }
        cEnv.append(nil)

        defer {
            for ptr in cArgs where ptr != nil { free(ptr) }
            for ptr in cEnv where ptr != nil { free(ptr) }
        }

        // Configure posix_spawn so the child starts in its own session (POSIX_SPAWN_SETSID),
        // opens the slave PTY as its controlling terminal on stdin/stdout/stderr, and chdirs cleanly.
        var fileActions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&fileActions)
        defer { posix_spawn_file_actions_destroy(&fileActions) }

        posix_spawn_file_actions_addclose(&fileActions, master)
        posix_spawn_file_actions_addclose(&fileActions, slave)
        posix_spawn_file_actions_addopen(&fileActions, STDIN_FILENO, slavePath, O_RDWR, 0)
        posix_spawn_file_actions_adddup2(&fileActions, STDIN_FILENO, STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&fileActions, STDIN_FILENO, STDERR_FILENO)
        if !workingDirectory.isEmpty {
            posix_spawn_file_actions_addchdir(&fileActions, workingDirectory)
        }

        var spawnAttr: posix_spawnattr_t?
        posix_spawnattr_init(&spawnAttr)
        defer { posix_spawnattr_destroy(&spawnAttr) }

        let flags: Int16 = Int16(POSIX_SPAWN_SETSID | POSIX_SPAWN_SETSIGDEF)
        posix_spawnattr_setflags(&spawnAttr, flags)

        var defaultSigSet = sigset_t()
        sigemptyset(&defaultSigSet)
        sigaddset(&defaultSigSet, SIGPIPE)
        sigaddset(&defaultSigSet, SIGINT)
        sigaddset(&defaultSigSet, SIGQUIT)
        sigaddset(&defaultSigSet, SIGTERM)
        sigaddset(&defaultSigSet, SIGCHLD)
        posix_spawnattr_setsigdefault(&spawnAttr, &defaultSigSet)

        var pid: pid_t = -1
        let spawnResult = posix_spawn(&pid, plan.executable, &fileActions, &spawnAttr, &cArgs, &cEnv)

        // Parent no longer needs the slave descriptor
        Darwin.close(slave)

        guard spawnResult == 0, pid > 0 else {
            Darwin.close(master)
            return false
        }

        let fdFlags = fcntl(master, F_GETFL)
        if fdFlags >= 0 {
            _ = fcntl(master, F_SETFL, fdFlags | O_NONBLOCK)
        }
        _ = fcntl(master, F_SETFD, FD_CLOEXEC)

        lock.lock()
        self.masterFd = master
        self.childPid = pid
        self.closed = false
        self._integrationInjected = plan.integrationInjected
        lock.unlock()

        startReading(fd: master, pid: pid)
        if let initialInput, !initialInput.isEmpty {
            write(initialInput)
        }
        return true
    }

    /// Builds the child environment the way Ghostty does: terminal identity
    /// variables first, then the shell integration plan, and finally the
    /// user's configured `env` overrides so they win over Gui/Ghostty values
    /// (including e.g. `ZDOTDIR`). An empty override value removes the key.
    public static func resolveEnvironment(
        base: [String: String],
        term: String,
        shellIntegration: String,
        shellIntegrationFeatures: ShellIntegrationFeatures,
        executablePath: String,
        shellArguments: [String],
        userEnvironment: [String: String],
        binDirectory: String? = nil,
        terminfoDirectory: String? = nil
    ) -> (environment: [String: String], plan: ShellLaunchPlan) {
        var envDict = base
        let resolvedBinDir = binDirectory ?? ShellIntegration.defaultBinDirectory()
        let terminfoDir = terminfoDirectory ?? ShellIntegration.defaultTerminfoDirectory()
        let requestedTerm = term.trimmingCharacters(in: .whitespacesAndNewlines)
        let wantsGhosttyTerm = requestedTerm == "xterm-ghostty" || requestedTerm == "ghostty"
        if wantsGhosttyTerm && terminfoDir == nil {
            // Ghostty falls back to xterm-256color when its terminfo database
            // is not bundled, because the remote/first-run shell could not
            // interpret xterm-ghostty.
            envDict["TERM"] = "xterm-256color"
        } else {
            envDict["TERM"] = requestedTerm.isEmpty ? "xterm-256color" : requestedTerm
        }
        if let terminfoDir {
            envDict["TERMINFO"] = terminfoDir
        }
        envDict["COLORTERM"] = "truecolor"
        envDict["TERM_PROGRAM"] = "Gui"
        envDict["TERM_PROGRAM_VERSION"] = "1.0"
        if envDict["LANG"] == nil {
            envDict["LANG"] = "en_US.UTF-8"
        }
        // Ghostty exposes its binary directory and appends it to PATH even
        // when shell integration is disabled, so `Gui` stays reachable.
        if let resolvedBinDir, !resolvedBinDir.isEmpty {
            envDict["GHOSTTY_BIN_DIR"] = resolvedBinDir
            let currentPath = envDict["PATH"] ?? ""
            if currentPath.isEmpty {
                envDict["PATH"] = resolvedBinDir
            } else if !currentPath.split(separator: ":", omittingEmptySubsequences: false)
                .contains(where: { String($0) == resolvedBinDir })
            {
                envDict["PATH"] = currentPath + ":" + resolvedBinDir
            }
        }

        let plan = ShellIntegration.plan(
            executablePath: executablePath,
            arguments: shellArguments,
            mode: shellIntegration,
            features: shellIntegrationFeatures,
            environment: envDict,
            binDir: resolvedBinDir
        )
        for (key, value) in plan.environment {
            if value.isEmpty {
                envDict.removeValue(forKey: key)
            } else {
                envDict[key] = value
            }
        }
        // Ghostty applies config `env` last (Exec.zig's env_override), so it
        // overrides both its automatic variables and shell integration env.
        for (key, value) in userEnvironment {
            if value.isEmpty {
                envDict.removeValue(forKey: key)
            } else {
                envDict[key] = value
            }
        }
        return (envDict, plan)
    }

    private func startReading(fd: Int32, pid: pid_t) {
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: ioQueue)
        var buffer = [UInt8](repeating: 0, count: 65536)

        source.setEventHandler { [weak self] in
            guard let self else { return }
            while true {
                let n = Darwin.read(fd, &buffer, buffer.count)
                if n > 0 {
                    let data = Data(bytes: buffer, count: n)
                    self.deliverOutput(data)
                } else if n == 0 {
                    self.handleEOF(pid: pid)
                    break
                } else {
                    let err = errno
                    if err == EAGAIN || err == EWOULDBLOCK {
                        break
                    }
                    self.handleEOF(pid: pid)
                    break
                }
            }
        }

        source.setCancelHandler {
            Darwin.close(fd)
        }

        lock.lock()
        self.readSource = source
        lock.unlock()
        source.resume()
    }

    private func handleEOF(pid: pid_t) {
        lock.lock()
        if closed {
            lock.unlock()
            return
        }
        closed = true
        let src = readSource
        readSource = nil
        masterFd = -1
        lock.unlock()

        src?.cancel()

        var status: Int32 = 0
        if waitpid(pid, &status, 0) < 0 {
            status = 0
        }
        let exitCode: Int32 = (status & 0x7F) == 0 ? ((status >> 8) & 0xFF) : -(status & 0x7F)
        deliverExit(exitCode)
    }

    public func write(_ data: Data) {
        guard !data.isEmpty else { return }
        lock.lock()
        let fd = masterFd
        let isClosed = closed
        lock.unlock()
        guard fd >= 0, !isClosed else { return }

        ioQueue.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let stillOpen = !self.closed && self.masterFd == fd
            self.lock.unlock()
            guard stillOpen else { return }
            data.withUnsafeBytes { rawBuf in
                guard let base = rawBuf.baseAddress else { return }
                var offset = 0
                let total = rawBuf.count
                while offset < total {
                    let written = Darwin.write(fd, base.advanced(by: offset), total - offset)
                    if written > 0 {
                        offset += written
                    } else if written < 0 && (errno == EAGAIN || errno == EINTR) {
                        usleep(500)
                    } else {
                        break
                    }
                }
            }
        }
    }

    public func write(_ bytes: [UInt8]) {
        write(Data(bytes))
    }

    public func resize(cols: UInt16, rows: UInt16, widthPx: UInt16 = 0, heightPx: UInt16 = 0) {
        lock.lock()
        let fd = masterFd
        lock.unlock()
        guard fd >= 0 else { return }
        var ws = winsize(ws_row: rows, ws_col: cols, ws_xpixel: widthPx, ws_ypixel: heightPx)
        _ = ioctl(fd, UInt(TIOCSWINSZ), &ws)
    }

    public func currentWorkingDirectory() -> String? {
        lock.lock()
        let fd = masterFd
        let rootPid = childPid
        lock.unlock()
        guard fd >= 0, rootPid > 0 else { return nil }

        let fgPid = tcgetpgrp(fd)
        let targetPid = fgPid > 0 ? fgPid : rootPid
        if let dir = Self.cwdForPid(targetPid) {
            return dir
        }
        return Self.cwdForPid(rootPid)
    }

    public var hasForegroundChild: Bool {
        lock.lock()
        let fd = masterFd
        let rootPid = childPid
        lock.unlock()
        guard fd >= 0, rootPid > 0 else { return false }
        let fg = tcgetpgrp(fd)
        return fg > 0 && fg != rootPid
    }

    /// Whether the pty is in canonical mode with echo disabled, the same
    /// termios heuristic Ghostty uses to detect password prompts.
    public var passwordInputActive: Bool {
        lock.lock()
        let fd = masterFd
        lock.unlock()
        guard fd >= 0 else { return false }
        var mode = termios()
        guard tcgetattr(fd, &mode) == 0 else { return false }
        let canonical = (mode.c_lflag & tcflag_t(ICANON)) != 0
        let echo = (mode.c_lflag & tcflag_t(ECHO)) != 0
        return canonical && !echo
    }

    public func close() {
        lock.lock()
        if closed {
            lock.unlock()
            return
        }
        closed = true
        _onOutput = nil
        _onExit = nil
        let src = readSource
        readSource = nil
        let pid = childPid
        childPid = -1
        masterFd = -1
        lock.unlock()

        src?.cancel()
        if pid > 0 {
            kill(-pid, SIGHUP)
            kill(pid, SIGHUP)
            var status: Int32 = 0
            _ = waitpid(pid, &status, WNOHANG)
        }
        // A DispatchSource.cancel() is asynchronous. Wait for the IO queue
        // (and its cancel handler that closes the descriptor) to drain before
        // callers release the terminal core or the PTY object.
        if DispatchQueue.getSpecific(key: ioQueueKey) == nil {
            ioQueue.sync {}
        }
    }

    private static func cwdForPid(_ pid: pid_t) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.stride)
        let res = proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size)
        guard res == size else { return nil }
        return withUnsafePointer(to: &info.pvi_cdir.vip_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { cStr in
                let path = String(cString: cStr)
                return path.isEmpty ? nil : path
            }
        }
    }

    private static func splitCommand(_ cmd: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inSingle = false
        var inDouble = false
        var escaping = false

        for ch in cmd {
            if escaping {
                current.append(ch)
                escaping = false
                continue
            }
            if ch == "\\" && !inSingle {
                escaping = true
                continue
            }
            if ch == "'" && !inDouble {
                inSingle.toggle()
                continue
            }
            if ch == "\"" && !inSingle {
                inDouble.toggle()
                continue
            }
            if ch.isWhitespace && !inSingle && !inDouble {
                if !current.isEmpty {
                    result.append(current)
                    current = ""
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }
}

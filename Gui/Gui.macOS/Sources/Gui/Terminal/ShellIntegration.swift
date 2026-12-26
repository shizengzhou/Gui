import Foundation

public struct ShellIntegrationFeatures: Equatable, Sendable {
    public var cursor: Bool
    public var cursorSteady: Bool
    public var title: Bool
    public var sudo: Bool
    public var sshEnv: Bool
    public var sshTerminfo: Bool
    public var path: Bool

    public static let defaults = ShellIntegrationFeatures(
        cursor: false,
        cursorSteady: false,
        title: true,
        sudo: false,
        sshEnv: false,
        sshTerminfo: false,
        path: true
    )

    public init(
        cursor: Bool = false,
        cursorSteady: Bool = false,
        title: Bool = true,
        sudo: Bool = false,
        sshEnv: Bool = false,
        sshTerminfo: Bool = false,
        path: Bool = true
    ) {
        self.cursor = cursor
        self.cursorSteady = cursorSteady
        self.title = title
        self.sudo = sudo
        self.sshEnv = sshEnv
        self.sshTerminfo = sshTerminfo
        self.path = path
    }

    public static func parse(_ value: String?) -> ShellIntegrationFeatures {
        var features = ShellIntegrationFeatures.defaults
        guard let value else { return features }
        let tokens = value.lowercased()
            .components(separatedBy: CharacterSet(charactersIn: ", \t"))
            .filter { !$0.isEmpty }
        for raw in tokens {
            if raw == "true" {
                features.cursor = true
                features.title = true
                features.sudo = true
                features.sshEnv = true
                features.sshTerminfo = true
                features.path = true
                continue
            }
            if raw == "false" {
                features.cursor = false
                features.cursorSteady = false
                features.title = false
                features.sudo = false
                features.sshEnv = false
                features.sshTerminfo = false
                features.path = false
                continue
            }
            var token = raw
            var enable = true
            if token.hasPrefix("no-") {
                enable = false
                token.removeFirst(3)
            }
            let steady = token.contains(":steady")
            if let colon = token.firstIndex(of: ":") {
                token = String(token[..<colon])
            }
            switch token {
            case "cursor":
                features.cursor = enable
                features.cursorSteady = enable && steady
            case "title":
                features.title = enable
            case "sudo":
                features.sudo = enable
            case "ssh-env":
                features.sshEnv = enable
            case "ssh-terminfo":
                features.sshTerminfo = enable
            case "path":
                features.path = enable
            default:
                break
            }
        }
        return features
    }

    /// The comma-separated feature list Ghostty exports as
    /// `GHOSTTY_SHELL_FEATURES` (`shell_integration.setupFeatures`): names
    /// sorted case-insensitively, with `cursor` carrying `:blink`/`:steady`.
    public var ghosttyFeatureString: String {
        var parts: [String] = []
        if cursor {
            parts.append(cursorSteady ? "cursor:steady" : "cursor:blink")
        }
        if path { parts.append("path") }
        if sshEnv { parts.append("ssh-env") }
        if sshTerminfo { parts.append("ssh-terminfo") }
        if sudo { parts.append("sudo") }
        if title { parts.append("title") }
        return parts.joined(separator: ",")
    }
}

public struct ShellLaunchPlan: Sendable {
    public var executable: String
    public var arguments: [String]
    public var argv0: String
    public var environment: [String: String]
    /// Whether Gui's own prompt integration hooks were actually injected for
    /// this launch. Only bash, zsh and fish install the OSC 133 prompt hooks
    /// automatically. Elvish only exposes a module that the shell does not
    /// load on its own, and nushell's module never emits OSC 133/cl=line, so
    /// neither counts as injected prompt integration. A launch that drops
    /// injection (`shell-integration=none`, a non-matching/unsupported shell,
    /// or arguments that cannot carry the integration) is also false.
    public var integrationInjected: Bool

    public init(
        executable: String,
        arguments: [String],
        argv0: String,
        environment: [String: String] = [:],
        integrationInjected: Bool = false
    ) {
        self.executable = executable
        self.arguments = arguments
        self.argv0 = argv0
        self.environment = environment
        self.integrationInjected = integrationInjected
    }
}

public enum ShellIntegration {
    public static func normalizeMode(_ value: String) -> String {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch text {
        case "", "detect", "auto", "true": return "detect"
        case "none", "false": return "none"
        case "nu", "nushell": return "nushell"
        default: return text
        }
    }

    /// Location of the running Gui executable, used for `GHOSTTY_BIN_DIR`
    /// (the `path` feature and the `+ssh` wrapper). Tests can inject a
    /// directory through `ShellIntegration.plan(binDir:)` or `GUI_BIN_DIR`.
    public static func defaultBinDirectory() -> String? {
        if let override = ProcessInfo.processInfo.environment["GUI_BIN_DIR"], !override.isEmpty {
            return override
        }
        if let url = Bundle.main.executableURL {
            let dir = url.deletingLastPathComponent().path
            if !dir.isEmpty { return dir }
        }
        return nil
    }

    /// Locates the bundled terminfo database (`terminfo/78/xterm-ghostty`
    /// and `terminfo/67/ghostty`). Search order: `GUI_TERMINFO_DIR`, the app
    /// bundle's `Contents/Resources/terminfo`, then repository checkouts
    /// around the executable and current working directory.
    public static func defaultTerminfoDirectory() -> String? {
        if let override = ProcessInfo.processInfo.environment["GUI_TERMINFO_DIR"], !override.isEmpty {
            if FileManager.default.fileExists(atPath: override) { return override }
        }
        let fm = FileManager.default
        var candidates: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("terminfo", isDirectory: true))
        }
        func walk(from start: URL) {
            var cur = start
            for _ in 0..<8 {
                candidates.append(cur.appendingPathComponent("Resources/terminfo", isDirectory: true))
                candidates.append(cur.appendingPathComponent("Gui/Gui/Assets/terminfo", isDirectory: true))
                candidates.append(cur.appendingPathComponent("Gui/Assets/terminfo", isDirectory: true))
                let parent = cur.deletingLastPathComponent()
                if parent.path == cur.path { break }
                cur = parent
            }
        }
        if let execURL = Bundle.main.executableURL {
            walk(from: execURL.deletingLastPathComponent())
        }
        walk(from: URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true))
        var seen = Set<String>()
        for url in candidates {
            let path = url.standardizedFileURL.path
            if seen.contains(path) { continue }
            seen.insert(path)
            if hasTerminfoDatabase(at: url) { return path }
        }
        return nil
    }

    private static func hasTerminfoDatabase(at dir: URL) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: dir.appendingPathComponent("78/xterm-ghostty").path)
            || fm.fileExists(atPath: dir.appendingPathComponent("67/ghostty").path)
    }

    public static func plan(
        executablePath: String,
        arguments: [String],
        mode: String,
        features: ShellIntegrationFeatures,
        environment: [String: String],
        binDir: String? = nil
    ) -> ShellLaunchPlan {
        let rawStem = shellStem(executablePath)
        let stem = canonicalShell(rawStem)
        let normalized = normalizeMode(mode)
        let supported: Set<String> = ["zsh", "bash", "fish", "elvish", "nushell"]
        let modeMatches: Bool
        if normalized == "detect" {
            modeMatches = true
        } else if normalized == stem {
            modeMatches = true
        } else if normalized == "nushell" && rawStem == "nu" {
            modeMatches = true
        } else {
            modeMatches = false
        }
        let wantsIntegration = normalized != "none" && modeMatches && supported.contains(stem)

        let baseName = URL(fileURLWithPath: executablePath).lastPathComponent
        let defaultArgv0: String
        if arguments.isEmpty {
            defaultArgv0 = "-" + baseName
        } else {
            defaultArgv0 = executablePath
        }

        guard wantsIntegration else {
            return ShellLaunchPlan(
                executable: executablePath,
                arguments: arguments,
                argv0: defaultArgv0
            )
        }

        let resolvedBinDir = binDir ?? defaultBinDirectory()
        var commonEnv = featureEnvironment(
            features: features,
            environment: environment,
            binDir: resolvedBinDir
        )
        commonEnv.removeValue(forKey: "GHOSTTY_SHELL_INTEGRATION_XDG_DIR")
        commonEnv.removeValue(forKey: "XDG_DATA_DIRS")

        switch stem {
        case "bash":
            guard bashArgumentsAllowed(arguments), let rc = writeBashRc(features) else {
                return ShellLaunchPlan(executable: executablePath, arguments: arguments, argv0: defaultArgv0)
            }
            return ShellLaunchPlan(
                executable: executablePath,
                arguments: ["--rcfile", rc, "-i"],
                argv0: "bash",
                environment: commonEnv,
                integrationInjected: true
            )

        case "zsh":
            guard shellArgumentsAllowed(arguments) else {
                return ShellLaunchPlan(executable: executablePath, arguments: arguments, argv0: defaultArgv0)
            }
            let originalZdotdir = environment["ZDOTDIR"] ?? ""
            guard let dir = writeZshDirectory(features: features, originalZdotdir: originalZdotdir) else {
                return ShellLaunchPlan(executable: executablePath, arguments: arguments, argv0: defaultArgv0)
            }
            let login = arguments.isEmpty || hasLoginFlag(arguments)
            let argv0 = login ? "-" + baseName : baseName
            var env = commonEnv
            env["ZDOTDIR"] = dir
            env["__GUI_ORIG_ZDOTDIR"] = originalZdotdir
            return ShellLaunchPlan(
                executable: executablePath,
                arguments: [],
                argv0: argv0,
                environment: env,
                integrationInjected: true
            )

        case "fish":
            guard shellArgumentsAllowed(arguments), let script = writeFishScript(features) else {
                return ShellLaunchPlan(executable: executablePath, arguments: arguments, argv0: defaultArgv0)
            }
            let login = arguments.isEmpty || hasLoginFlag(arguments)
            let argv0 = login ? "-" + baseName : baseName
            return ShellLaunchPlan(
                executable: executablePath,
                arguments: ["--init-command=source \(fishQuote(script))"],
                argv0: argv0,
                environment: commonEnv,
                integrationInjected: true
            )

        case "elvish":
            guard let root = writeElvishModule() else {
                return ShellLaunchPlan(executable: executablePath, arguments: arguments, argv0: defaultArgv0)
            }
            var env = commonEnv
            env.merge(xdgEnvironment(root: root, environment: environment)) { _, new in new }
            return ShellLaunchPlan(
                executable: executablePath,
                arguments: arguments,
                argv0: defaultArgv0,
                environment: env
            )

        case "nushell":
            // Ghostty sets up XDG_DATA_DIRS before checking the arguments, so
            // even when the command line cannot carry `--execute` the module
            // stays importable manually.
            var nushellEnv = commonEnv
            let root = writeNushellModule()
            if let root {
                nushellEnv.merge(xdgEnvironment(root: root, environment: environment)) { _, new in new }
            }
            guard let root, let newArgs = nushellArguments(arguments) else {
                return ShellLaunchPlan(
                    executable: executablePath,
                    arguments: arguments,
                    argv0: defaultArgv0,
                    environment: root == nil ? commonEnv : nushellEnv
                )
            }
            _ = root
            return ShellLaunchPlan(
                executable: executablePath,
                arguments: newArgs,
                argv0: defaultArgv0,
                environment: nushellEnv
            )

        default:
            return ShellLaunchPlan(executable: executablePath, arguments: arguments, argv0: defaultArgv0)
        }
    }

    // MARK: - Launch validation

    private static func canonicalShell(_ stem: String) -> String {
        switch stem {
        case "nu", "nushell": return "nushell"
        default: return stem
        }
    }

    private static func shellStem(_ path: String) -> String {
        var name = URL(fileURLWithPath: path).lastPathComponent.lowercased()
        if let dot = name.lastIndex(of: "."), dot != name.startIndex {
            name = String(name[..<dot])
        }
        return name
    }

    private static let benignFlags: Set<String> = ["-i", "--interactive", "-l", "--login", "-il", "-li"]

    private static func shellArgumentsAllowed(_ arguments: [String]) -> Bool {
        arguments.allSatisfy { benignFlags.contains($0) }
    }

    private static func bashArgumentsAllowed(_ arguments: [String]) -> Bool {
        arguments.allSatisfy { benignFlags.contains($0) }
    }

    private static func hasLoginFlag(_ arguments: [String]) -> Bool {
        arguments.contains { $0 == "-l" || $0 == "--login" || $0 == "-il" || $0 == "-li" }
    }

    private static func fishQuote(_ path: String) -> String {
        "'" + path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'") + "'"
    }

    /// Builds the `GHOSTTY_SHELL_FEATURES`, `GHOSTTY_BIN_DIR` and `PATH`
    /// entries every integrated shell receives.
    private static func featureEnvironment(
        features: ShellIntegrationFeatures,
        environment: [String: String],
        binDir: String?
    ) -> [String: String] {
        var env: [String: String] = [:]
        let featureString = features.ghosttyFeatureString
        if !featureString.isEmpty {
            env["GHOSTTY_SHELL_FEATURES"] = featureString
        }
        if let binDir, !binDir.isEmpty {
            env["GHOSTTY_BIN_DIR"] = binDir
            if let current = environment["PATH"], !current.isEmpty {
                if !pathListContains(current, binDir) {
                    env["PATH"] = current + ":" + binDir
                }
            } else {
                env["PATH"] = binDir
            }
        }
        return env
    }

    private static func xdgEnvironment(
        root: String,
        environment: [String: String]
    ) -> [String: String] {
        var env: [String: String] = [:]
        env["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"] = root
        var existing = environment["XDG_DATA_DIRS"] ?? ""
        if existing.isEmpty { existing = "/usr/local/share:/usr/share" }
        if pathListContains(existing, root) {
            env["XDG_DATA_DIRS"] = existing
        } else {
            env["XDG_DATA_DIRS"] = root + ":" + existing
        }
        return env
    }

    private static func pathListContains(_ list: String, _ value: String) -> Bool {
        list.split(separator: ":", omittingEmptySubsequences: false)
            .contains { String($0) == value }
    }

    private static func nushellArguments(_ arguments: [String]) -> [String]? {
        var output: [String] = ["--execute", "use ghostty *"]
        var iter = arguments.makeIterator()
        while let arg = iter.next() {
            if arg == "--command" || arg == "--lsp" {
                return nil
            } else if arg.hasPrefix("-") && !arg.hasPrefix("--") {
                if arg.contains("c") { return nil }
                output.append(arg)
            } else if arg == "-" || arg == "--" {
                output.append(arg)
                while let rest = iter.next() {
                    output.append(rest)
                }
                break
            } else {
                output.append(arg)
            }
        }
        return output
    }

    // MARK: - Script cache

    private static func cacheDirectory() -> URL? {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("gui-shell-integration", isDirectory: true)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        } catch {
            return nil
        }
    }

    private static func hash(_ text: String) -> String {
        var value: UInt32 = 2166136261
        for byte in text.utf8 {
            value ^= UInt32(byte)
            value = value &* 16777619
        }
        return String(value, radix: 16)
    }

    private static func writeScript(_ url: URL, content: String) -> Bool {
        if FileManager.default.fileExists(atPath: url.path) { return true }
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try content.write(to: url, atomically: true, encoding: .utf8)
            return true
        } catch {
            return false
        }
    }

    private static func writeTree(rootName: String, files: [(String, String)]) -> String? {
        guard let base = cacheDirectory(), let hashSource = files.first?.1 else { return nil }
        let dir = base.appendingPathComponent("\(rootName)-\(hash(hashSource))", isDirectory: true)
        for (relativePath, content) in files {
            let url = dir.appendingPathComponent(relativePath)
            if !writeScript(url, content: content) { return nil }
        }
        return dir.path
    }

    private static func flag(_ value: Bool) -> String { value ? "1" : "0" }

    // MARK: - bash

    private static func bashScript(_ features: ShellIntegrationFeatures) -> String {
        bashTemplate
            .replacingOccurrences(of: "@CURSOR@", with: flag(features.cursor))
            .replacingOccurrences(of: "@CURSOR_STEADY@", with: flag(features.cursorSteady))
            .replacingOccurrences(of: "@TITLE@", with: flag(features.title))
            .replacingOccurrences(of: "@SUDO@", with: flag(features.sudo))
            .replacingOccurrences(of: "@PATH@", with: flag(features.path))
            .replacingOccurrences(of: "@SSH_ENV@", with: flag(features.sshEnv))
            .replacingOccurrences(of: "@SSH_TERMINFO@", with: flag(features.sshTerminfo))
    }

    private static func writeBashRc(_ features: ShellIntegrationFeatures) -> String? {
        guard let base = cacheDirectory() else { return nil }
        let script = bashScript(features)
        let url = base.appendingPathComponent("bash-integration-\(hash(script)).bash")
        guard writeScript(url, content: script) else { return nil }
        return url.path
    }

    private static let bashTemplate = #"""
# Gui shell integration for bash (macOS).
# Passed to bash as --rcfile: run the login profile chain first, then install the
# OSC 133 prompt hooks and OSC 7 working-directory report.
if [ -f /etc/profile ]; then
    . /etc/profile
fi
if [ -f "$HOME/.bash_profile" ]; then
    . "$HOME/.bash_profile"
elif [ -f "$HOME/.bash_login" ]; then
    . "$HOME/.bash_login"
elif [ -f "$HOME/.profile" ]; then
    . "$HOME/.profile"
elif [ -f "$HOME/.bashrc" ]; then
    . "$HOME/.bashrc"
fi

__gui_esc=$'\e'
__gui_bel=$'\a'
__gui_cursor=@CURSOR@
__gui_cursor_steady=@CURSOR_STEADY@
__gui_title=@TITLE@
__gui_sudo=@SUDO@
__gui_path=@PATH@
__gui_ssh_env=@SSH_ENV@
__gui_ssh_terminfo=@SSH_TERMINFO@
__gui_mark='\[\e]133;B\a\]'
__gui_running=0
__gui_armed=0
__gui_use_ps0=0

__gui_cursor_seq=''
if [ "$__gui_cursor" = 1 ]; then
    if [ "$__gui_cursor_steady" = 1 ]; then __gui_cursor_seq='\e[6 q'; else __gui_cursor_seq='\e[5 q'; fi
fi

if [ -n "${BASH_VERSINFO:-}" ]; then
    if [ "${BASH_VERSINFO[0]}" -gt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 4 ]; }; then
        __gui_use_ps0=1
    fi
fi

__gui_user_prompt_count=0
__gui_user_prompt=()
case "$(declare -p PROMPT_COMMAND 2>/dev/null)" in
    'declare -a'*)
        __gui_user_prompt=("${PROMPT_COMMAND[@]}")
        __gui_user_prompt_count=${#__gui_user_prompt[@]}
        ;;
    *)
        if [ -n "${PROMPT_COMMAND:-}" ]; then
            __gui_user_prompt=("$PROMPT_COMMAND")
            __gui_user_prompt_count=1
        fi
        ;;
esac

__gui_preexec() {
    if [ "${__gui_armed:-0}" = 1 ]; then
        __gui_armed=0
        trap - DEBUG
        __gui_running=1
        if [ "$__gui_cursor" = 1 ]; then printf "$__gui_cursor_seq"; fi
        printf '%s]133;C%s' "$__gui_esc" "$__gui_bel"
    fi
}

__gui_precmd() {
    local status=$?
    trap - DEBUG
    __gui_armed=0
    if [ "${__gui_running:-0}" = 1 ]; then
        printf '%s]133;D;%s%s' "$__gui_esc" "$status" "$__gui_bel"
        __gui_running=0
    elif [ "$__gui_use_ps0" = 1 ]; then
        printf '%s]133;D;%s%s' "$__gui_esc" "$status" "$__gui_bel"
    fi
    if [ "$__gui_user_prompt_count" -gt 0 ]; then
        local __gui_i
        for ((__gui_i=0; __gui_i<__gui_user_prompt_count; __gui_i++)); do
            eval "${__gui_user_prompt[$__gui_i]}"
        done
    fi
    local __gui_dir=${PWD//[%]/%25}
    __gui_dir=${__gui_dir// /%20}
    __gui_dir=${__gui_dir//[#]/%23}
    printf '%s]7;file://%s%s%s' "$__gui_esc" "${HOSTNAME:-localhost}" "$__gui_dir" "$__gui_bel"
    if [ "$__gui_title" = 1 ]; then
        printf '%s]2;%s%s' "$__gui_esc" "$PWD" "$__gui_bel"
    fi
    printf '%s]133;A;cl=line%s' "$__gui_esc" "$__gui_bel"
    if [ "$__gui_cursor" = 1 ]; then printf "$__gui_cursor_seq"; fi
    case "$PS1" in
        *"$__gui_mark") ;;
        *) PS1="${PS1-}$__gui_mark" ;;
    esac
    if [ "$__gui_use_ps0" != 1 ]; then
        __gui_armed=1
        trap '__gui_preexec' DEBUG
    fi
}

if [ "$__gui_use_ps0" = 1 ]; then
    __gui_ps0='\[\e]133;C\a\]'
    if [ "$__gui_cursor" = 1 ]; then
        if [ "$__gui_cursor_steady" = 1 ]; then __gui_ps0='\[\e[6q\e]133;C\a\]'; else __gui_ps0='\[\e[5q\e]133;C\a\]'; fi
    fi
    PS0="${__gui_ps0}${PS0-}"
fi

PROMPT_COMMAND=__gui_precmd

# path: append Gui's binary directory so `Gui` stays reachable even if the
# user's startup files reset PATH.
if [ "$__gui_path" = 1 ] && [ -n "${GHOSTTY_BIN_DIR:-}" ]; then
    case ":$PATH:" in
        *":$GHOSTTY_BIN_DIR:"*) ;;
        *) export PATH="$PATH:$GHOSTTY_BIN_DIR" ;;
    esac
fi

# sudo: preserve TERMINFO through sudo, mirroring Ghostty's wrapper.
if [ "$__gui_sudo" = 1 ] && [ -n "${TERMINFO:-}" ]; then
    sudo() {
        builtin local __gui_arg __gui_edit=0
        for __gui_arg in "$@"; do
            if [ "$__gui_arg" = "-e" ] || [ "$__gui_arg" = "--edit" ]; then
                __gui_edit=1
                builtin break
            fi
            case "$__gui_arg" in
                -*|*=*) ;;
                *) builtin break ;;
            esac
        done
        if [ "$__gui_edit" = 1 ]; then
            builtin command sudo "$@"
        else
            builtin command sudo --preserve-env=TERMINFO "$@"
        fi
    }
fi

# ssh: wrap ssh with `Gui +ssh` and translate the feature flags.
if [ "$__gui_ssh_env" = 1 ] || [ "$__gui_ssh_terminfo" = 1 ]; then
    ssh() {
        builtin local -a __gui_flags
        __gui_flags=()
        if [ "$__gui_ssh_env" != 1 ]; then __gui_flags+=(--forward-env=false); fi
        if [ "$__gui_ssh_terminfo" != 1 ]; then __gui_flags+=(--terminfo=false); fi
        "$GHOSTTY_BIN_DIR/Gui" +ssh "${__gui_flags[@]}" -- "$@"
    }
fi
"""#

    // MARK: - zsh

    private static let zshIntegration = #"""
# Gui shell integration for zsh.
__gui_esc=$'\e'
__gui_bel=$'\a'
__gui_cursor=@CURSOR@
__gui_cursor_steady=@CURSOR_STEADY@
__gui_title=@TITLE@
__gui_sudo=@SUDO@
__gui_path=@PATH@
__gui_ssh_env=@SSH_ENV@
__gui_ssh_terminfo=@SSH_TERMINFO@
__gui_running=0
__gui_prompt_mark="%{${__gui_esc}]133;B${__gui_bel}%}"

__gui_precmd() {
    local __gui_status=$?
    if [ "${__gui_running:-0}" = 1 ]; then
        printf '%s]133;D;%s%s' "$__gui_esc" "$__gui_status" "$__gui_bel"
        __gui_running=0
    fi
    local __gui_dir=${PWD//[%]/%25}
    __gui_dir=${__gui_dir// /%20}
    __gui_dir=${__gui_dir//[#]/%23}
    printf '%s]7;file://%s%s%s' "$__gui_esc" "${HOST:-localhost}" "$__gui_dir" "$__gui_bel"
    if [ "$__gui_title" = 1 ]; then
        printf '%s]2;%s%s' "$__gui_esc" "$PWD" "$__gui_bel"
    fi
    printf '%s]133;A;cl=line%s' "$__gui_esc" "$__gui_bel"
    if [ "$__gui_cursor" = 1 ]; then
        if [ "$__gui_cursor_steady" = 1 ]; then printf '\e[6 q'; else printf '\e[5 q'; fi
    fi
    return $__gui_status
}

__gui_preexec() {
    __gui_running=1
    if [ "$__gui_cursor" = 1 ]; then
        if [ "$__gui_cursor_steady" = 1 ]; then printf '\e[6 q'; else printf '\e[5 q'; fi
    fi
    printf '%s]133;C%s' "$__gui_esc" "$__gui_bel"
}

__gui_prompt_end() {
    local __gui_status=$?
    PROMPT="${PROMPT//$__gui_prompt_mark/}"
    PROMPT="${PROMPT}${__gui_prompt_mark}"
    return $__gui_status
}

typeset -ga precmd_functions preexec_functions
precmd_functions=(__gui_precmd ${precmd_functions:#__gui_precmd})
preexec_functions=(__gui_preexec ${preexec_functions:#__gui_preexec})
precmd_functions=(${precmd_functions:#__gui_prompt_end} __gui_prompt_end)

# path: append Gui's binary directory if it isn't already present.
if [ "$__gui_path" = 1 ] && [ -n "${GHOSTTY_BIN_DIR:-}" ]; then
    case ":$PATH:" in
        *":$GHOSTTY_BIN_DIR:"*) ;;
        *) export PATH="$PATH:$GHOSTTY_BIN_DIR" ;;
    esac
fi

# sudo: preserve TERMINFO through sudo.
if [ "$__gui_sudo" = 1 ] && [ -n "${TERMINFO:-}" ]; then
    function sudo() {
        builtin local __gui_arg __gui_edit=0
        for __gui_arg in "$@"; do
            if [[ "$__gui_arg" == "-e" || "$__gui_arg" == "--edit" ]]; then
                __gui_edit=1
                builtin break
            fi
            case "$__gui_arg" in
                -*|*=*) ;;
                *) builtin break ;;
            esac
        done
        if [ "$__gui_edit" = 1 ]; then
            builtin command sudo "$@"
        else
            builtin command sudo --preserve-env=TERMINFO "$@"
        fi
    }
fi

# ssh: wrap ssh with `Gui +ssh` and translate the feature flags.
if [ "$__gui_ssh_env" = 1 ] || [ "$__gui_ssh_terminfo" = 1 ]; then
    function ssh() {
        local -a __gui_flags
        __gui_flags=()
        if [ "$__gui_ssh_env" != 1 ]; then __gui_flags+=(--forward-env=false); fi
        if [ "$__gui_ssh_terminfo" != 1 ]; then __gui_flags+=(--terminfo=false); fi
        "$GHOSTTY_BIN_DIR/Gui" +ssh "${__gui_flags[@]}" -- "$@"
    }
fi
"""#

    private static func zshIntegrationScript(_ features: ShellIntegrationFeatures) -> String {
        zshIntegration
            .replacingOccurrences(of: "@CURSOR@", with: flag(features.cursor))
            .replacingOccurrences(of: "@CURSOR_STEADY@", with: flag(features.cursorSteady))
            .replacingOccurrences(of: "@TITLE@", with: flag(features.title))
            .replacingOccurrences(of: "@SUDO@", with: flag(features.sudo))
            .replacingOccurrences(of: "@PATH@", with: flag(features.path))
            .replacingOccurrences(of: "@SSH_ENV@", with: flag(features.sshEnv))
            .replacingOccurrences(of: "@SSH_TERMINFO@", with: flag(features.sshTerminfo))
    }

    private static func writeZshDirectory(features: ShellIntegrationFeatures, originalZdotdir: String) -> String? {
        guard let base = cacheDirectory() else { return nil }
        let integration = zshIntegrationScript(features)
        let dir = base.appendingPathComponent("zsh-\(hash(integration + originalZdotdir))", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            return nil
        }
        let dirPath = dir.path
        let userDir = "${__GUI_ORIG_ZDOTDIR:-$HOME}"

        let zshenv = """
        # Gui shell integration (zsh): source the user's .zshenv, then keep ZDOTDIR here
        # for the rest of startup.
        __gui_zdotdir="\(userDir)"
        if [ -f "$__gui_zdotdir/.zshenv" ]; then
            ZDOTDIR="$__gui_zdotdir"
            . "$__gui_zdotdir/.zshenv"
        fi
        ZDOTDIR='\(shellSingleQuote(dirPath))'
        export ZDOTDIR
        """

        let zprofile = """
        __gui_zdotdir="\(userDir)"
        if [ -f "$__gui_zdotdir/.zprofile" ]; then
            ZDOTDIR="$__gui_zdotdir"
            . "$__gui_zdotdir/.zprofile"
            ZDOTDIR='\(shellSingleQuote(dirPath))'
        fi
        """

        let zshrc = """
        __gui_zdotdir="\(userDir)"
        if [ -f "$__gui_zdotdir/.zshrc" ]; then
            ZDOTDIR="$__gui_zdotdir"
            . "$__gui_zdotdir/.zshrc"
        fi
        ZDOTDIR='\(shellSingleQuote(dirPath))'
        . '\(shellSingleQuote(dirPath))/integration.zsh'
        ZDOTDIR="$__gui_zdotdir"
        export ZDOTDIR
        """

        let zlogin = """
        __gui_zdotdir="\(userDir)"
        if [ -f "$__gui_zdotdir/.zlogin" ]; then
            ZDOTDIR="$__gui_zdotdir"
            . "$__gui_zdotdir/.zlogin"
        fi
        """

        let files: [(String, String)] = [
            (".zshenv", zshenv),
            (".zprofile", zprofile),
            (".zshrc", zshrc),
            (".zlogin", zlogin),
            ("integration.zsh", integration),
        ]
        for (name, content) in files {
            if !writeScript(dir.appendingPathComponent(name), content: content) {
                return nil
            }
        }
        return dirPath
    }

    private static func shellSingleQuote(_ value: String) -> String {
        value.replacingOccurrences(of: "'", with: "'\\''")
    }

    // MARK: - fish

    private static let fishTemplate = #"""
# Gui shell integration for fish.
set -g __gui_esc (printf '\e')
set -g __gui_bel (printf '\a')
set -g __gui_cursor @CURSOR@
set -g __gui_cursor_steady @CURSOR_STEADY@
set -g __gui_title @TITLE@
set -g __gui_sudo @SUDO@
set -g __gui_path @PATH@
set -g __gui_ssh_env @SSH_ENV@
set -g __gui_ssh_terminfo @SSH_TERMINFO@
set -g __gui_running 0

function __gui_set_cursor
    if test "$__gui_cursor" = 1
        if test "$__gui_cursor_steady" = 1
            printf '\e[6 q'
        else
            printf '\e[5 q'
        end
    end
end

function __gui_preexec --on-event fish_preexec
    set -g __gui_running 1
    __gui_set_cursor
    printf '%s]133;C%s' "$__gui_esc" "$__gui_bel"
end

function __gui_restore_status
    return $argv[1]
end

functions -q __gui_original_fish_prompt; or functions -c fish_prompt __gui_original_fish_prompt

function fish_prompt
    set -l __gui_status $status
    if test "$__gui_running" = 1
        printf '%s]133;D;%s%s' "$__gui_esc" "$__gui_status" "$__gui_bel"
        set -g __gui_running 0
    end
    set -l __gui_dir (string replace -a '%' '%25' -- "$PWD")
    set __gui_dir (string replace -a ' ' '%20' -- "$__gui_dir")
    set __gui_dir (string replace -a '#' '%23' -- "$__gui_dir")
    set -l __gui_host localhost
    set -l __gui_h (hostname 2>/dev/null)
    if test -n "$__gui_h"
        set __gui_host $__gui_h
    end
    printf '%s]7;file://%s%s%s' "$__gui_esc" "$__gui_host" "$__gui_dir" "$__gui_bel"
    if test "$__gui_title" = 1
        printf '%s]2;%s%s' "$__gui_esc" "$PWD" "$__gui_bel"
    end
    printf '%s]133;A;cl=line%s' "$__gui_esc" "$__gui_bel"
    __gui_set_cursor
    __gui_restore_status $__gui_status
    if functions -q __gui_original_fish_prompt
        __gui_original_fish_prompt
    else
        printf '%s %s> ' (whoami) (prompt_pwd)
    end
    printf '%s]133;B%s' "$__gui_esc" "$__gui_bel"
end

# path: append Gui's binary directory if it isn't already present.
if test "$__gui_path" = 1; and test -n "$GHOSTTY_BIN_DIR"
    if not contains -- "$GHOSTTY_BIN_DIR" $PATH
        set -gx PATH $PATH "$GHOSTTY_BIN_DIR"
    end
end

# sudo: preserve TERMINFO through sudo when sudo is still an external file.
if test "$__gui_sudo" = 1; and test -n "$TERMINFO"; and test file = (type -t sudo 2>/dev/null; or echo "x")
    function sudo -d "Wrap sudo to preserve terminfo"
        set -l __gui_has_edit no
        for __gui_arg in $argv
            if test "$__gui_arg" = "-e"; or test "$__gui_arg" = "--edit"
                set __gui_has_edit yes
                break
            end
            if not string match -q -- '-*' "$__gui_arg"; and not string match -q -- '*=*' "$__gui_arg"
                break
            end
        end
        if test "$__gui_has_edit" = yes
            command sudo $argv
        else
            command sudo --preserve-env=TERMINFO $argv
        end
    end
end

# ssh: wrap ssh with `Gui +ssh` and translate the feature flags.
if test "$__gui_ssh_env" = 1; or test "$__gui_ssh_terminfo" = 1
    function ssh --wraps=ssh --description "SSH wrapper with Gui integration"
        set -l __gui_flags
        if test "$__gui_ssh_env" != 1
            set -a __gui_flags --forward-env=false
        end
        if test "$__gui_ssh_terminfo" != 1
            set -a __gui_flags --terminfo=false
        end
        "$GHOSTTY_BIN_DIR/Gui" +ssh $__gui_flags -- $argv
    end
end
"""#

    private static func fishScript(_ features: ShellIntegrationFeatures) -> String {
        fishTemplate
            .replacingOccurrences(of: "@CURSOR@", with: flag(features.cursor))
            .replacingOccurrences(of: "@CURSOR_STEADY@", with: flag(features.cursorSteady))
            .replacingOccurrences(of: "@TITLE@", with: flag(features.title))
            .replacingOccurrences(of: "@SUDO@", with: flag(features.sudo))
            .replacingOccurrences(of: "@PATH@", with: flag(features.path))
            .replacingOccurrences(of: "@SSH_ENV@", with: flag(features.sshEnv))
            .replacingOccurrences(of: "@SSH_TERMINFO@", with: flag(features.sshTerminfo))
    }

    private static func writeFishScript(_ features: ShellIntegrationFeatures) -> String? {
        guard let base = cacheDirectory() else { return nil }
        let script = fishScript(features)
        let url = base.appendingPathComponent("fish-integration-\(hash(script)).fish")
        guard writeScript(url, content: script) else { return nil }
        return url.path
    }

    // MARK: - elvish

    private static let elvishModule = #"""
{
  use platform
  use str

  # Clean up XDG_DATA_DIRS by removing GHOSTTY_SHELL_INTEGRATION_XDG_DIR
  if (and (has-env GHOSTTY_SHELL_INTEGRATION_XDG_DIR) (has-env XDG_DATA_DIRS)) {
    set-env XDG_DATA_DIRS (str:replace $E:GHOSTTY_SHELL_INTEGRATION_XDG_DIR":" "" $E:XDG_DATA_DIRS)
    unset-env GHOSTTY_SHELL_INTEGRATION_XDG_DIR
  }

  # List of enabled shell integration features
  var features = [(str:split ',' $E:GHOSTTY_SHELL_FEATURES)]

  # State tracking for semantic prompt sequences
  # Values: 'prompt-start', 'pre-exec', 'post-exec'
  fn set-prompt-state {|new| set-env __ghostty_prompt_state $new }

  fn mark-prompt-start {
    if (not-eq $E:__ghostty_prompt_state 'prompt-start') {
      printf "\e]133;D;aid="$pid"\a"
    }
    set-prompt-state 'prompt-start'
    printf "\e]133;A;cl=line;aid="$pid"\a"
  }

  fn mark-output-start {|_|
    set-prompt-state 'pre-exec'
    printf "\e]133;C\a"
  }

  fn mark-output-end {|cmd-info|
    set-prompt-state 'post-exec'

    var exit-status = 0

    # in case of error: retrieve exit status,
    # unless does not exist (= builtin function failure), then default to 1
    if (not-eq $nil $cmd-info[error]) {
      set exit-status = 1

      if (has-key $cmd-info[error] reason) {
        if (has-key $cmd-info[error][reason] exit-status) {
          set exit-status = $cmd-info[error][reason][exit-status]
        }
      }
    }

    printf "\e]133;D;"$exit-status";aid="$pid"\a"
  }

  # NOTE: OSC 133;B (end of prompt, start of input) cannot be reliably
  # implemented at the script level in Elvish. The prompt function's output is
  # escaped, and writing to /dev/tty has timing issues because Elvish renders
  # its prompts on a background thread. Full semantic prompt support requires a
  # native implementation: https://github.com/elves/elvish/pull/1917

  fn sudo-with-terminfo {|@args|
    var sudoedit = $false
    for arg $args {
      if (str:has-prefix $arg --) {
        if (eq $arg --edit) {
          set sudoedit = $true
          break
        }
      } elif (str:has-prefix $arg -) {
        if (str:contains (str:trim-prefix $arg -) e) {
          set sudoedit = $true
          break
        }
      } elif (not (str:contains $arg =)) {
        break
      }
    }

    if (not $sudoedit) { set args = [ --preserve-env=TERMINFO $@args ] }
    (external sudo) $@args
  }

  # SSH Integration
  #
  # Wrap `ssh` with `Gui +ssh` and translate the shell-integration
  # feature flags into command options.
  fn ssh-integration {|@args|
    var gui = $E:GHOSTTY_BIN_DIR/"Gui"
    var flags = []
    if (not (has-value $features ssh-env)) {
      set flags = (conj $flags --forward-env=false)
    }
    if (not (has-value $features ssh-terminfo)) {
      set flags = (conj $flags --terminfo=false)
    }
    $gui +ssh $@flags -- $@args
  }

  defer {
    mark-prompt-start
  }

  set edit:before-readline = (conj $edit:before-readline $mark-prompt-start~)
  set edit:after-readline  = (conj $edit:after-readline $mark-output-start~)
  set edit:after-command   = (conj $edit:after-command $mark-output-end~)

  if (str:contains $E:GHOSTTY_SHELL_FEATURES "cursor") {
    var cursor = "5"    # blinking bar
    if (has-value $features cursor:steady) {
      set cursor = "6"  # steady bar
    }

    fn beam  { printf "\e["$cursor" q" }
    fn reset { printf "\e[0 q" }
    set edit:before-readline = (conj $edit:before-readline $beam~)
    set edit:after-readline  = (conj $edit:after-readline {|_| reset })
  }
  if (and (has-value $features path) (has-env GHOSTTY_BIN_DIR)) {
    if (not (has-value $paths $E:GHOSTTY_BIN_DIR)) {
        set paths = [$@paths $E:GHOSTTY_BIN_DIR]
    }
  }
  if (and (has-value $features sudo) (not-eq "" $E:TERMINFO) (has-external sudo)) {
    edit:add-var sudo~ $sudo-with-terminfo~
  }
  if (and (str:contains $E:GHOSTTY_SHELL_FEATURES ssh-) (has-external ssh)) {
    edit:add-var ssh~ $ssh-integration~
  }

  # Report changes to the current directory.
  fn report-pwd { printf "\e]7;kitty-shell-cwd://%s%s\a" (platform:hostname) $pwd }
  set after-chdir = (conj $after-chdir {|_| report-pwd })
  report-pwd
}
"""#

    private static func writeElvishModule() -> String? {
        writeTree(
            rootName: "elvish",
            files: [("elvish/lib/ghostty-integration.elv", elvishModule)]
        )
    }

    // MARK: - nushell

    private static let nushellModule = #"""
# Gui shell integration for nushell.
# Nushell provides its own prompt/title/cursor handling; this module focuses
# on par with Ghostty's integration (path, sudo, ssh-env, ssh-terminfo) and
# does not emit OSC 133 markers itself.
export module ghostty {
  def has_feature [feature: string] {
    $feature in ($env.GHOSTTY_SHELL_FEATURES | default "" | split row ',')
  }

  # Wrap `ssh` with `Gui +ssh` and translate the shell-integration
  # feature flags into command options.
  @complete external
  export def --wrapped ssh [...args] {
    if not ((has_feature "ssh-env") or (has_feature "ssh-terminfo")) {
      ^ssh ...$args
      return
    }

    let gui = ($env.GHOSTTY_BIN_DIR? | default "") | path join "Gui"
    mut flags = []
    if not (has_feature "ssh-env") {
      $flags = ($flags ++ ["--forward-env=false"])
    }
    if not (has_feature "ssh-terminfo") {
      $flags = ($flags ++ ["--terminfo=false"])
    }
    ^$gui "+ssh" ...$flags "--" ...$args
  }

  # Wrap `sudo` to preserve Gui's TERMINFO environment variable.
  @complete external
  export def --wrapped sudo [...args] {
    mut sudo_args = $args

    if (has_feature "sudo") {
      # Extract just the sudo options (before the command)
      let sudo_options = (
        $args | take until {|arg|
          not (($arg | str starts-with "-") or ($arg | str contains "="))
        }
      )

      # Prepend TERMINFO preservation flag if not using sudoedit
      if (not ("-e" in $sudo_options or "--edit" in $sudo_options)) {
        $sudo_args = ($args | prepend "--preserve-env=TERMINFO")
      }
    }

    ^sudo ...$sudo_args
  }
}

# path: append Gui's binary directory to PATH when the feature is enabled.
if 'GHOSTTY_BIN_DIR' in $env and 'GHOSTTY_SHELL_FEATURES' in $env {
  if ('path' in ($env.GHOSTTY_SHELL_FEATURES | split row ',')) {
    let bin = $env.GHOSTTY_BIN_DIR
    let path = ($env.PATH? | default [])
    if not ($bin in $path) {
      $env.PATH = ($path ++ [$bin])
    }
  }
}

# Clean up XDG_DATA_DIRS by removing GHOSTTY_SHELL_INTEGRATION_XDG_DIR
if 'GHOSTTY_SHELL_INTEGRATION_XDG_DIR' in $env {
  if 'XDG_DATA_DIRS' in $env {
    $env.XDG_DATA_DIRS = ($env.XDG_DATA_DIRS | str replace $"($env.GHOSTTY_SHELL_INTEGRATION_XDG_DIR):" "")
  }
  hide-env GHOSTTY_SHELL_INTEGRATION_XDG_DIR
}
"""#

    private static func writeNushellModule() -> String? {
        writeTree(
            rootName: "nushell",
            files: [("nushell/vendor/autoload/ghostty.nu", nushellModule)]
        )
    }
}

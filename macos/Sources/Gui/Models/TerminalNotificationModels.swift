import Foundation

/// A terminal progress indication reported through OSC 9;4.
public enum TerminalProgressState: Int, Equatable, Sendable {
    /// Remove any visible progress indication.
    case remove = 0
    /// Show determinate progress.
    case set = 1
    /// Show a failed progress state.
    case error = 2
    /// Show indeterminate progress.
    case indeterminate = 3
    /// Show paused progress.
    case pause = 4
}

/// One progress report decoded from `GHOSTTY_TERMINAL_OPT_PROGRESS_REPORT`.
public struct TerminalProgressReport: Equatable, Sendable {
    public var state: TerminalProgressState
    /// Percentage from 0 through 100, or nil when the program omitted it.
    public var progress: Int?

    public init(state: TerminalProgressState, progress: Int? = nil) {
        self.state = state
        self.progress = progress.map { min(100, max(0, $0)) }
    }

    /// Percentage the bar should draw. A paused report without an explicit
    /// percentage is treated as complete, matching Ghostty's progress bar.
    public var displayPercent: Int? {
        if let progress { return min(100, max(0, progress)) }
        if state == .pause { return 100 }
        return nil
    }
}

/// One desktop notification decoded from `GHOSTTY_TERMINAL_OPT_DESKTOP_NOTIFICATION`
/// (OSC 9 / OSC 777).
public struct TerminalDesktopNotification: Equatable, Sendable {
    public var title: String
    public var body: String

    public init(title: String, body: String) {
        self.title = title
        self.body = body
    }
}

/// The semantic prompt steps reported by `GHOSTTY_TERMINAL_OPT_SEMANTIC_PROMPT`.
public enum TerminalSemanticPromptKind: Int, Equatable, Sendable {
    case invalid = 0
    case promptStart = 1
    case inputStart = 2
    case outputStart = 3
    case commandEnd = 4
}

/// A copied `GhosttyTerminalSemanticPrompt` event. Strings are decoded during
/// the callback because libghostty-vt only lends them for the call.
public struct TerminalSemanticPromptEvent: Equatable, Sendable {
    public var kind: TerminalSemanticPromptKind
    public var promptKind: Int
    public var hasExitCode: Bool
    public var exitCode: Int32
    public var command: String
    public var error: String

    public init(
        kind: TerminalSemanticPromptKind,
        promptKind: Int = 0,
        hasExitCode: Bool = false,
        exitCode: Int32 = 0,
        command: String = "",
        error: String = ""
    ) {
        self.kind = kind
        self.promptKind = promptKind
        self.hasExitCode = hasExitCode
        self.exitCode = exitCode
        self.command = command
        self.error = error
    }
}

/// Emitted when a shell-integrated command completes. The duration runs from
/// `OUTPUT_START` to `COMMAND_END`, matching Ghostty's `start_command` /
/// `stop_command` mapping.
public struct TerminalCommandFinishEvent: Equatable, Sendable {
    public var exitCode: Int32
    public var hasExitCode: Bool
    public var duration: GhosttyDuration
    public var command: String?
    public var error: String?

    public init(
        exitCode: Int32,
        hasExitCode: Bool,
        duration: GhosttyDuration,
        command: String?,
        error: String?
    ) {
        self.exitCode = exitCode
        self.hasExitCode = hasExitCode
        self.duration = duration
        self.command = command
        self.error = error
    }
}

/// Formats `notify-on-command-finish-action=notify` notifications with the
/// same wording and duration style as Ghostty's macOS app.
public enum CommandFinishNotification {
    public static func message(
        for event: TerminalCommandFinishEvent,
        locale: Locale = .current
    ) -> (title: String, body: String) {
        let formatted = formatDuration(event.duration, locale: locale)
        if event.hasExitCode, event.exitCode >= 0 {
            let title = event.exitCode == 0 ? "Command Succeeded" : "Command Failed"
            let body = "Command took \(formatted) and exited with code \(event.exitCode)."
            return (title, body)
        }
        return ("Command Finished", "Command took \(formatted).")
    }

    /// Mirrors Ghostty's
    /// `.formatted(.units(allowed: [.hours, .minutes, .seconds, .milliseconds], width: .abbreviated, fractionalPart: .hide))`.
    public static func formatDuration(
        _ duration: GhosttyDuration,
        locale: Locale = .current
    ) -> String {
        let nanoseconds = Int64(clamping: duration.nanoseconds)
        return Duration.nanoseconds(nanoseconds).formatted(
            .units(
                allowed: [.hours, .minutes, .seconds, .milliseconds],
                width: .abbreviated,
                fractionalPart: .hide
            )
            .locale(locale)
        )
    }
}

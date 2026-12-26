import AppKit
import Foundation

/// Injectable side effects for the bell pipeline so tests never beep, play
/// sound files or bounce the Dock icon.
public struct TerminalBellHooks {
    public var systemBeep: () -> Void
    public var playAudio: (_ path: String, _ volume: Double) -> Bool
    public var requestAttention: () -> Void

    public init(
        systemBeep: @escaping () -> Void = {},
        playAudio: @escaping (_ path: String, _ volume: Double) -> Bool = { _, _ in false },
        requestAttention: @escaping () -> Void = {}
    ) {
        self.systemBeep = systemBeep
        self.playAudio = playAudio
        self.requestAttention = requestAttention
    }

    /// Production hooks matching Ghostty's macOS AppDelegate: NSSound.beep for
    /// `system`, NSSound(contentsOfFile:byReference:) for `audio`, and
    /// `.informationalRequest` attention for `attention`.
    public static var live: TerminalBellHooks {
        TerminalBellHooks(
            systemBeep: {
                NSSound.beep()
            },
            playAudio: { path, volume in
                guard !path.isEmpty,
                      FileManager.default.isReadableFile(atPath: path),
                      let sound = NSSound(contentsOfFile: path, byReference: false)
                else { return false }
                sound.volume = Float(min(1.0, max(0.0, volume)))
                return sound.play()
            },
            requestAttention: {
                NSApp?.requestUserAttention(.informationalRequest)
            }
        )
    }

    public static let noop = TerminalBellHooks()
}

/// Applies `bell-features` effects. Persistent bell state (title prefix,
/// border, dock badge) lives on `TerminalPaneModel` / `WorkspaceStore`.
@MainActor
public final class TerminalBellController {
    public var hooks: TerminalBellHooks

    public init(hooks: TerminalBellHooks = .live) {
        self.hooks = hooks
    }

    public func perform(
        features: BellFeatures,
        audioPath: String?,
        audioVolume: Double
    ) {
        if features.system {
            hooks.systemBeep()
        }
        if features.audio, let audioPath, !audioPath.isEmpty {
            _ = hooks.playAudio(audioPath, min(1.0, max(0.0, audioVolume)))
        }
        if features.attention {
            hooks.requestAttention()
        }
    }
}

import AppKit
import Foundation

/// Selection clipboard semantics shared by mouse gestures, `select_all`, the
/// `paste_from_selection` action and the middle-click action.
///
/// Ghostty 1.4's `copy-on-select` has four modes:
/// - `none`: nothing is copied;
/// - `primary`: the selection clipboard only (on macOS this is Ghostty's
///   private `com.mitchellh.ghostty.selection` pasteboard);
/// - `clipboard`: the system clipboard only;
/// - `both`: both destinations.
public enum SelectionClipboard {
    /// Pasteboard destinations for a `copy-on-select` mode, matching Ghostty's
    /// `setSelectionAndCopy` switch.
    public static func targets(for mode: CopyOnSelect) -> [GuiClipboardLocation] {
        switch mode {
        case .none: return []
        case .primary: return [.selection]
        case .clipboard: return [.standard]
        case .both: return [.standard, .selection]
        }
    }

    /// Writes plain text to every destination in order. Returns true when at
    /// least one destination accepted the write.
    @discardableResult
    public static func write(text: String, to locations: [GuiClipboardLocation]) -> Bool {
        var wrote = false
        for location in locations {
            guard let pasteboard = GuiClipboardSupport.pasteboard(for: location) else { continue }
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            wrote = true
        }
        return wrote
    }

    /// Copies the active terminal selection according to `copy-on-select`.
    /// Ghostty's `selection-clear-on-copy` does not apply to copy-on-select.
    @discardableResult
    public static func copySelectionOnSelect(session: GhosttySession, config: GuiConfig) -> Bool {
        let destinations = targets(for: config.copyOnSelect)
        guard !destinations.isEmpty else { return false }
        guard let text = session.copySelection(trimTrailingSpaces: config.clipboardTrimTrailingSpaces) else {
            return false
        }
        return write(text: text, to: destinations)
    }

    /// Reads the selection pasteboard the way `paste_from_selection` does.
    /// Uses Ghostty's opinionated string contents so a copied file becomes its
    /// shell-escaped path.
    public static func readSelectionText() -> String? {
        guard let pasteboard = GuiClipboardSupport.pasteboard(for: .selection) else { return nil }
        return GuiClipboardSupport.opinionatedStringContents(of: pasteboard)
    }

    /// Whether the selection pasteboard has pasteable text. Used by
    /// `performable:` checks for `paste_from_selection`.
    public static func hasSelectionText() -> Bool {
        guard let text = readSelectionText() else { return false }
        return !text.isEmpty
    }

    /// Clears the private selection pasteboard (tests and explicit actions).
    public static func clearSelectionPasteboard() {
        GuiClipboardSupport.pasteboard(for: .selection)?.clearContents()
    }
}

import Foundation

/// Modifier keys a link rule can require (`mods` in Ghostty's
/// `input.Link.Highlight`). Mirrors `input.key_mods.Mods` binding keys.
public struct LinkMods: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let shift = LinkMods(rawValue: 1 << 0)
    public static let ctrl = LinkMods(rawValue: 1 << 1)
    public static let alt = LinkMods(rawValue: 1 << 2)
    public static let superMod = LinkMods(rawValue: 1 << 3)
    /// Ghostty's `cmd`/`super` alias on macOS.
    public static let cmd = LinkMods.superMod

    public static func parse(_ raw: String) -> LinkMods? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return [] }
        var mods: LinkMods = []
        let tokens = trimmed.components(separatedBy: CharacterSet(charactersIn: "+, \t"))
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return [] }
        for token in tokens {
            switch token {
            case "cmd", "command", "super": mods.insert(.superMod)
            case "ctrl", "control": mods.insert(.ctrl)
            case "alt", "opt", "option": mods.insert(.alt)
            case "shift": mods.insert(.shift)
            default: return nil
            }
        }
        return mods
    }

    public var configValue: String {
        var parts: [String] = []
        if contains(.shift) { parts.append("shift") }
        if contains(.ctrl) { parts.append("ctrl") }
        if contains(.alt) { parts.append("alt") }
        if contains(.superMod) { parts.append("cmd") }
        return parts.joined(separator: "+")
    }
}

/// When a link is highlighted (and therefore clickable), matching Ghostty's
/// `input.Link.Highlight`.
public enum LinkHighlight: Equatable, Sendable {
    case always
    case hover
    case alwaysMods(LinkMods)
    case hoverMods(LinkMods)

    /// Ghostty's default URL rule uses `ctrlOrSuper`, which is Super (Command)
    /// on macOS.
    public static let defaultURL: LinkHighlight = .hoverMods(.superMod)
    /// Default for a configured `link` rule when `highlight` is omitted; it
    /// keeps the command-hover behaviour of Ghostty's default URL rule.
    public static let defaultRule: LinkHighlight = .hoverMods(.superMod)

    public static func parse(_ raw: String) -> LinkHighlight? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch trimmed {
        case "always":
            return .always
        case "hover":
            return .hover
        default:
            break
        }
        if trimmed.hasPrefix("always_mods:") {
            let modsText = String(trimmed.dropFirst("always_mods:".count))
            guard let mods = LinkMods.parse(modsText) else { return nil }
            return .alwaysMods(mods)
        }
        if trimmed.hasPrefix("hover_mods:") {
            let modsText = String(trimmed.dropFirst("hover_mods:".count))
            guard let mods = LinkMods.parse(modsText) else { return nil }
            return .hoverMods(mods)
        }
        return nil
    }

    public var configValue: String {
        switch self {
        case .always: return "always"
        case .hover: return "hover"
        case .alwaysMods(let mods): return "always_mods:\(mods.configValue)"
        case .hoverMods(let mods): return "hover_mods:\(mods.configValue)"
        }
    }

    /// Whether a link with this highlight is eligible at the current mouse
    /// modifiers. `nil` mods means "ignore modifier requirements", which is
    /// Ghostty's double-click link detection mode (`linkAtPin(pin, null)`).
    public func matches(mods: LinkMods?) -> Bool {
        guard let mods else { return true }
        switch self {
        case .always, .hover:
            return true
        case .alwaysMods(let required), .hoverMods(let required):
            return mods == required
        }
    }
}

/// Action triggered by clicking a link. Ghostty's `input.Link.Action` only
/// defines `open` (plus internal `_open_osc8`); the copy actions are Gui
/// extensions wired to the existing `copy_url_to_clipboard` behaviour.
public enum LinkAction: Equatable, Sendable {
    case open
    case copyURLToClipboard
    case copyToClipboard

    public static func parse(_ raw: String) -> LinkAction? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "open": return .open
        case "copy_url_to_clipboard": return .copyURLToClipboard
        case "copy_to_clipboard": return .copyToClipboard
        default: return nil
        }
    }

    public var configValue: String {
        switch self {
        case .open: return "open"
        case .copyURLToClipboard: return "copy_url_to_clipboard"
        case .copyToClipboard: return "copy_to_clipboard"
        }
    }
}

public struct LinkRuleParseError: Error, Equatable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }
}

/// One configured `link` rule:
///
///     link = regex:"BUG-[0-9]+",action:open,highlight:hover_mods:cmd
///
/// Fields are comma-separated `key:value` or `key=value` pairs. Values may be
/// enclosed in double quotes and use Zig string-literal escapes, exactly like
/// Ghostty's other CLI-style config entries.
public struct LinkRule: Equatable, Sendable {
    public var regex: String
    public var action: LinkAction
    public var highlight: LinkHighlight

    public init(
        regex: String,
        action: LinkAction = .open,
        highlight: LinkHighlight = .defaultRule
    ) {
        self.regex = regex
        self.action = action
        self.highlight = highlight
    }

    public static func parse(_ raw: String) -> Result<LinkRule, LinkRuleParseError> {
        let fields: [String]
        switch splitFields(raw) {
        case .success(let result):
            fields = result
        case .failure(let error):
            return .failure(error)
        }
        var regex: String? = nil
        var action: LinkAction = .open
        var highlight: LinkHighlight = .defaultRule
        for field in fields {
            let trimmed = field.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            guard let sepIndex = trimmed.firstIndex(where: { $0 == ":" || $0 == "=" }) else {
                return .failure(LinkRuleParseError("field \"\(trimmed)\" must be key:value or key=value"))
            }
            let key = String(trimmed[..<sepIndex]).trimmingCharacters(in: .whitespaces).lowercased()
            let rawValue = String(trimmed[trimmed.index(after: sepIndex)...])
            let value: String
            switch parseValue(rawValue) {
            case .success(let parsed):
                value = parsed
            case .failure(let error):
                return .failure(error)
            }
            switch key {
            case "regex":
                guard !value.isEmpty else {
                    return .failure(LinkRuleParseError("regex must not be empty"))
                }
                do {
                    _ = try NSRegularExpression(pattern: value)
                } catch {
                    return .failure(LinkRuleParseError("invalid regex \"\(value)\": \(error.localizedDescription)"))
                }
                regex = value
            case "action":
                guard let parsed = LinkAction.parse(value) else {
                    return .failure(LinkRuleParseError("unsupported action \"\(value)\": expected open, copy_url_to_clipboard, or copy_to_clipboard"))
                }
                action = parsed
            case "highlight":
                guard let parsed = LinkHighlight.parse(value) else {
                    return .failure(LinkRuleParseError("invalid highlight \"\(value)\": expected always, hover, always_mods:<mods>, or hover_mods:<mods>"))
                }
                highlight = parsed
            default:
                return .failure(LinkRuleParseError("unknown link field \"\(key)\""))
            }
        }
        guard let regex else {
            return .failure(LinkRuleParseError("missing required \"regex\" field"))
        }
        return .success(LinkRule(regex: regex, action: action, highlight: highlight))
    }

    /// Splits on commas outside double quotes; `\,` outside quotes also
    /// yields a literal comma.
    private static func splitFields(_ raw: String) -> Result<[String], LinkRuleParseError> {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        var escaped = false
        for ch in raw {
            if escaped {
                current.append(ch)
                escaped = false
                continue
            }
            if inQuotes && ch == "\\" {
                current.append(ch)
                escaped = true
                continue
            }
            if ch == "\"" {
                inQuotes.toggle()
                current.append(ch)
                continue
            }
            if !inQuotes && ch == "\\" {
                current.append(ch)
                escaped = true
                continue
            }
            if ch == "," && !inQuotes {
                fields.append(current)
                current = ""
                continue
            }
            current.append(ch)
        }
        if escaped { current.append("\\") }
        if inQuotes {
            return .failure(LinkRuleParseError("unterminated double quote in link rule"))
        }
        fields.append(current)
        var cleaned: [String] = []
        for field in fields {
            // A `\,` written without quotes is a literal comma in the value.
            var out = ""
            var iterator = field.makeIterator()
            var pending: Character? = nil
            while let ch = pending ?? iterator.next() {
                pending = nil
                if ch == "\\", let next = iterator.next() {
                    if next == "," {
                        out.append(",")
                    } else {
                        out.append(ch)
                        out.append(next)
                    }
                } else {
                    out.append(ch)
                }
            }
            cleaned.append(out)
        }
        return .success(cleaned)
    }

    private static func parseValue(_ raw: String) -> Result<String, LinkRuleParseError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("\"") else {
            return .success(trimmed)
        }
        var out = ""
        var escaped = false
        var ended = false
        var iterator = trimmed.dropFirst().makeIterator()
        var trailing = ""
        while let ch = iterator.next() {
            if ended {
                trailing.append(ch)
                continue
            }
            if escaped {
                out.append("\\")
                out.append(ch)
                escaped = false
                continue
            }
            if ch == "\\" {
                escaped = true
                continue
            }
            if ch == "\"" {
                ended = true
                continue
            }
            out.append(ch)
        }
        if escaped { out.append("\\") }
        guard ended else {
            return .failure(LinkRuleParseError("unterminated double quote in link value"))
        }
        guard trailing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(LinkRuleParseError("unexpected text after quoted link value: \"\(trailing)\""))
        }
        switch GhosttyConfigString.parseString(out) {
        case .success(let decoded):
            return .success(decoded)
        case .failure:
            return .failure(LinkRuleParseError("invalid string escape in link value"))
        }
    }
}

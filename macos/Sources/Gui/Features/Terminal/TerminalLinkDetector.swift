import Foundation

enum LinkMatchKind: Equatable, Sendable {
    case url
    case path
    case custom
    case osc8
}

/// Maps a URL/path/rule match in a row's cell text to the set of cells it
/// covers. Ghostty highlights the hovered link's cells inside the renderer;
/// this helper turns a match range into row-local cell keys.
///
/// The default URL+path grammar is a direct port of Ghostty's
/// `src/config/url.zig` (`regex`), so the default matcher recognises the same
/// scheme URLs, IPv6 URLs, absolute/dot-relative/bare-relative file paths,
/// paths with spaces and trailing punctuation rules.
enum TerminalLinkDetector {
    struct Match: Equatable, Sendable {
        /// Raw matched text, or the OSC 8 URI for hyperlinks.
        let text: String
        let cells: Set<Int> // row * 65536 + col
        let isOSC8: Bool
        let kind: LinkMatchKind
        let action: LinkAction

        /// Backwards-compatible accessor: previews and copy_url_to_clipboard
        /// use the raw matched text / URI.
        var url: String { text }
        var isPath: Bool { kind == .path }
        var isURL: Bool { kind == .url || kind == .osc8 }

        init(
            text: String,
            cells: Set<Int>,
            isOSC8: Bool = false,
            kind: LinkMatchKind = .custom,
            action: LinkAction = .open
        ) {
            self.text = text
            self.cells = cells
            self.isOSC8 = isOSC8
            self.kind = kind
            self.action = action
        }

        init(url: String, cells: Set<Int>, isOSC8: Bool = false) {
            self.init(
                text: url,
                cells: cells,
                isOSC8: isOSC8,
                kind: isOSC8 ? .osc8 : TerminalLinkDetector.classifyText(url),
                action: .open
            )
        }
    }

    // MARK: - Ghostty default URL/path regex (src/config/url.zig)

    private static let urlSchemes =
        "https?://|mailto:|ftp://|file:|ssh:|git://|ssh://|tel:|magnet:|ipfs://|ipns://|gemini://|gopher://|news:"
    private static let ipv6UrlPattern =
        #"(?:\[[:0-9a-fA-F]+(?:[:0-9a-fA-F]*)+\](?::[0-9]+)?)"#
    private static let schemeUrlChars =
        #"[\w\-.~:/?#@!$&*+,;=%]"#
    private static let pathChars =
        #"[\w\-.~:\/?#@!$&*+;=%]"#
    private static let optionalBracketedWordSuffix =
        #"(?:[\(\[]\w*[\)\]])?"#
    private static let noTrailingPunctuation =
        #"(?<![,.])"#
    private static let noTrailingPathPunctuation =
        #"(?:(?<![:.;!?])|(?<=\/\.)(?!\.)|(?<=\/\.\.)(?!\.))"#
    private static let dottedPathLookahead =
        #"(?=[\w\-.~:\/?#@!$&*+;=%]*\.)"#
    private static let bareDottedPathLookahead =
        #"(?=[\w\-.~:\/?#@!$&*+;=%]*\.[\w\-.~:\/?#@!$&*+;=%])"#
    private static let nonDottedPathLookahead =
        #"(?![\w\-.~:\/?#@!$&*+;=%]*\.)"#
    private static let dottedPathSpaceSegments =
        #"(?:(?<![:;!?]) (?!\w+:\/\/)(?!\.{0,2}\/)(?!~\/)[\w\-.~:\/?#@!$&*+;=%]*[\/.])*"#
    private static let anyPathSpaceSegments =
        #"(?:(?<![:;!?]) (?!\w+:\/\/)(?!\.{0,2}\/)(?!~\/)[\w\-.~:\/?#@!$&*+;=%]+)*"#
    private static let rootedOrRelativePathPrefix =
        #"(?:\.\.\/|\.\/|(?<!\w)~\/|(?:[\w][\w\-.]*\/)*(?<!\w)\$[A-Za-z_]\w*\/|\.[\w][\w\-.]*\/|(?<![\w~\/])\/(?!\/))"#
    // Ghostty uses `(?<!\$\d*)`; ICU rejects variable-length lookbehind, and
    // `(?<!\$)` has the same effect for `$10/bar` because the `$VAR/` rooted
    // branch handles real variable paths first.
    private static let bareRelativePathPrefix =
        #"(?<!\$)(?<!\w)[\w][\w\-.]*\/"#

    private static let schemeURLBranch: String = {
        "(?:" + urlSchemes + ")"
            + "(?:" + ipv6UrlPattern + "|" + schemeUrlChars + "+" + optionalBracketedWordSuffix + ")+"
            + noTrailingPunctuation
    }()

    private static let wwwURLBranch: String = {
        #"(?<!\w)www\.[\w\-.~:\/?#@!$&*+,;=%]+"# + noTrailingPunctuation
    }()

    private static let rootedOrRelativePathBranch: String = {
        rootedOrRelativePathPrefix
            + "(?:"
            + dottedPathLookahead + pathChars + "+" + dottedPathSpaceSegments + noTrailingPathPunctuation
            + "|"
            + nonDottedPathLookahead + pathChars + "+" + anyPathSpaceSegments + noTrailingPathPunctuation
            + ")"
    }()

    private static let bareRelativePathBranch: String = {
        bareDottedPathLookahead + bareRelativePathPrefix + pathChars + "+" + noTrailingPathPunctuation
    }()

    static let defaultPattern: String =
        schemeURLBranch + "|" + wwwURLBranch + "|" + rootedOrRelativePathBranch + "|" + bareRelativePathBranch

    private static let schemePrefixRegex: NSRegularExpression? = {
        try? NSRegularExpression(pattern: "^(?:" + urlSchemes + ")")
    }()

    // MARK: - Regex cache

    private static let cacheLock = NSLock()
    private static var regexCache: [String: NSRegularExpression] = [:]

    private static func compiled(_ pattern: String) -> NSRegularExpression? {
        cacheLock.lock()
        if let cached = regexCache[pattern] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        cacheLock.lock()
        regexCache[pattern] = regex
        cacheLock.unlock()
        return regex
    }

    private static func defaultRegex() -> NSRegularExpression? {
        compiled(defaultPattern)
    }

    // MARK: - Classification

    static func classifyText(_ text: String) -> LinkMatchKind {
        if isURLText(text) { return .url }
        if looksLikePath(text) { return .path }
        return .custom
    }

    static func isURLText(_ text: String) -> Bool {
        if text.lowercased().hasPrefix("www.") { return true }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return schemePrefixRegex?.firstMatch(in: text, range: range) != nil
    }

    private static func looksLikePath(_ text: String) -> Bool {
        if text.hasPrefix("/") || text.hasPrefix("./") || text.hasPrefix("../") || text.hasPrefix("~/") {
            return true
        }
        return text.contains("/")
    }

    // MARK: - Matching

    /// Legacy single-match API for the default URL/path matcher (unconditional
    /// modifiers, used by tests and non-modifier callers).
    static func urlMatch(cells: [String], row: Int, hoverCol: Int) -> Match? {
        guard let info = prepareLine(cells: cells, hoverCol: hoverCol) else { return nil }
        guard let regex = defaultRegex(),
              let found = firstMatch(in: info, regex: regex, row: row)
        else { return nil }
        return Match(
            text: found.text,
            cells: found.cells,
            isOSC8: false,
            kind: classifyText(found.text),
            action: .open
        )
    }

    /// Ghostty's `linkAtPos` checks OSC 8 hyperlinks before configured links,
    /// but only when the mouse modifiers equal ctrlOrSuper (.superMod on
    /// macOS). `mods == nil` is the double-click path, which accepts the
    /// hyperlink under the pointer regardless of modifiers.
    static func osc8Match(
        hyperlink: (uri: String, cells: Set<Int>)?,
        linkOsc8: Bool,
        mods: LinkMods?
    ) -> Match? {
        guard linkOsc8, let hyperlink else { return nil }
        guard mods == nil || mods == .superMod else { return nil }
        return Match(
            text: hyperlink.uri,
            cells: hyperlink.cells,
            isOSC8: true,
            kind: .osc8,
            action: .open
        )
    }

    /// Finds the link at `hoverCol` following Ghostty's priority:
    /// configured `link` rules in configuration order (earlier rules win),
    /// then the default URL/path rule when `link-url` is enabled.
    ///
    /// `mods == nil` ignores highlight modifier requirements, matching
    /// Ghostty's `linkAtPin(pin, null)` double-click link detection.
    static func match(
        cells: [String],
        row: Int,
        hoverCol: Int,
        mods: LinkMods?,
        rules: [LinkRule],
        linkUrl: Bool
    ) -> Match? {
        guard let info = prepareLine(cells: cells, hoverCol: hoverCol) else { return nil }

        for rule in rules {
            guard rule.highlight.matches(mods: mods) else { continue }
            guard let regex = compiled(rule.regex) else { continue }
            guard let found = firstMatch(in: info, regex: regex, row: row) else { continue }
            let kind = classifyText(found.text)
            return Match(
                text: found.text,
                cells: found.cells,
                isOSC8: false,
                kind: kind,
                action: rule.action
            )
        }

        if linkUrl, LinkHighlight.defaultURL.matches(mods: mods) {
            guard let regex = defaultRegex(),
                  let found = firstMatch(in: info, regex: regex, row: row)
            else { return nil }
            return Match(
                text: found.text,
                cells: found.cells,
                isOSC8: false,
                kind: classifyText(found.text),
                action: .open
            )
        }
        return nil
    }

    private struct LineInfo {
        let nsLine: NSString
        let starts: [Int]
        let lengths: [Int]
        let hoverKey: Int
    }

    // A viewport row is at most a few thousand cells; cap pathological lines
    // so a crafted row cannot stall the pointer on regex backtracking.
    private static let maxLineUTF16Length = 32768

    private static func prepareLine(cells: [String], hoverCol: Int) -> LineInfo? {
        guard !cells.isEmpty, hoverCol >= 0, hoverCol < cells.count else { return nil }
        let line = cells.joined()
        let nsLine = line as NSString
        guard nsLine.length > 0, nsLine.length <= maxLineUTF16Length else { return nil }
        var starts: [Int] = []
        var lengths: [Int] = []
        starts.reserveCapacity(cells.count)
        lengths.reserveCapacity(cells.count)
        var offset = 0
        for text in cells {
            let length = (text as NSString).length
            starts.append(offset)
            lengths.append(length)
            offset += length
        }
        return LineInfo(
            nsLine: nsLine,
            starts: starts,
            lengths: lengths,
            hoverKey: hoverCol
        )
    }

    private static func firstMatch(
        in info: LineInfo,
        regex: NSRegularExpression,
        row: Int
    ) -> (text: String, cells: Set<Int>)? {
        let full = NSRange(location: 0, length: info.nsLine.length)
        let results = regex.matches(in: info.nsLine as String, options: [], range: full)
        for result in results {
            let matchStart = result.range.location
            let matchEnd = matchStart + result.range.length
            guard result.range.length > 0 else { continue }
            var rowCells = Set<Int>()
            for col in info.starts.indices {
                let length = max(1, info.lengths[col])
                let start = info.starts[col]
                let end = start + length
                if start < matchEnd && end > matchStart {
                    rowCells.insert(row * 65536 + col)
                }
            }
            guard rowCells.contains(row * 65536 + info.hoverKey) else { continue }
            let text = info.nsLine.substring(with: result.range)
            return (text, rowCells)
        }
        return nil
    }
}

/// Path resolution and opening semantics ported from Ghostty's
/// `Surface.resolvePathForOpening` and macOS `Ghostty.App.openURL`.
public enum TerminalLinkPath {
    /// Resolves a relative path match against the terminal's working
    /// directory and returns it only when it exists; `nil` otherwise (which
    /// is also what an already-absolute path returns). This mirrors
    /// Ghostty's `resolvePathForOpening`.
    public static func resolveForOpening(_ text: String, workingDirectory: String) -> String? {
        guard !text.isEmpty, !text.hasPrefix("/") else { return nil }
        guard !workingDirectory.isEmpty else { return nil }
        let base = URL(fileURLWithPath: workingDirectory, isDirectory: true)
        let resolved = base.appendingPathComponent(text).standardizedFileURL.path
        if FileManager.default.fileExists(atPath: resolved) {
            return resolved
        }
        return nil
    }

    /// Expands `~` like Ghostty's macOS opener (NSString.standardizingPath).
    public static func expandedPath(_ text: String) -> String {
        (text as NSString).expandingTildeInPath
    }

    /// Computes the URL Ghostty would ask the system opener to open:
    /// scheme URLs pass through; `www.` gets `https://`; relative paths are
    /// resolved against the terminal pwd only when they exist, everything
    /// else is opened as the raw path (with `~` expanded).
    public static func openURL(for text: String, workingDirectory: String) -> URL? {
        if text.lowercased().hasPrefix("www.") {
            return URL(string: "https://" + text)
        }
        if let candidate = URL(string: text), candidate.scheme != nil {
            return candidate
        }
        let target: String
        if let resolved = resolveForOpening(text, workingDirectory: workingDirectory) {
            target = resolved
        } else {
            target = expandedPath(text)
        }
        return URL(fileURLWithPath: target)
    }
}

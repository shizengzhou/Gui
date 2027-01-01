import Foundation

/// Ghostty 1.4 `CopyOnSelect` (`copy-on-select`). `primary` writes the
/// selection clipboard (the private selection pasteboard on macOS), `clipboard`
/// writes the system pasteboard, and `both` writes both. The Ghostty default on
/// macOS is `primary`.
public enum CopyOnSelect: String, CaseIterable, Equatable, Hashable, Sendable {
    case none
    case primary
    case clipboard
    case both

    /// Ghostty compatibility aliases: `true` maps to `primary` on macOS and
    /// `false` maps to `none`.
    public static func parse(_ raw: String) -> CopyOnSelect? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "true":
            return CopyOnSelect.primary
        case "false":
            return CopyOnSelect.none
        case "none":
            return CopyOnSelect.none
        case "primary":
            return CopyOnSelect.primary
        case "clipboard":
            return CopyOnSelect.clipboard
        case "both":
            return CopyOnSelect.both
        default:
            return nil
        }
    }

    public var configValue: String { rawValue }
}

/// Ghostty's `LinkPreviews` enum (`link-previews`).
public enum LinkPreviewsOption: String, CaseIterable, Sendable {
    case off = "false"
    case on = "true"
    case osc8

    public func showsPreview(isOSC8: Bool) -> Bool {
        switch self {
        case .off: return false
        case .on: return true
        case .osc8: return isOSC8
        }
    }
}

public enum NotifyOnCommandFinish: String, CaseIterable, Sendable {
    case never
    case unfocused
    case always
}

/// Ghostty's `notify-on-command-finish-action` packed struct.
public struct NotifyOnCommandFinishAction: Equatable, Sendable {
    public var bell: Bool
    public var notify: Bool

    public init(bell: Bool = true, notify: Bool = false) {
        self.bell = bell
        self.notify = notify
    }

    /// Parses Ghostty's packed struct syntax: `bell`, `no-bell`, `notify`,
    /// comma-separated combinations, and the boolean shorthands that turn
    /// every field on or off.
    public static func parse(_ raw: String) -> Result<NotifyOnCommandFinishAction, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .success(NotifyOnCommandFinishAction()) }
        if let flag = strictBool(trimmed) {
            return .success(NotifyOnCommandFinishAction(bell: flag, notify: flag))
        }
        var action = NotifyOnCommandFinishAction()
        for part in trimmed.split(separator: ",", omittingEmptySubsequences: false) {
            var token = part.trimmingCharacters(in: .whitespaces)
            var enabled = true
            if token.hasPrefix("no-") {
                enabled = false
                token.removeFirst(3)
            }
            switch token {
            case "bell": action.bell = enabled
            case "notify": action.notify = enabled
            default: return .failure(.invalid)
            }
        }
        return .success(action)
    }
}

/// Ghostty's `bell-features` packed struct.
public struct BellFeatures: Equatable, Sendable {
    public var system: Bool
    public var audio: Bool
    public var attention: Bool
    public var title: Bool
    public var border: Bool

    public init(
        system: Bool = false,
        audio: Bool = false,
        attention: Bool = true,
        title: Bool = true,
        border: Bool = false
    ) {
        self.system = system
        self.audio = audio
        self.attention = attention
        self.title = title
        self.border = border
    }

    public static func parse(_ raw: String) -> Result<BellFeatures, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .success(BellFeatures()) }
        if let flag = strictBool(trimmed) {
            return .success(BellFeatures(system: flag, audio: flag, attention: flag, title: flag, border: flag))
        }
        var features = BellFeatures()
        for part in trimmed.split(separator: ",", omittingEmptySubsequences: false) {
            var token = part.trimmingCharacters(in: .whitespaces).lowercased()
            var enabled = true
            if token.hasPrefix("no-") {
                enabled = false
                token.removeFirst(3)
            }
            switch token {
            case "system": features.system = enabled
            case "audio": features.audio = enabled
            case "attention": features.attention = enabled
            case "title": features.title = enabled
            case "border": features.border = enabled
            default: return .failure(.invalid)
            }
        }
        return .success(features)
    }

    /// Serializes the feature set into a comma-separated list that round-trips
    /// through `parse`. Every field is represented explicitly with its
    /// `no-` form when disabled so defaults are not silently reintroduced.
    public func serialized() -> String {
        let pairs: [(String, Bool)] = [
            ("audio", audio),
            ("title", title),
            ("border", border),
            ("attention", attention),
            ("system", system),
        ]
        return pairs.map { $0.1 ? $0.0 : "no-\($0.0)" }.joined(separator: ",")
    }
}

public enum ConfigValueError: Error, Equatable {
    case invalid
    case invalidEscape
    case outOfRange
    case valueRequired
}

func strictBool(_ raw: String) -> Bool? {
    switch raw.trimmingCharacters(in: .whitespacesAndNewlines) {
    case "1", "t", "T", "true", "yes", "on": return true
    case "0", "f", "F", "false", "no", "off": return false
    default: return nil
    }
}

/// Ghostty's `Duration` (`notify-on-command-finish-after` and friends),
/// stored as nanoseconds to match the Zig `u64` implementation.
public struct GhosttyDuration: Equatable, Sendable {
    public var nanoseconds: UInt64

    public static let max = GhosttyDuration(nanoseconds: UInt64.max)
    public static let defaultNotifyAfter = GhosttyDuration(nanoseconds: 5_000_000_000)

    public init(nanoseconds: UInt64 = 0) {
        self.nanoseconds = nanoseconds
    }

    public static func seconds(_ value: Double) -> GhosttyDuration {
        GhosttyDuration(nanoseconds: UInt64(Swift.max(0, value) * 1_000_000_000))
    }

    public static func milliseconds(_ value: UInt64) -> GhosttyDuration {
        GhosttyDuration(nanoseconds: value &* 1_000_000)
    }

    private static let units: [(name: String, factor: UInt64)] = [
        ("y", 365 * 86_400 * 1_000_000_000),
        ("w", 7 * 86_400 * 1_000_000_000),
        ("d", 86_400 * 1_000_000_000),
        ("h", 3_600 * 1_000_000_000),
        ("m", 60 * 1_000_000_000),
        ("s", 1_000_000_000),
        ("ms", 1_000_000),
        ("µs", 1_000),
        ("us", 1_000),
        ("ns", 1),
    ]

    /// Parses Ghostty's duration syntax. Returns nil on malformed input.
    /// Overflowing components saturate to `UInt64.max`, matching Ghostty's
    /// "clamp to the maximum value" behavior.
    public static func parse(_ raw: String) -> GhosttyDuration? {
        let bytes = Array(raw.utf8)
        var i = 0

        func skipWhitespace() {
            while i < bytes.count, isASCIIWhitespace(bytes[i]) { i += 1 }
        }
        func parseUInt(_ slice: ArraySlice<UInt8>) -> UInt64? {
            guard !slice.isEmpty else { return nil }
            var value: UInt64 = 0
            for byte in slice {
                guard byte >= 48, byte <= 57 else { return nil }
                let (multiplied, overflow1) = value.multipliedReportingOverflow(by: 10)
                if overflow1 { return nil }
                let (added, overflow2) = multiplied.addingReportingOverflow(UInt64(byte - 48))
                if overflow2 { return nil }
                value = added
            }
            return value
        }

        var total: UInt64?
        while i < bytes.count {
            skipWhitespace()
            if i >= bytes.count { break }

            let numberStart = i
            while i < bytes.count, bytes[i] >= 48, bytes[i] <= 57 { i += 1 }
            guard i > numberStart,
                  let number = parseUInt(bytes[numberStart..<i])
            else { return nil }

            skipWhitespace()
            if i >= bytes.count {
                if number == 0 {
                    total = 0
                    break
                }
                return nil
            }

            // Find the longest matching unit at the current position.
            var matched: (factor: UInt64, length: Int)?
            for unit in units {
                let unitBytes = Array(unit.name.utf8)
                if i + unitBytes.count <= bytes.count,
                   Array(bytes[i..<(i + unitBytes.count)]) == unitBytes
                {
                    if matched == nil || unitBytes.count > matched!.length {
                        matched = (unit.factor, unitBytes.count)
                    }
                }
            }
            guard let matched else { return nil }
            i += matched.length

            let (product, overflow) = number.multipliedReportingOverflow(by: matched.factor)
            let diff = overflow ? UInt64.max : product
            let (sum, addOverflow) = (total ?? 0).addingReportingOverflow(diff)
            total = addOverflow ? UInt64.max : sum
        }
        return total.map { GhosttyDuration(nanoseconds: $0) }
    }
}

private func isASCIIWhitespace(_ byte: UInt8) -> Bool {
    switch byte {
    case 0x20, 0x09, 0x0A, 0x0B, 0x0C, 0x0D: return true
    default: return false
    }
}

/// Ghostty's `Command` union, used by `initial-command` (and `command`).
public enum TerminalCommandSpec: Equatable, Sendable {
    case shell(String)
    case direct([String])

    public static func parse(_ raw: String) -> Result<TerminalCommandSpec, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: CharacterSet(charactersIn: " "))
        guard !trimmed.isEmpty else { return .failure(.valueRequired) }
        if let colon = trimmed.firstIndex(of: ":") {
            let prefix = String(trimmed[..<colon])
            let remainder = trimmed[trimmed.index(after: colon)...]
            if prefix == "direct" {
                let args = remainder.split(separator: " ").map(String.init)
                guard !args.isEmpty else { return .failure(.valueRequired) }
                return .success(.direct(args))
            }
            if prefix == "shell" {
                let command = remainder.trimmingCharacters(in: CharacterSet(charactersIn: " "))
                guard !command.isEmpty else { return .failure(.valueRequired) }
                return .success(.shell(command))
            }
        }
        return .success(.shell(trimmed))
    }
}

/// One entry of Ghostty's repeatable `input` setting (`ReadableIO`).
public enum TerminalInputSource: Equatable, Sendable {
    case raw(Data)
    case path(String)

    public static let maxFileBytes = 10 * 1024 * 1024

    /// Parses an already line-unquoted `input` value. Callers handle the
    /// empty-value reset before calling this.
    public static func parse(_ raw: String) -> Result<TerminalInputSource, ConfigValueError> {
        let colon = raw.firstIndex(of: ":")
        let tag: String
        let body: String
        if let colon {
            let candidate = raw[..<colon].trimmingCharacters(in: .whitespaces)
            if candidate == "raw" || candidate == "path" {
                tag = candidate
                body = String(raw[raw.index(after: colon)...])
            } else {
                tag = "raw"
                body = raw
            }
        } else {
            tag = "raw"
            body = raw
        }

        if tag == "path" {
            var pathBody = body
            if pathBody.count >= 2, pathBody.hasPrefix("\""), pathBody.hasSuffix("\"") {
                pathBody = String(pathBody.dropFirst().dropLast())
            }
            let decoded = GhosttyConfigString.parseBytes(pathBody)
            switch decoded {
            case .success(let data):
                guard let path = String(data: data, encoding: .utf8) else {
                    return .failure(.invalid)
                }
                return .success(.path(path))
            case .failure:
                return .failure(.invalidEscape)
            }
        }

        switch GhosttyConfigString.parseBytes(body) {
        case .success(let data):
            return .success(.raw(data))
        case .failure:
            return .failure(.invalidEscape)
        }
    }

    /// Resolves and concatenates all configured inputs. Returns nil if any
    /// source is missing, unreadable, not a regular file, or larger than
    /// 10 MiB, so the caller sends nothing at all instead of a partial batch.
    public static func resolve(_ sources: [TerminalInputSource], workingDirectory: String) -> Data? {
        guard !sources.isEmpty else { return Data() }
        var combined = Data()
        let fm = FileManager.default
        for source in sources {
            switch source {
            case .raw(let data):
                combined.append(data)
            case .path(let rawPath):
                guard !rawPath.isEmpty else { return nil }
                var path = rawPath
                if path == "~" {
                    path = fm.homeDirectoryForCurrentUser.path
                } else if path.hasPrefix("~/") {
                    path = fm.homeDirectoryForCurrentUser.path + String(path.dropFirst())
                }
                if !path.hasPrefix("/") {
                    let base = workingDirectory.isEmpty ? fm.currentDirectoryPath : workingDirectory
                    path = URL(fileURLWithPath: base).appendingPathComponent(path).standardizedFileURL.path
                }
                var info = stat()
                guard stat(path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else {
                    return nil
                }
                guard info.st_size >= 0, UInt64(info.st_size) <= UInt64(maxFileBytes) else {
                    return nil
                }
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
                      data.count <= maxFileBytes
                else {
                    return nil
                }
                combined.append(data)
            }
        }
        return combined
    }
}

public enum ClipboardWriteAccess: String, CaseIterable, Sendable {
    case ask
    case allow
    case deny
}

public enum ScrollbarVisibility: String, CaseIterable, Sendable {
    case system
    case never
}

/// Ghostty's `mouse-scroll-multiplier` packed struct: separate multipliers for
/// precision (trackpad) and discrete (wheel) scrolling. A bare number applies
/// to both; the values are clamped to Ghostty's [0.01, 10000] range.
public struct MouseScrollMultiplier: Equatable, Sendable {
    public var precision: Double
    public var discrete: Double

    public static let minValue: Double = 0.01
    public static let maxValue: Double = 10_000.0

    public init(precision: Double = 1.0, discrete: Double = 3.0) {
        self.precision = Self.clamp(precision)
        self.discrete = Self.clamp(discrete)
    }

    public static func clamp(_ value: Double) -> Double {
        min(maxValue, max(minValue, value))
    }

    /// Parses Ghostty's syntax: a bare number for both device classes, or
    /// comma-separated `precision:<n>` / `discrete:<n>` entries.
    public static func parse(_ raw: String) -> Result<MouseScrollMultiplier, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .success(MouseScrollMultiplier()) }
        if let value = Double(trimmed) {
            guard value.isFinite else { return .failure(.invalid) }
            let clamped = clamp(value)
            return .success(MouseScrollMultiplier(precision: clamped, discrete: clamped))
        }
        guard trimmed.contains(":") else { return .failure(.invalid) }
        var result = MouseScrollMultiplier()
        let entries = trimmed.split(separator: ",", omittingEmptySubsequences: false)
        guard !entries.isEmpty else { return .failure(.invalid) }
        for entry in entries {
            let token = entry.trimmingCharacters(in: .whitespaces)
            guard !token.isEmpty else { return .failure(.invalid) }
            let pieces = token.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard pieces.count == 2 else { return .failure(.invalid) }
            let key = pieces[0].trimmingCharacters(in: .whitespaces)
            let number = pieces[1].trimmingCharacters(in: .whitespaces)
            guard let value = Double(number), value.isFinite else { return .failure(.invalid) }
            switch key {
            case "precision": result.precision = clamp(value)
            case "discrete": result.discrete = clamp(value)
            default: return .failure(.invalid)
            }
        }
        return .success(result)
    }
}

public enum WindowDecoration: String, CaseIterable, Sendable {
    case auto
    case client
    case server
    case none

    public static func parse(_ raw: String) -> Result<WindowDecoration, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .success(.auto) }
        if let flag = strictBool(trimmed) {
            return .success(flag ? .auto : .none)
        }
        switch trimmed.lowercased() {
        case "auto": return .success(.auto)
        case "client": return .success(.client)
        case "server": return .success(.server)
        case "none": return .success(.none)
        default: return .failure(.invalid)
        }
    }
}

public enum FullscreenMode: String, CaseIterable, Sendable {
    case off = "false"
    case on = "true"
    case nonNative = "non-native"
    case nonNativeVisibleMenu = "non-native-visible-menu"
    case nonNativePaddedNotch = "non-native-padded-notch"

    public static func parse(_ raw: String) -> Result<FullscreenMode, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .success(.off) }
        if let flag = strictBool(trimmed) {
            return .success(flag ? .on : .off)
        }
        switch trimmed.lowercased() {
        case "false": return .success(.off)
        case "true": return .success(.on)
        case "non-native": return .success(.nonNative)
        case "non-native-visible-menu": return .success(.nonNativeVisibleMenu)
        case "non-native-padded-notch": return .success(.nonNativePaddedNotch)
        default: return .failure(.invalid)
        }
    }
}

public enum WindowSubtitleMode: String, CaseIterable, Sendable {
    case off = "false"
    case workingDirectory = "working-directory"

    public static func parse(_ raw: String) -> Result<WindowSubtitleMode, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .success(.off) }
        let lower = trimmed.lowercased()
        if lower == "false" || lower == "working-directory" {
            return .success(WindowSubtitleMode(rawValue: lower) ?? .off)
        }
        return .failure(.invalid)
    }
}

public struct SplitPreserveZoom: Equatable, Sendable {
    public var navigation: Bool = false

    public static func parse(_ raw: String) -> Result<SplitPreserveZoom, ConfigValueError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .success(SplitPreserveZoom()) }
        if let flag = strictBool(trimmed) {
            return .success(SplitPreserveZoom(navigation: flag))
        }
        var value = SplitPreserveZoom()
        for part in trimmed.split(separator: ",", omittingEmptySubsequences: false) {
            var token = part.trimmingCharacters(in: .whitespaces)
            var enabled = true
            if token.hasPrefix("no-") {
                enabled = false
                token.removeFirst(3)
            }
            guard token == "navigation" else { return .failure(.invalid) }
            value.navigation = enabled
        }
        return .success(value)
    }
}

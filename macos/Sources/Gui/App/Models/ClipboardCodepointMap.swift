import Foundation

/// Maps Unicode codepoints (and ranges) to replacement text when copying
/// plain text to the clipboard. Mirrors Ghostty's
/// `RepeatableClipboardCodepointMap` / `ClipboardCodepointMap`.
public struct ClipboardCodepointMap: Equatable, Sendable {
    public enum Replacement: Equatable, Sendable {
        case codepoint(UInt32)
        case string(String)
    }

    public struct Entry: Equatable, Sendable {
        public var lower: UInt32
        public var upper: UInt32
        public var replacement: Replacement

        public init(lower: UInt32, upper: UInt32, replacement: Replacement) {
            self.lower = lower
            self.upper = upper
            self.replacement = replacement
        }

        public func contains(_ codepoint: UInt32) -> Bool {
            codepoint >= lower && codepoint <= upper
        }
    }

    public var entries: [Entry]

    public init(entries: [Entry] = []) {
        self.entries = entries
    }

    public var isEmpty: Bool { entries.isEmpty }

    /// Parses one `clipboard-codepoint-map` value, e.g.
    /// `U+2500=U+002D`, `U+03A3=SUM`, or `U+2500-U+257F=|`.
    public static func parse(_ raw: String) -> Result<[Entry], ConfigValueError> {
        let input = raw
        guard let eq = input.firstIndex(of: "=") else { return .failure(.invalid) }
        let key = input[..<eq].trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        let value = input[input.index(after: eq)...].trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        guard !key.isEmpty else { return .failure(.invalid) }

        let replacement: Replacement
        if value.hasPrefix("U+") {
            let hex = value.dropFirst(2)
            guard !hex.isEmpty, hex.allSatisfy({ $0.isHexDigit }),
                  let code = UInt32(hex, radix: 16),
                  code <= 0x10FFFF,
                  UnicodeScalar(code) != nil
            else { return .failure(.invalid) }
            replacement = .codepoint(code)
        } else {
            // Swift strings are always valid UTF-8; empty replacement deletes.
            replacement = .string(String(value))
        }

        guard let ranges = parseRanges(key) else { return .failure(.invalid) }
        return .success(ranges.map { Entry(lower: $0.0, upper: $0.1, replacement: replacement) })
    }

    public mutating func add(entries newEntries: [Entry]) {
        entries.append(contentsOf: newEntries)
    }

    /// Later entries take priority over earlier ones for overlapping ranges.
    public func replacement(for codepoint: UInt32) -> Replacement? {
        for entry in entries.reversed() where entry.contains(codepoint) {
            return entry.replacement
        }
        return nil
    }

    public func apply(to text: String) -> String {
        guard !entries.isEmpty else { return text }
        var result = ""
        result.reserveCapacity(text.count)
        for scalar in text.unicodeScalars {
            guard let replacement = replacement(for: scalar.value) else {
                result.unicodeScalars.append(scalar)
                continue
            }
            switch replacement {
            case .codepoint(let code):
                if let mapped = UnicodeScalar(code) {
                    result.unicodeScalars.append(mapped)
                }
            case .string(let string):
                result += string
            }
        }
        return result
    }

    private static func parseRanges(_ key: String) -> [(UInt32, UInt32)]? {
        let bytes = Array(key.utf8)
        var i = 0
        var result: [(UInt32, UInt32)] = []

        func isSpace(_ byte: UInt8) -> Bool { byte == 0x20 || byte == 0x09 }
        func skipSpaces() {
            while i < bytes.count, isSpace(bytes[i]) { i += 1 }
        }
        func isHex(_ byte: UInt8) -> Bool {
            (byte >= 0x30 && byte <= 0x39)
                || (byte >= 0x41 && byte <= 0x46)
                || (byte >= 0x61 && byte <= 0x66)
        }
        func parseCodepoint(requirePrefix: Bool) -> UInt32? {
            if i < bytes.count, bytes[i] == UInt8(ascii: "U") {
                i += 1
                guard i < bytes.count, bytes[i] == UInt8(ascii: "+") else { return nil }
                i += 1
            } else if requirePrefix {
                return nil
            }
            let start = i
            while i < bytes.count, isHex(bytes[i]) { i += 1 }
            guard i > start else { return nil }
            let text = String(decoding: bytes[start..<i], as: UTF8.self)
            guard let value = UInt32(text, radix: 16), value <= 0x10FFFF else { return nil }
            return value
        }

        skipSpaces()
        guard i < bytes.count else { return nil }
        while i < bytes.count {
            guard let lower = parseCodepoint(requirePrefix: true) else { return nil }
            skipSpaces()
            if i >= bytes.count {
                result.append((lower, lower))
                break
            }
            if bytes[i] == UInt8(ascii: "-") {
                i += 1
                skipSpaces()
                // Ghostty expects a second `U+` prefix; accept a bare hex
                // endpoint too because the documented syntax omits it.
                guard let upper = parseCodepoint(requirePrefix: false), lower <= upper else {
                    return nil
                }
                skipSpaces()
                guard i >= bytes.count || bytes[i] == UInt8(ascii: ",") else { return nil }
                result.append((lower, upper))
                if i < bytes.count {
                    i += 1
                    skipSpaces()
                    guard i < bytes.count else { return nil }
                }
                continue
            }
            guard i < bytes.count, bytes[i] == UInt8(ascii: ",") else { return nil }
            i += 1
            skipSpaces()
            guard i < bytes.count else { return nil }
            result.append((lower, lower))
        }
        return result.isEmpty ? nil : result
    }
}

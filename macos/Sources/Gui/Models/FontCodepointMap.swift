import Foundation

public struct FontCodepointMapEntry: Equatable, Sendable {
    public var lower: UInt32
    public var upper: UInt32
    public var family: String

    public init(lower: UInt32, upper: UInt32, family: String) {
        self.lower = lower
        self.upper = upper
        self.family = family
    }

    public func contains(_ scalar: UInt32) -> Bool {
        scalar >= lower && scalar <= upper
    }
}

/// Parses Ghostty's `font-codepoint-map` syntax (`U+XXXX`, ranges and
/// comma-separated lists before the first `=`, family name after it).
enum FontCodepointMapParser {
    static func parse(_ value: String) -> [FontCodepointMapEntry] {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let eq = trimmed.firstIndex(of: "=") else { return [] }
        let key = trimmed[..<eq].trimmingCharacters(in: .whitespaces)
        var family = trimmed[trimmed.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        if family.count >= 2, family.hasPrefix("\""), family.hasSuffix("\"") {
            family = String(family.dropFirst().dropLast())
        }
        guard !key.isEmpty, !family.isEmpty, let ranges = parseRanges(key) else { return [] }
        return ranges.map { FontCodepointMapEntry(lower: $0.0, upper: $0.1, family: family) }
    }

    /// Later entries take priority over earlier ones for overlapping ranges.
    static func family(for scalar: UInt32, in entries: [FontCodepointMapEntry]) -> String? {
        for entry in entries.reversed() where entry.contains(scalar) {
            return entry.family
        }
        return nil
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
        func parseCodepoint() -> UInt32? {
            guard i < bytes.count, bytes[i] == UInt8(ascii: "U") else { return nil }
            i += 1
            guard i < bytes.count, bytes[i] == UInt8(ascii: "+") else { return nil }
            i += 1
            let start = i
            while i < bytes.count, isHex(bytes[i]) { i += 1 }
            guard i > start else { return nil }
            let text = String(decoding: bytes[start..<i], as: UTF8.self)
            guard let value = UInt32(text, radix: 16), value <= 0x10FFFF else { return nil }
            return value
        }

        skipSpaces()
        while i < bytes.count {
            guard let lower = parseCodepoint() else { return nil }
            skipSpaces()
            if i >= bytes.count {
                result.append((lower, lower))
                break
            }
            var upper = lower
            if bytes[i] == UInt8(ascii: "-") {
                i += 1
                skipSpaces()
                guard let end = parseCodepoint(), lower <= end else { return nil }
                upper = end
                skipSpaces()
                guard i >= bytes.count || bytes[i] == UInt8(ascii: ",") else { return nil }
                if i < bytes.count {
                    i += 1
                    skipSpaces()
                }
                result.append((lower, upper))
                continue
            }
            guard i < bytes.count, bytes[i] == UInt8(ascii: ",") else { return nil }
            i += 1
            skipSpaces()
            guard i < bytes.count else { return nil }
            result.append((lower, upper))
        }
        return result.isEmpty ? nil : result
    }
}

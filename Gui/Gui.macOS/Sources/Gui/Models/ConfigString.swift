import Foundation

public enum ConfigStringParseError: Error, Equatable {
    case invalidEscape
    case invalidUnicode
    case invalidUTF8
}

/// Parser for Ghostty's Zig string-literal escapes (`src/config/string.zig`).
public enum GhosttyConfigString {
    /// Validates and decodes `raw` using Zig string escapes into raw bytes.
    /// `\xNN` produces a single byte; `\u{...}` and the named escapes
    /// produce UTF-8 encoded codepoints.
    public static func parseBytes(_ raw: String) -> Result<Data, ConfigStringParseError> {
        let bytes = Array(raw.utf8)
        var out: [UInt8] = []
        out.reserveCapacity(bytes.count)
        var i = 0

        func parseHex(_ start: Int, _ count: Int) -> UInt32? {
            guard start + count <= bytes.count else { return nil }
            var value: UInt32 = 0
            for index in start..<(start + count) {
                guard let digit = hexValue(bytes[index]) else { return nil }
                value = (value << 4) | UInt32(digit)
            }
            return value
        }

        while i < bytes.count {
            let byte = bytes[i]
            if byte != 0x5C { // backslash
                out.append(byte)
                i += 1
                continue
            }
            i += 1
            guard i < bytes.count else { return .failure(.invalidEscape) }
            let esc = bytes[i]
            i += 1
            switch esc {
            case 0x6E: out.append(0x0A) // n
            case 0x72: out.append(0x0D) // r
            case 0x74: out.append(0x09) // t
            case 0x5C: out.append(0x5C) // backslash
            case 0x27: out.append(0x27) // apostrophe
            case 0x22: out.append(0x22) // quote
            case 0x78: // xNN (one byte)
                guard let value = parseHex(i, 2) else { return .failure(.invalidEscape) }
                out.append(UInt8(value))
                i += 2
            case 0x75: // u{...}
                guard i < bytes.count, bytes[i] == 0x7B else {
                    return .failure(.invalidEscape)
                }
                i += 1
                let start = i
                while i < bytes.count, bytes[i] != 0x7D { i += 1 }
                guard i < bytes.count, i > start else { return .failure(.invalidEscape) }
                let digits = bytes[start..<i]
                guard digits.count <= 6 else { return .failure(.invalidUnicode) }
                var code: UInt32 = 0
                for digit in digits {
                    guard let h = hexValue(digit) else { return .failure(.invalidEscape) }
                    code = (code << 4) | UInt32(h)
                }
                i += 1 // consume }
                guard let scalar = UnicodeScalar(code) else {
                    return .failure(.invalidUnicode)
                }
                out.append(contentsOf: Array(String(scalar).utf8))
            default:
                return .failure(.invalidEscape)
            }
        }
        return .success(Data(out))
    }

    public static func parseString(_ raw: String) -> Result<String, ConfigStringParseError> {
        switch parseBytes(raw) {
        case .success(let data):
            guard let string = String(data: data, encoding: .utf8) else {
                return .failure(.invalidUTF8)
            }
            return .success(string)
        case .failure(let error):
            return .failure(error)
        }
    }

    /// Parses a string into Unicode codepoints the way Ghostty's
    /// `CodepointIterator` does (used by `selection-word-chars`). `\xNN`
    /// yields U+00NN.
    public static func parseCodepoints(_ raw: String) -> Result<[UInt32], ConfigStringParseError> {
        let bytes = Array(raw.utf8)
        var result: [UInt32] = []
        var i = 0
        while i < bytes.count {
            let byte = bytes[i]
            if byte == 0x5C {
                i += 1
                guard i < bytes.count else { return .failure(.invalidEscape) }
                let esc = bytes[i]
                i += 1
                switch esc {
                case 0x6E: result.append(0x0A)
                case 0x72: result.append(0x0D)
                case 0x74: result.append(0x09)
                case 0x5C: result.append(0x5C)
                case 0x27: result.append(0x27)
                case 0x22: result.append(0x22)
                case 0x78:
                    guard i + 1 < bytes.count,
                          let hi = hexValue(bytes[i]),
                          let lo = hexValue(bytes[i + 1])
                    else { return .failure(.invalidEscape) }
                    result.append(UInt32((hi << 4) | lo))
                    i += 2
                case 0x75:
                    guard i < bytes.count, bytes[i] == 0x7B else {
                        return .failure(.invalidEscape)
                    }
                    i += 1
                    let start = i
                    while i < bytes.count, bytes[i] != 0x7D { i += 1 }
                    guard i < bytes.count, i > start else { return .failure(.invalidEscape) }
                    let digits = bytes[start..<i]
                    guard digits.count <= 6 else { return .failure(.invalidUnicode) }
                    var code: UInt32 = 0
                    for digit in digits {
                        guard let h = hexValue(digit) else { return .failure(.invalidEscape) }
                        code = (code << 4) | UInt32(h)
                    }
                    i += 1
                    guard UnicodeScalar(code) != nil else {
                        return .failure(.invalidUnicode)
                    }
                    result.append(code)
                default:
                    return .failure(.invalidEscape)
                }
                continue
            }

            // Decode one UTF-8 scalar.
            let length: Int
            if byte < 0x80 { length = 1 }
            else if byte & 0xE0 == 0xC0 { length = 2 }
            else if byte & 0xF0 == 0xE0 { length = 3 }
            else if byte & 0xF8 == 0xF0 { length = 4 }
            else { return .failure(.invalidUnicode) }
            guard i + length <= bytes.count else { return .failure(.invalidUnicode) }
            let slice = bytes[i..<(i + length)]
            guard let text = String(bytes: slice, encoding: .utf8),
                  text.unicodeScalars.count == 1,
                  let scalar = text.unicodeScalars.first
            else { return .failure(.invalidUnicode) }
            result.append(scalar.value)
            i += length
        }
        return .success(result)
    }

    private static func hexValue(_ byte: UInt8) -> UInt8? {
        switch byte {
        case 0x30...0x39: return byte - 0x30
        case 0x41...0x46: return byte - 0x41 + 10
        case 0x61...0x66: return byte - 0x61 + 10
        default: return nil
        }
    }
}

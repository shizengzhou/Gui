import Foundation

public enum ConfigStringParseError: Error, Equatable {
    case invalidEscape
    case invalidUnicode
    case invalidUTF8
}

/// Parser for Ghostty's Zig string-literal escapes (`src/config/string.zig`), implemented
/// by Gui.Core/Config/ConfigString.cs.
public enum GhosttyConfigString {
    private static func mapError(_ status: Int32) -> ConfigStringParseError {
        switch status {
        case 11: return .invalidUnicode
        case 12: return .invalidUTF8
        default: return .invalidEscape
        }
    }

    /// Validates and decodes `raw` using Zig string escapes into raw bytes.
    /// `\xNN` produces a single byte; `\u{...}` and the named escapes
    /// produce UTF-8 encoded codepoints.
    public static func parseBytes(_ raw: String) -> Result<Data, ConfigStringParseError> {
        let (data, status) = GuiCoreBridge.configStringParseBytes(raw)
        if status == 0 { return .success(data) }
        return .failure(mapError(status))
    }

    public static func parseString(_ raw: String) -> Result<String, ConfigStringParseError> {
        let (value, status) = GuiCoreBridge.configStringParseString(raw)
        if status == 0 { return .success(value) }
        return .failure(mapError(status))
    }

    /// Parses a string into Unicode codepoints the way Ghostty's
    /// `CodepointIterator` does (used by `selection-word-chars`). `\xNN`
    /// yields U+00NN.
    public static func parseCodepoints(_ raw: String) -> Result<[UInt32], ConfigStringParseError> {
        let (values, status) = GuiCoreBridge.configStringParseCodepoints(raw)
        if status == 0 { return .success(values) }
        return .failure(mapError(status))
    }
}

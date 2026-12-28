import Foundation

public enum ClipboardSupport {
    public static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    public static func joinFilePaths(_ paths: [String]) -> String {
        paths.map(shellQuote).joined(separator: " ")
    }

    public static func isUnsafePaste(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            if scalar == "\n" || scalar == "\r" { return true }
            if (scalar.value < 0x20 && scalar != "\t") || scalar.value == 0x7F { return true }
        }
        return false
    }
}

import Foundation

/// Pure text-range helpers backing the terminal view's NSAccessibility
/// conformance. Indices follow Ghostty's macOS surface implementation.
enum TerminalAccessibilityText {
    static func line(for index: Int, in content: String) -> Int {
        let clamped = max(0, min(index, content.count))
        let prefix = String(content.prefix(clamped))
        return prefix.components(separatedBy: .newlines).count - 1
    }

    static func string(for range: NSRange, in content: String) -> String? {
        guard range.location != NSNotFound, range.location >= 0, range.length >= 0,
              let swiftRange = Range(range, in: content)
        else { return nil }
        return String(content[swiftRange])
    }

    static func selectedRange(in content: String, selectedText: String?) -> NSRange {
        guard let selectedText, !selectedText.isEmpty else {
            return NSRange(location: 0, length: 0)
        }
        let nsContent = content as NSString
        let found = nsContent.range(of: selectedText)
        if found.location != NSNotFound {
            return found
        }
        let trimmed = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let trimmedFound = nsContent.range(of: trimmed)
            if trimmedFound.location != NSNotFound {
                return trimmedFound
            }
        }
        return NSRange(location: 0, length: 0)
    }
}


extension TerminalAccessibilityText {
    /// Inclusive linear cell range over the viewport grid.
    static func selectionRange(start: Int, end: Int) -> NSRange {
        guard end >= start else { return NSRange(location: max(0, start), length: 0) }
        return NSRange(location: max(0, start), length: end - start + 1)
    }
}

/// TTL cache for accessibility screen contents, mirroring Ghostty's
/// `CachedValue` with a 500ms expiry.
final class TerminalAccessibilityTextCache {
    private let lock = NSLock()
    private let duration: TimeInterval
    private var value: String?
    private var expiresAt: TimeInterval = 0
    private let fetch: () -> String

    init(duration: TimeInterval = 0.5, fetch: @escaping () -> String) {
        self.duration = duration
        self.fetch = fetch
    }

    func get(now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> String {
        lock.lock()
        defer { lock.unlock() }
        if let value, now < expiresAt {
            return value
        }
        let result = fetch()
        value = result
        expiresAt = now + duration
        return result
    }

    func invalidate() {
        lock.lock()
        value = nil
        expiresAt = 0
        lock.unlock()
    }
}

import Foundation
import GhosttyVt

public final class SavedSplitNode: Codable {
    public var vertical: Bool
    public var ratio: Double
    public var pane: SavedPaneState?
    public var first: SavedSplitNode?
    public var second: SavedSplitNode?

    public init(vertical: Bool = false, ratio: Double = 0.5, pane: SavedPaneState? = nil, first: SavedSplitNode? = nil, second: SavedSplitNode? = nil) {
        self.vertical = vertical
        self.ratio = ratio
        self.pane = pane
        self.first = first
        self.second = second
    }
}

public struct SavedPaneState: Codable {
    public var directory: String
    public var command: String
    public var autoCommand: Bool
    public var titleOverride: String?
    public var snapshot: String?

    public init(directory: String, command: String, autoCommand: Bool, titleOverride: String? = nil, snapshot: String? = nil) {
        self.directory = directory
        self.command = command
        self.autoCommand = autoCommand
        self.titleOverride = titleOverride
        self.snapshot = snapshot
    }
}

public final class SavedTabState: Codable {
    public var titleOverride: String?
    public var zoomed: Bool
    public var focused: String
    public var root: SavedSplitNode?

    public init(titleOverride: String? = nil, zoomed: Bool = false, focused: String = "", root: SavedSplitNode? = nil) {
        self.titleOverride = titleOverride
        self.zoomed = zoomed
        self.focused = focused
        self.root = root
    }
}

public struct SavedWindowState: Codable {
    public var version: Int
    public var savedAt: Date
    public var activeTab: Int
    public var tabs: [SavedTabState]

    public init(version: Int = WindowStateStore.currentVersion, savedAt: Date = Date(), activeTab: Int = 0, tabs: [SavedTabState] = []) {
        self.version = version
        self.savedAt = savedAt
        self.activeTab = activeTab
        self.tabs = tabs
    }
}

public enum WindowStateStore {
    public static let currentVersion = 1

    public static var stateFileURL: URL {
        GuiConfig.configFileURL.deletingLastPathComponent().appendingPathComponent("window-state.json")
    }

    public static var sessionDirectoryURL: URL {
        GuiConfig.configFileURL.deletingLastPathComponent().appendingPathComponent("session", isDirectory: true)
    }

    public static func load(from url: URL = stateFileURL) -> SavedWindowState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let state = try? decoder.decode(SavedWindowState.self, from: data),
              state.version == currentVersion,
              !state.tabs.isEmpty
        else { return nil }
        return state
    }

    @discardableResult
    public static func save(_ state: SavedWindowState, to url: URL = stateFileURL) -> Bool {
        let fm = FileManager.default
        let dir = url.deletingLastPathComponent()
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(state)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    public static func writeSnapshot(_ data: Data, in directory: URL = sessionDirectoryURL) -> String? {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            let name = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() + ".snap"
            let url = directory.appendingPathComponent(name)
            try data.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    public static func readSnapshot(named name: String?, in directory: URL = sessionDirectoryURL) -> Data? {
        guard let name, !name.isEmpty, (name as NSString).lastPathComponent == name else { return nil }
        return try? Data(contentsOf: directory.appendingPathComponent(name))
    }

    public static func snapshotExists(named name: String?, in directory: URL = sessionDirectoryURL) -> Bool {
        guard let name, !name.isEmpty, (name as NSString).lastPathComponent == name else { return false }
        return FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path)
    }

    public static func cleanupSnapshots(in directory: URL = sessionDirectoryURL, keeping names: Set<String>) {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
        for url in items where url.pathExtension == "snap" {
            if names.contains(url.lastPathComponent) { continue }
            try? fm.removeItem(at: url)
        }
    }
}

public enum TerminalSnapshot {
    public static func vtText(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        var decoder: GhosttySnapshotDecoder?
        let created = data.withUnsafeBytes { raw -> GhosttyResult in
            ghostty_snapshot_decoder_new_buf(
                nil,
                &decoder,
                raw.bindMemory(to: UInt8.self).baseAddress,
                raw.count
            )
        }
        guard created == GHOSTTY_SUCCESS, let decoder else { return nil }
        defer { ghostty_snapshot_decoder_free(decoder) }

        var terminal: GhosttyTerminal?
        guard ghostty_snapshot_decoder_decode(decoder, &terminal) == GHOSTTY_SUCCESS, let terminal else {
            return nil
        }
        defer { ghostty_terminal_free(terminal) }

        var formatter: GhosttyFormatter?
        guard ghostty_formatter_terminal_new(nil, &formatter, terminal) == GHOSTTY_SUCCESS,
              let formatter
        else { return nil }
        defer { ghostty_formatter_free(formatter) }

        var emit = GHOSTTY_FORMATTER_FORMAT_VT
        ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_EMIT, &emit)
        var extras: UInt32 = 0
        ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_EXTRAS, &extras)
        var unwrap = true
        ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_UNWRAP, &unwrap)

        var ptr: UnsafeMutablePointer<UInt8>?
        var len = 0
        let result = ghostty_formatter_format_alloc(formatter, nil, &ptr, &len)
        guard result == GHOSTTY_SUCCESS, let ptr, len > 0 else { return nil }
        defer { ghostty_free(nil, ptr, len) }
        return String(bytes: UnsafeBufferPointer(start: ptr, count: len), encoding: .utf8)
    }
}

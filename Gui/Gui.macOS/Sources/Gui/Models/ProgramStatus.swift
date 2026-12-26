import Foundation

public enum ProgramState: Int, Equatable, Sendable {
    case idle = 0
    case working = 1
    case done = 2
    case blocked = 3
    case error = 4
}

public enum ProgramKind: Int, Equatable, Sendable {
    case none = 0
    case permission = 1
    case question = 2
    case auth = 3
}

public struct ProgramStatusInfo: Equatable, Sendable {
    public var state: ProgramState
    public var kind: ProgramKind
    public var progress: Int
    public var id: String
    public var app: String
    public var title: String
    public var message: String

    public init(
        state: ProgramState,
        kind: ProgramKind = .none,
        progress: Int = -1,
        id: String = "",
        app: String = "",
        title: String = "",
        message: String = ""
    ) {
        self.state = state
        self.kind = kind
        self.progress = progress
        self.id = id
        self.app = app
        self.title = title
        self.message = message
    }

    public var isVisibleBadge: Bool {
        switch state {
        case .idle:
            return false
        case .blocked:
            return kind != .none
        case .working, .done, .error:
            return true
        }
    }

    public var summaryText: String {
        let primary = !message.isEmpty ? message : (!title.isEmpty ? title : defaultLabel)
        if state == .working, progress >= 0, progress <= 100 {
            return primary.isEmpty ? "\(progress)%" : "\(primary) \(progress)%"
        }
        return primary
    }

    private var defaultLabel: String {
        switch state {
        case .idle: return ""
        case .working: return "Working"
        case .done: return "Done"
        case .error: return "Error"
        case .blocked:
            switch kind {
            case .permission: return "Permission"
            case .question: return "Question"
            case .auth: return "Auth"
            case .none: return ""
            }
        }
    }
}

public final class ProgramStatusTracker {
    private static let maxRecords = 64

    private struct Record {
        var info: ProgramStatusInfo
        var sequence: Int64
    }

    private var records: [String: Record] = [:]
    private var sequence: Int64 = 0

    public var onAttention: ((ProgramStatusInfo) -> Void)?

    public init() {}

    public var count: Int { records.count }

    public var current: ProgramStatusInfo? {
        var best: ProgramStatusInfo?
        var bestRank = -1
        var bestSequence: Int64 = -1
        for record in records.values {
            guard record.info.isVisibleBadge else { continue }
            let r = rank(record.info.state)
            if r < bestRank { continue }
            if r == bestRank && record.sequence < bestSequence { continue }
            best = record.info
            bestRank = r
            bestSequence = record.sequence
        }
        return best
    }

    @discardableResult
    public func apply(_ raw: ProgramStatusInfo) -> Bool {
        let before = current
        var info = raw
        let cleanedApp = clean(info.app)
        info.app = cleanedApp.isEmpty ? inheritedApp(for: info.id) : cleanedApp
        info.title = clean(info.title)
        info.message = clean(info.message)

        let previous = records[info.id]?.info
        sequence += 1
        records[info.id] = Record(info: info, sequence: sequence)

        if records.count > Self.maxRecords {
            if let oldestKey = records.min(by: { $0.value.sequence < $1.value.sequence })?.key {
                records.removeValue(forKey: oldestKey)
            }
        }

        let isAttentionState = (info.state == .blocked && info.kind != .none) || info.state == .done || info.state == .error
        if isAttentionState && previous != info {
            onAttention?(info)
        }

        return current != before
    }

    @discardableResult
    public func clear(id: String) -> Bool {
        let before = current
        if id.isEmpty {
            records.removeAll()
        } else {
            let prefix = id + "."
            let keysToRemove = records.keys.filter { $0 == id || $0.hasPrefix(prefix) }
            for key in keysToRemove {
                records.removeValue(forKey: key)
            }
        }
        return current != before
    }

    private func rank(_ state: ProgramState) -> Int {
        switch state {
        case .blocked: return 4
        case .error: return 3
        case .working: return 2
        case .done: return 1
        case .idle: return 0
        }
    }

    private func inheritedApp(for id: String) -> String {
        var cursor = id
        while let dot = cursor.lastIndex(of: ".") {
            cursor = String(cursor[..<dot])
            if let app = records[cursor]?.info.app, !app.isEmpty {
                return app
            }
        }
        if !id.isEmpty, let rootApp = records[""]?.info.app, !rootApp.isEmpty {
            return rootApp
        }
        return ""
    }

    private func clean(_ text: String) -> String {
        let filtered = text.unicodeScalars.filter { scalar in
            scalar.value >= 0x20 && scalar.value != 0x7F
        }
        return String(String.UnicodeScalarView(filtered)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

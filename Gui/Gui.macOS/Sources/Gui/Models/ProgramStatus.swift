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
    private var handle: UInt64
    public var onAttention: ((ProgramStatusInfo) -> Void)?

    public init() {
        self.handle = GuiCoreBridge.programStatusCreate()
    }

    deinit {
        GuiCoreBridge.programStatusDestroy(handle)
    }

    public var count: Int {
        GuiCoreBridge.programStatusCount(handle)
    }

    public var current: ProgramStatusInfo? {
        GuiCoreBridge.programStatusCurrent(handle)
    }

    @discardableResult
    public func apply(_ raw: ProgramStatusInfo) -> Bool {
        GuiCoreBridge.programStatusApply(handle, raw)
    }

    @discardableResult
    public func clear(id: String) -> Bool {
        GuiCoreBridge.programStatusClear(handle, id: id)
    }
}

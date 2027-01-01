import AppKit
import Foundation
import GuiCore
import GuiCoreFFI

public struct TerminalCell: Sendable {
    public var text: String
    public var col: Int
    public var width: Int // 1 or 2
    public var fg: Rgb
    public var bg: Rgb?
    public var underlineColor: Rgb?
    public var bold: Bool
    public var italic: Bool
    public var faint: Bool
    public var strikethrough: Bool
    public var overline: Bool
    public var invisible: Bool
    public var underlineStyle: Int // 0=none, 1=single, 2=double, 3=curly, 4=dotted, 5=dashed
    public var selected: Bool
    public var fgExplicit: Bool
    public var inverse: Bool = false
}

public struct TerminalCursorState: Equatable, Sendable {
    public var visible: Bool = true
    public var inViewport: Bool = true
    public var col: Int = 0
    public var row: Int = 0
    public var wideTail: Bool = false
    public var blinking: Bool = false
    public var style: Int = 1 // 0=bar, 1=block, 2=underline, 3=block_hollow
    public var color: Rgb? = nil
    public var passwordInput: Bool = false
}

public struct TerminalScrollbarState: Equatable, Sendable {
    public var total: Int = 0
    public var offset: Int = 0
    public var len: Int = 0

    public var isAtBottom: Bool {
        total <= len || offset + len >= total
    }
}

public struct TerminalOutputBottomPin: Equatable, Sendable {
    public var node: UInt64
    public var x: Int
    public var y: Int

    public init(node: UInt64, x: Int, y: Int) {
        self.node = node
        self.x = x
        self.y = y
    }
}

public struct TerminalImagePlacement: Sendable {
    public var layer: Int
    public var z: Int32
    public var imageID: UInt32
    public var placementID: UInt32
    public var generation: UInt64
    public var viewportCol: Int32
    public var viewportRow: Int32
    public var gridCols: UInt32
    public var gridRows: UInt32
    public var cellOffsetX: UInt32
    public var cellOffsetY: UInt32
    public var pixelWidth: UInt32
    public var pixelHeight: UInt32
    public var sourceX: UInt32
    public var sourceY: UInt32
    public var sourceWidth: UInt32
    public var sourceHeight: UInt32
    public var kittyKind: Int
}

public struct TerminalKittyImage: Sendable {
    public var width: Int
    public var height: Int
    public var format: Int
    public var generation: UInt64
    public var pixels: Data
}

public struct TerminalFrame: Sendable {
    public var cols: Int
    public var rows: Int
    public var defaultBg: Rgb
    public var defaultFg: Rgb
    public var cursor: TerminalCursorState
    public var scrollbar: TerminalScrollbarState
    public var cellsByRow: [[TerminalCell]]
    public var searchMatchCells: Set<Int> // row * 65536 + col
    public var activeSearchCells: Set<Int>
}

public struct TerminalRenderMeta {
    public var cols: Int
    public var rows: Int
    public var defaultBg: Rgb
    public var defaultFg: Rgb
    public var cursor: TerminalCursorState
    public var scrollbar: TerminalScrollbarState
    public var fullDirty: Bool
    public var searchMatchCells: Set<Int>
    public var activeSearchCells: Set<Int>
    public var selectionHash: Int
    public var selectionRows: Set<Int>
    public var imagePlacements: [TerminalImagePlacement]
    public var promptRows: Set<Int> = []
}

/// One viewport row borrowed from a Rust `GuiCoreFrame`.
public final class TerminalRenderRowReader {
    public let y: Int
    public let dirty: Bool
    public let id: UInt64
    private let frame: GuiCoreFrame
    private let rowIndex: Int
    private let cols: Int

    fileprivate init(
        frame: GuiCoreFrame,
        rowIndex: Int,
        y: Int,
        dirty: Bool,
        id: UInt64,
        cols: Int
    ) {
        self.frame = frame
        self.rowIndex = rowIndex
        self.y = y
        self.dirty = dirty
        self.id = id
        self.cols = cols
    }

    public func readCells() -> [TerminalCell] {
        let total = frame.cellCount
        let base = rowIndex * cols
        var out: [TerminalCell] = []
        out.reserveCapacity(cols)
        for x in 0..<cols {
            let index = base + x
            if index >= total { break }
            guard let c = frame.cellInfo(at: index) else { break }
            if c.cell_width == 0 || c.cell_width == 3 { continue }
            let flags = c.style_flags
            let fg = Rgb(
                UInt8((c.fg_rgb >> 16) & 0xFF),
                UInt8((c.fg_rgb >> 8) & 0xFF),
                UInt8(c.fg_rgb & 0xFF)
            )
            let bg: Rgb? = (flags & UInt32(GUI_CELL_HAS_BG)) != 0
                ? Rgb(
                    UInt8((c.bg_rgb >> 16) & 0xFF),
                    UInt8((c.bg_rgb >> 8) & 0xFF),
                    UInt8(c.bg_rgb & 0xFF)
                )
                : nil
            let underlineColor: Rgb? = (flags & UInt32(GUI_CELL_HAS_UNDERLINE_COLOR)) != 0
                ? Rgb(
                    UInt8((c.underline_rgb >> 16) & 0xFF),
                    UInt8((c.underline_rgb >> 8) & 0xFF),
                    UInt8(c.underline_rgb & 0xFF)
                )
                : nil
            let text = frame.text(at: c.grapheme_offset, length: c.grapheme_len)
            let underlineStyle = Int((flags & UInt32(GUI_CELL_UNDERLINE_MASK)) >> UInt32(GUI_CELL_UNDERLINE_SHIFT))
            let selected = (flags & UInt32(GUI_CELL_SELECTED)) != 0
            let strikethrough = (flags & UInt32(GUI_CELL_STRIKETHROUGH)) != 0
            let overline = (flags & UInt32(GUI_CELL_OVERLINE)) != 0
            guard !text.isEmpty || bg != nil || underlineStyle != 0 || selected || strikethrough || overline else {
                continue
            }
            out.append(TerminalCell(
                text: text,
                col: x,
                width: c.cell_width == 2 ? 2 : 1,
                fg: fg,
                bg: bg,
                underlineColor: underlineColor,
                bold: (flags & UInt32(GUI_CELL_BOLD)) != 0,
                italic: (flags & UInt32(GUI_CELL_ITALIC)) != 0,
                faint: (flags & UInt32(GUI_CELL_FAINT)) != 0,
                strikethrough: strikethrough,
                overline: overline,
                invisible: (flags & UInt32(GUI_CELL_INVISIBLE)) != 0,
                underlineStyle: underlineStyle,
                selected: selected,
                fgExplicit: (flags & UInt32(GUI_CELL_HAS_FG)) != 0,
                inverse: (flags & UInt32(GUI_CELL_INVERSE_RESOLVED)) != 0
            ))
        }
        return out
    }
}

/// Reads terminal frames through the shared Rust GuiCore frame interface.
public final class TerminalRenderFrameReader {
    private weak var session: GhosttySession?

    public init(session: GhosttySession) {
        self.session = session
    }

    @discardableResult
    public func readFrame(
        _ rowHandler: (TerminalRenderMeta, TerminalRenderRowReader) -> Void
    ) -> TerminalRenderMeta? {
        guard let session, session.beginRenderAccess() else { return nil }
        defer { session.endRenderAccess() }
        guard let frame = session.acquireCoreFrame() else { return nil }
        let cols = frame.cols
        let rows = frame.rows
        let defaultBg = Rgb(
            UInt8((frame.defaultBg >> 16) & 0xFF),
            UInt8((frame.defaultBg >> 8) & 0xFF),
            UInt8(frame.defaultBg & 0xFF)
        )
        let defaultFg = Rgb(
            UInt8((frame.defaultFg >> 16) & 0xFF),
            UInt8((frame.defaultFg >> 8) & 0xFF),
            UInt8(frame.defaultFg & 0xFF)
        )
        let cursorFlags = frame.cursorFlags
        let cursor = TerminalCursorState(
            visible: (cursorFlags & UInt32(GUI_CURSOR_VISIBLE)) != 0,
            inViewport: (cursorFlags & UInt32(GUI_CURSOR_IN_VIEWPORT)) != 0,
            col: frame.cursorX,
            row: frame.cursorY,
            wideTail: (cursorFlags & UInt32(GUI_CURSOR_WIDE_TAIL)) != 0,
            blinking: (cursorFlags & UInt32(GUI_CURSOR_BLINKING)) != 0,
            style: Int(frame.cursorStyle),
            color: (cursorFlags & UInt32(GUI_CURSOR_HAS_COLOR)) != 0
                ? Rgb(
                    UInt8((frame.cursorColor >> 16) & 0xFF),
                    UInt8((frame.cursorColor >> 8) & 0xFF),
                    UInt8(frame.cursorColor & 0xFF)
                )
                : session.frameDefaultCursorColor,
            passwordInput: (cursorFlags & UInt32(GUI_CURSOR_PASSWORD_INPUT)) != 0
                || session.framePasswordInputActive()
        )
        let scrollbarValue = frame.scrollbar
        let scrollbar = TerminalScrollbarState(
            total: Int(scrollbarValue.total),
            offset: Int(scrollbarValue.offset),
            len: Int(scrollbarValue.len)
        )
        var selectionRows = Set<Int>()
        var searchMatchCells = Set<Int>()
        var activeSearchCells = Set<Int>()
        var promptRows = Set<Int>()
        let rowCount = frame.rowCount
        if rowCount > 0 {
            for slot in 0..<rowCount {
                guard let row = frame.rowInfo(at: slot) else { continue }
                let y = Int(row.viewport_y)
                if (row.flags & UInt32(GUI_ROW_PROMPT)) != 0 {
                    promptRows.insert(y)
                }
                if (row.flags & UInt32(GUI_ROW_SELECTED)) != 0 {
                    selectionRows.insert(y)
                }
                let base = slot * cols
                for x in 0..<cols {
                    guard let cell = frame.cellInfo(at: base + x) else { continue }
                    let flags = cell.style_flags
                    if (flags & UInt32(GUI_CELL_SEARCH_MATCH)) != 0 {
                        searchMatchCells.insert(y * 65536 + x)
                    }
                    if (flags & UInt32(GUI_CELL_SEARCH_SELECTED)) != 0 {
                        activeSearchCells.insert(y * 65536 + x)
                    }
                }
            }
        }
        let images: [TerminalImagePlacement] = frame.images.map { placement in
            TerminalImagePlacement(
                layer: Int(placement.layer),
                z: placement.z,
                imageID: UInt32(truncatingIfNeeded: placement.image_id),
                placementID: placement.placement_id,
                generation: placement.generation,
                viewportCol: placement.viewport_col,
                viewportRow: placement.viewport_row,
                gridCols: placement.grid_cols,
                gridRows: placement.grid_rows,
                cellOffsetX: placement.offset_x,
                cellOffsetY: placement.offset_y,
                pixelWidth: placement.pixel_w,
                pixelHeight: placement.pixel_h,
                sourceX: placement.source_x,
                sourceY: placement.source_y,
                sourceWidth: placement.source_w,
                sourceHeight: placement.source_h,
                kittyKind: Int(placement.kitty_kind)
            )
        }
        let meta = TerminalRenderMeta(
            cols: cols,
            rows: rows,
            defaultBg: defaultBg,
            defaultFg: defaultFg,
            cursor: cursor,
            scrollbar: scrollbar,
            fullDirty: frame.isFullDirty,
            searchMatchCells: searchMatchCells,
            activeSearchCells: activeSearchCells,
            selectionHash: Int(truncatingIfNeeded: frame.selectionHash),
            selectionRows: selectionRows,
            imagePlacements: images,
            promptRows: promptRows
        )
        if rowCount > 0 {
            for slot in 0..<rowCount {
                guard let row = frame.rowInfo(at: slot) else { continue }
                let reader = TerminalRenderRowReader(
                    frame: frame,
                    rowIndex: slot,
                    y: Int(row.viewport_y),
                    dirty: row.dirty != 0,
                    id: row.row_id,
                    cols: cols
                )
                rowHandler(meta, reader)
            }
        }
        return meta
    }

    public func readKittyImage(id: UInt32) -> TerminalKittyImage? {
        guard let session, session.beginRenderAccess() else { return nil }
        defer { session.endRenderAccess() }
        return session.kittyImage(id: id)
    }
}

private enum StyleFlags {
    static let bold: UInt16 = 1 << 0
    static let italic: UInt16 = 1 << 1
    static let faint: UInt16 = 1 << 2
    static let blink: UInt16 = 1 << 3
    static let inverse: UInt16 = 1 << 4
    static let invisible: UInt16 = 1 << 5
    static let strikethrough: UInt16 = 1 << 6
    static let overline: UInt16 = 1 << 7
}

/// Session lock that lets a blocked main thread service a pending clipboard
/// confirmation instead of deadlocking against the parser thread that holds
/// the terminal lock while waiting for the user's answer.
final class SessionLock: @unchecked Sendable {
    private let mutex = NSRecursiveLock()
    private let condition = NSCondition()
    private var pendingMainWork: (() -> Void)?
    private var mainWorkRunning = false
    private var mainWaiters = 0

    /// Marks the period during which a parser-thread confirmation is waiting
    /// for the main thread. A main thread blocked on this lock during that
    /// window pumps its run loop so sheets and their completion handlers keep
    /// running instead of freezing the app.
    func beginMainWait() {
        condition.lock()
        mainWaiters += 1
        condition.broadcast()
        condition.unlock()
    }

    func endMainWait() {
        condition.lock()
        mainWaiters = max(0, mainWaiters - 1)
        condition.broadcast()
        condition.unlock()
    }

    func lock() {
        if Thread.isMainThread {
            while !mutex.try() {
                servicePendingMainWork()
                condition.lock()
                let pump = mainWaiters > 0
                let hasWork = pendingMainWork != nil
                if !pump && !hasWork {
                    _ = condition.wait(until: Date(timeIntervalSinceNow: 0.002))
                }
                condition.unlock()
                if pump {
                    RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.002))
                }
            }
            return
        }
        mutex.lock()
    }

    func unlock() {
        mutex.unlock()
    }

    /// Queues work on the main thread that the main thread may also execute
    /// immediately if it blocks on this lock before the main queue runs it.
    func performOnMain(_ work: @escaping () -> Void) {
        condition.lock()
        pendingMainWork = work
        condition.broadcast()
        condition.unlock()
        DispatchQueue.main.async { [weak self] in
            self?.servicePendingMainWork()
        }
    }

    private func servicePendingMainWork() {
        guard Thread.isMainThread else { return }
        condition.lock()
        guard !mainWorkRunning, let work = pendingMainWork else {
            condition.unlock()
            return
        }
        pendingMainWork = nil
        mainWorkRunning = true
        condition.unlock()
        work()
        condition.lock()
        mainWorkRunning = false
        condition.unlock()
    }
}

private struct SessionUIState {
    var title: String = ""
    var pwd: String = ""
    var exited: Bool = false
    var exitCode: Int32 = 0
    var runtime: TimeInterval = 0
    var atPrompt: Bool = false
    var commandRunning: Bool = false
    var shellIntegrationEngaged: Bool = false
    var selectionGeneration: UInt64 = 0
    var renderHeld: Bool = false
}

public struct GhosttyMemoryUsage: Equatable, Sendable {
    public var compressionSupported: Bool
    public var primaryPages: UInt64
    public var primaryVirtualBytes: UInt64
    public var primaryResidentBytes: UInt64
    public var primaryCompressedPages: UInt64
    public var primaryCompressedBytes: UInt64
    public var primaryImageBytes: UInt64
    public var alternatePages: UInt64
    public var alternateVirtualBytes: UInt64
    public var alternateResidentBytes: UInt64
    public var alternateCompressedPages: UInt64
    public var alternateCompressedBytes: UInt64
    public var alternateImageBytes: UInt64
}

public struct ScrollbackCompressionOutcome: Equatable, Sendable {
    public enum Result: Equatable, Sendable {
        case unsupported
        case pending
        case complete
        case disabled
        case invalid
    }

    public var result: Result
    public var memory: GhosttyMemoryUsage
}

public enum SelectionGestureBehavior: Equatable, Sendable {
    case cell
    case word
    case line
    case output
}

public enum SelectionGestureAutoscroll: Equatable, Sendable {
    case none
    case up
    case down
}

/// Display geometry for selection gestures in surface pixels.
///
/// Selection gesture handling needs the column count, cell width, left
/// padding and surface height for drag threshold and autoscroll decisions,
/// while the caller still has to map a surface pixel position to a viewport
/// cell (which also needs the cell height and top padding). Keeping all of it
/// in one value keeps press, drag and autoscroll ticks on the same coordinate
/// system.
public struct TerminalSelectionGeometry: Equatable, Sendable {
    public var columns: UInt32
    public var rows: UInt32
    public var cellWidthPx: UInt32
    public var cellHeightPx: UInt32
    public var paddingLeftPx: UInt32
    public var paddingTopPx: UInt32
    public var screenHeightPx: UInt32

    public init(
        columns: Int,
        rows: Int,
        cellWidthPx: CGFloat,
        cellHeightPx: CGFloat,
        paddingLeftPx: CGFloat,
        paddingTopPx: CGFloat,
        screenHeightPx: CGFloat
    ) {
        self.columns = UInt32(max(1, columns))
        self.rows = UInt32(max(1, rows))
        self.cellWidthPx = Self.positivePixels(cellWidthPx, minimum: 1)
        self.cellHeightPx = Self.positivePixels(cellHeightPx, minimum: 1)
        self.paddingLeftPx = Self.positivePixels(paddingLeftPx, minimum: 0)
        self.paddingTopPx = Self.positivePixels(paddingTopPx, minimum: 0)
        self.screenHeightPx = Self.positivePixels(screenHeightPx, minimum: 1)
    }

    private static func positivePixels(_ value: CGFloat, minimum: UInt32) -> UInt32 {
        guard value.isFinite, value > 0 else { return minimum }
        let rounded = value.rounded()
        let clamped = min(max(Double(minimum), Double(rounded)), Double(UInt32.max))
        return UInt32(clamped)
    }

    /// Maps a surface-space pixel position to the viewport cell under it,
    /// following Ghostty's `Coordinate.convert(.grid)` (subtract padding,
    /// divide by the cell size, and clamp to the grid).
    public func viewportCell(x: Double, y: Double) -> (col: Int, row: Int) {
        let safeX = x.isFinite ? x : 0
        let safeY = y.isFinite ? y : 0
        let cellWidth = Double(max(1, cellWidthPx))
        let cellHeight = Double(max(1, cellHeightPx))
        let gridX = max(0, safeX - Double(paddingLeftPx)) / cellWidth
        let gridY = max(0, safeY - Double(paddingTopPx)) / cellHeight
        let maxCol = Double(max(0, Int(columns) - 1))
        let maxRow = Double(max(0, Int(rows) - 1))
        return (
            col: Int(min(maxCol, gridX.rounded(.down))),
            row: Int(min(maxRow, gridY.rounded(.down)))
        )
    }
}

public struct SelectionGestureOutcome: Equatable, Sendable {
    /// The event produced a selection snapshot and it was installed.
    public var producedSelection: Bool = false
    /// A single click cleared an existing selection.
    public var clearedSelection: Bool = false
    public var clickCount: Int = 0
    public var dragged: Bool = false
    public var autoscroll: SelectionGestureAutoscroll = .none
    public var behavior: SelectionGestureBehavior = .cell

    public var shouldStopAutoscroll: Bool {
        autoscroll == .none || clickCount == 0
    }
}

/// Host-owned scratch storage for the Rust clipboard callback replies.
/// Distinct from `GuiCoreSession.CallbackBox`: this box is owned by
/// `GhosttySession` and only holds reply buffers plus a weak back-reference;
/// the native callback closure box is owned and released by `GuiCoreSession`.
private final class ClipboardHostBox {
    weak var session: GhosttySession?
    var readScratch: [UnsafeMutableRawPointer] = []
    var writeScratch: [UnsafeMutableRawPointer] = []

    func clearReadScratch() {
        for ptr in readScratch { ptr.deallocate() }
        readScratch.removeAll(keepingCapacity: true)
    }

    func clearWriteScratch() {
        for ptr in writeScratch { ptr.deallocate() }
        writeScratch.removeAll(keepingCapacity: true)
    }

    deinit {
        clearReadScratch()
        clearWriteScratch()
    }
}

/// Host-side session lifecycle. `GhosttySession` is the macOS host control
/// layer around the single shared Rust `GuiCoreSession` VT core: it owns the
/// POSIX PTY, shell process, timers, UI callbacks and lifecycle. The Rust core
/// remains the only parser/terminal implementation.
public enum GhosttySessionState: Equatable, Sendable {
    case active
    case closing
    case closed
}

public final class GhosttySession: @unchecked Sendable {
    private let lock = SessionLock()
    private let uiLock = NSLock()
    private var uiState = SessionUIState()
    private let core: GuiCoreSession
    private let clipboardHostBox: ClipboardHostBox
    private var frameReader: TerminalRenderFrameReader?

    // Host lifecycle state is independent from the Rust session's native
    // retain/release count. Native references only keep the core alive; they
    // never decide whether a window/pane owns the UI.
    private let lifecycleCondition = NSCondition()
    private var lifecycleState: GhosttySessionState = .active
    private var activeAccesses = 0
    private var processStopped = false
    private var exitNotified = false
    private var clipboardCancelGeneration: UInt64 = 0
    private var closedMemoryUsage: GhosttyMemoryUsage?

    private let pty = PosixPty()
    private let parserQueue = DispatchQueue(label: "com.gui.mac.vt.parser", qos: .userInteractive)

    private var _cols: UInt16
    private var _rows: UInt16
    private var _cellWidthPx: UInt32 = 0
    private var _cellHeightPx: UInt32 = 0
    public let statusTracker = ProgramStatusTracker()

    private var _onFrameDirty: (() -> Void)?
    private var _onTitleChanged: ((String) -> Void)?
    private var _onPwdChanged: ((String) -> Void)?
    private var _onBell: (() -> Void)?
    private var _onDesktopNotification: ((TerminalDesktopNotification) -> Void)?
    private var _onProgressReport: ((TerminalProgressReport?) -> Void)?
    private var _onCommandFinished: ((TerminalCommandFinishEvent) -> Void)?
    private var _onProgramStatusChanged: ((ProgramStatusInfo?) -> Void)?
    private var _onExited: ((Int32) -> Void)?
    private var _onReset: (() -> Void)?
    private var mainDirtyPending = false
    private var termiosTimer: DispatchSourceTimer?
    private var passwordInputState = false
    private var semanticPromptActive = false
    private var pendingPromptRowMark = false
    private var promptRowIds: Set<UInt64> = []
    private var resetNotificationPending = false

    // Notification, bell, progress and command-finish state.
    private var desktopNotificationsEnabled = true
    private var progressStyleEnabled = true
    private var progressReportActive = false
    private var lastBellTimeNs: UInt64?
    private var commandStartNs: UInt64?
    private var commandLine: String = ""
    /// Injectable monotonic clock used by the 100ms bell debounce and command
    /// duration timing. Tests replace this to avoid sleeping.
    public var nowNanoseconds: () -> UInt64 = {
        DispatchTime.now().uptimeNanoseconds
    }

    private var theme: TerminalTheme
    private var minimumContrast: Double = 1.0
    private var activeSearchNeedle: String = ""
    private var shellIntegration: String = "detect"
    private var shellIntegrationFeatures: ShellIntegrationFeatures = .defaults
    /// Ghostty `cursor-click-to-move` config gate. The view checks the live
    /// config too; keeping it here protects direct session callers.
    private var cursorClickToMoveEnabled = true
    /// Set by `startShell` from the launch plan's `integrationInjected`.
    private var ownShellIntegration = false
    /// Test seam: when non-nil, overrides `ownShellIntegration` without
    /// spawning a real shell. Never read from the environment.
    private var ownShellIntegrationOverride: Bool?
    private var scrollToBottomOnOutput = false
    private var lastOutputBottomPin: TerminalOutputBottomPin?
    private var startedAt: Date?

    // Options and callbacks added for terminal configuration queries.
    private var ptyWriteHandler: ((Data) -> Void)?
    private var clipboardPolicy: ClipboardReadPolicy = .ask
    private var clipboardReader: GuiClipboardReader?
    private var clipboardConfirmation: GuiClipboardConfirmation?
    private var _clipboardWritePolicy: ClipboardReadPolicy = .allow
    private var _clipboardWriteConfirmation: GuiClipboardWriteConfirmation?
    private var _clipboardWriter: GuiClipboardWriter?
    private var clipboardCodepointMap = ClipboardCodepointMap()
    private var selectionWordChars: [UInt32] = GuiConfig.defaultSelectionWordChars
    private var clickRepeatIntervalMs: UInt32 = 0
    private var configuredEnvironment: [String: String] = [:]
    private var configuredInput: [TerminalInputSource] = []
    private var currentColorScheme: GhosttyColorScheme = GHOSTTY_COLOR_SCHEME_DARK
    private var themeInitialized = false
    private var configApplied = false
    private var termName = "xterm-256color"
    private var renderHeld = false

    // Scrollback compression scheduling state (guarded by compressionLock;
    // never held while acquiring the session lock).
    private let compressionLock = NSLock()
    private let compressionQueue = DispatchQueue(label: "com.gui.mac.vt.compress", qos: .utility)
    private var compressionEnabled = true
    private var compressionStarted = false
    private var compressionWorkScheduled = false
    private var compressionLastOutputNs: UInt64 = 0
    private var compressionLastCompletedActivity: UInt64?
    private var compressionUnsupported = false
    private var compressionClosed = false
    private var compressionGeneration: UInt64 = 0
    var compressionIdleDelay: TimeInterval = 0.75
    var compressionStepDelay: TimeInterval = 0.001

    // MARK: - Host lifecycle

    public var state: GhosttySessionState {
        lifecycleCondition.lock()
        defer { lifecycleCondition.unlock() }
        return lifecycleState
    }

    public var isActive: Bool { state == .active }
    public var isClosed: Bool { state == .closed }

    /// Marks that a UI (pane/view) is currently subscribed to this session.
    /// The host callbacks are the UI attachment; a handoff or retain/release
    /// of the native session never implies that a window still owns it.
    public var isUIAttached: Bool {
        lock.lock(); defer { lock.unlock() }
        return _onFrameDirty != nil || _onTitleChanged != nil || _onPwdChanged != nil
            || _onBell != nil || _onDesktopNotification != nil || _onProgressReport != nil
            || _onCommandFinished != nil || _onProgramStatusChanged != nil
            || _onExited != nil || _onReset != nil
    }

    @discardableResult
    private func beginAccess() -> Bool {
        lifecycleCondition.lock()
        defer { lifecycleCondition.unlock() }
        guard lifecycleState == .active else { return false }
        activeAccesses += 1
        return true
    }

    private func endAccess() {
        lifecycleCondition.lock()
        activeAccesses = max(0, activeAccesses - 1)
        if activeAccesses == 0 {
            lifecycleCondition.broadcast()
        }
        lifecycleCondition.unlock()
    }

    @discardableResult
    private func beginQueuedAccess() -> Bool {
        lifecycleCondition.lock()
        defer { lifecycleCondition.unlock() }
        guard lifecycleState == .active else { return false }
        activeAccesses += 1
        return true
    }

    private func endQueuedAccess() {
        lifecycleCondition.lock()
        activeAccesses = max(0, activeAccesses - 1)
        if activeAccesses == 0 {
            lifecycleCondition.broadcast()
        }
        lifecycleCondition.unlock()
    }

    /// Marks a render-thread read as in flight. Close waits for these to end
    /// before it releases the native session, and rejects new reads once the
    /// session is closing.
    fileprivate func beginRenderAccess() -> Bool { beginAccess() }
    fileprivate func endRenderAccess() { endAccess() }

    private func enqueueParserWork(_ body: @escaping () -> Void) {
        guard beginQueuedAccess() else { return }
        parserQueue.async { [self] in
            defer { endQueuedAccess() }
            guard state == .active else { return }
            body()
        }
    }

    private func waitForActiveAccesses() {
        lifecycleCondition.lock()
        while activeAccesses > 0 {
            if Thread.isMainThread {
                lifecycleCondition.unlock()
                RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.002))
                lifecycleCondition.lock()
            } else {
                _ = lifecycleCondition.wait(until: Date().addingTimeInterval(0.01))
            }
        }
        lifecycleCondition.unlock()
    }

    private func currentClipboardCancelGeneration() -> UInt64 {
        lifecycleCondition.lock()
        defer { lifecycleCondition.unlock() }
        return clipboardCancelGeneration
    }

    private func clipboardConfirmationCancelled(generation: UInt64) -> Bool {
        lifecycleCondition.lock()
        defer { lifecycleCondition.unlock() }
        return lifecycleState != .active || clipboardCancelGeneration != generation
    }

    private func cancelPendingClipboardConfirmations() {
        lifecycleCondition.lock()
        clipboardCancelGeneration &+= 1
        lifecycleCondition.broadcast()
        lifecycleCondition.unlock()
        lock.lock()
        clipboardConfirmation = nil
        _clipboardWriteConfirmation = nil
        lock.unlock()
    }

    /// Detaches the UI callback subscriptions without destroying the native
    /// session. A window handoff uses this to release the old view while the
    /// session keeps running for its new owner.
    public func detachUI() {
        lock.lock()
        _onFrameDirty = nil
        _onTitleChanged = nil
        _onPwdChanged = nil
        _onBell = nil
        _onDesktopNotification = nil
        _onProgressReport = nil
        _onCommandFinished = nil
        _onProgramStatusChanged = nil
        _onExited = nil
        _onReset = nil
        lock.unlock()
    }

    /// Stops only the child process and its PTY I/O. The terminal core and
    /// its scrollback remain readable until `close()` performs final
    /// destruction. Deliberately does not call the Rust `stop()`: that only
    /// controls a PTY Rust itself owns, while this PTY is host-owned.
    public func stopProcess() {
        lifecycleCondition.lock()
        let alreadyClosed = lifecycleState == .closed
        lifecycleCondition.unlock()
        if alreadyClosed { return }
        stopTermiosPolling()
        pty.detachCallbacks()
        pty.close()
        lifecycleCondition.lock()
        processStopped = true
        lifecycleCondition.unlock()
    }

    public var cols: UInt16 {
        lock.lock(); defer { lock.unlock() }
        return _cols
    }
    public var rows: UInt16 {
        lock.lock(); defer { lock.unlock() }
        return _rows
    }
    public var cellWidthPx: UInt32 {
        lock.lock(); defer { lock.unlock() }
        return _cellWidthPx
    }
    public var cellHeightPx: UInt32 {
        lock.lock(); defer { lock.unlock() }
        return _cellHeightPx
    }

    /// Consistent snapshot of the terminal geometry the size-report callback
    /// and the render worker both need.
    public func terminalGeometry() -> (cols: UInt16, rows: UInt16, cellWidthPx: UInt32, cellHeightPx: UInt32) {
        guard beginAccess() else { return (0, 0, 0, 0) }
        defer { endAccess() }
        lock.lock(); defer { lock.unlock() }
        return (_cols, _rows, _cellWidthPx, _cellHeightPx)
    }

    public func scrollbackRowCount() -> Int? {
        lock.lock(); defer { lock.unlock() }
        return core.scrollbackRowCount()
    }

    public func totalRowCount() -> Int? {
        lock.lock(); defer { lock.unlock() }
        return core.totalRowCount()
    }

    /// Reports the effective configured byte limit, or nil when unlimited or
    /// when the library has no value.
    public func reportedScrollbackMaxBytes() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        return core.reportedScrollbackMaxBytes()
    }

    /// Reports the effective configured line limit, or nil when unlimited or
    /// when the library has no value.
    public func reportedScrollbackMaxLines() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        return core.reportedScrollbackMaxLines()
    }

    /// Reports the configured Kitty clipboard write limit in bytes.
    /// `UInt64.max` represents unlimited.
    public func reportedClipboardWriteLimitBytes() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        return core.reportedClipboardWriteLimitBytes()
    }

    public var title: String {
        readUI { $0.title }
    }
    public var pwd: String {
        readUI { $0.pwd }
    }
    public var exited: Bool {
        readUI { $0.exited }
    }
    public var exitCode: Int32 {
        readUI { $0.exitCode }
    }
    public var runtime: TimeInterval {
        readUI { $0.runtime }
    }
    public var atPrompt: Bool {
        readUI { $0.atPrompt }
    }
    public var commandRunning: Bool {
        readUI { $0.commandRunning }
    }
    public var shellIntegrationEngaged: Bool {
        readUI { $0.shellIntegrationEngaged }
    }
    public var isRenderHeld: Bool {
        readUI { $0.renderHeld }
    }

    public var ptyWrite: ((Data) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return ptyWriteHandler }
        set { lock.lock(); ptyWriteHandler = newValue; lock.unlock() }
    }
    public var clipboardReadPolicy: ClipboardReadPolicy {
        get { lock.lock(); defer { lock.unlock() }; return clipboardPolicy }
        set { lock.lock(); clipboardPolicy = newValue; lock.unlock() }
    }
    public var clipboardReadReader: GuiClipboardReader? {
        get { lock.lock(); defer { lock.unlock() }; return clipboardReader }
        set { lock.lock(); clipboardReader = newValue; lock.unlock() }
    }
    public var clipboardReadConfirmation: GuiClipboardConfirmation? {
        get { lock.lock(); defer { lock.unlock() }; return clipboardConfirmation }
        set { lock.lock(); clipboardConfirmation = newValue; lock.unlock() }
    }
    public var clipboardWritePolicy: ClipboardReadPolicy {
        get { lock.lock(); defer { lock.unlock() }; return _clipboardWritePolicy }
        set { lock.lock(); _clipboardWritePolicy = newValue; lock.unlock() }
    }
    public var clipboardWriteConfirmation: GuiClipboardWriteConfirmation? {
        get { lock.lock(); defer { lock.unlock() }; return _clipboardWriteConfirmation }
        set { lock.lock(); _clipboardWriteConfirmation = newValue; lock.unlock() }
    }
    public var clipboardWriter: GuiClipboardWriter? {
        get { lock.lock(); defer { lock.unlock() }; return _clipboardWriter }
        set { lock.lock(); _clipboardWriter = newValue; lock.unlock() }
    }

    private func readUI<T>(_ body: (SessionUIState) -> T) -> T {
        uiLock.lock()
        defer { uiLock.unlock() }
        return body(uiState)
    }

    private func updateUI(_ body: (inout SessionUIState) -> Void) {
        uiLock.lock()
        body(&uiState)
        uiLock.unlock()
    }

    private func sendPty(_ data: Data) {
        guard !data.isEmpty, isActive else { return }
        lock.lock()
        let handler = ptyWriteHandler
        lock.unlock()
        if let handler {
            handler(data)
        } else {
            pty.write(data)
        }
    }

    // MARK: - Option helpers (call with the session lock held unless noted)

    private struct VTPostActions {
        var needsResetNotification = false
    }

    private func applyTerminfoNameLocked() {
        var name = termName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { name = "xterm-256color" }
        try? core.setTerminfoName(name)
    }

    private func applyModeDefaultLocked(_ method: GraphemeWidthMethod) {
        try? core.setModeDefault(2027, enabled: method == .unicode)
    }

    public func currentMode(_ mode: GhosttyMode) -> Bool? {
        lock.lock(); defer { lock.unlock() }
        return (try? core.mode(mode))
    }

    private func encodeColorSchemeReportLocked(_ scheme: GhosttyColorScheme) -> Data {
        core.colorSchemeReport(light: scheme == GHOSTTY_COLOR_SCHEME_LIGHT) ?? Data()
    }

    private func performResetCleanupLocked() {
        updateUI {
            $0.title = ""
            $0.pwd = ""
            $0.atPrompt = false
            $0.commandRunning = false
            $0.shellIntegrationEngaged = false
            $0.renderHeld = false
            $0.selectionGeneration &+= 1
        }
        renderHeld = false
        semanticPromptActive = false
        pendingPromptRowMark = false
        promptRowIds.removeAll(keepingCapacity: true)
        progressReportActive = false
        lastBellTimeNs = nil
        commandStartNs = nil
        commandLine = ""
        activeSearchNeedle = ""
        try? core.searchSet(nil)
        lastOutputBottomPin = nil
        resetSelectionGestureLocked()
    }

    private func consumePostActionsLocked() -> VTPostActions {
        var actions = VTPostActions()
        if resetNotificationPending {
            resetNotificationPending = false
            actions.needsResetNotification = true
        }
        return actions
    }

    private func runPostActions(_ actions: VTPostActions) {
        guard actions.needsResetNotification else { return }
        lock.lock()
        let resetCB = _onReset
        let statusCB = _onProgramStatusChanged
        let progressCB = _onProgressReport
        lock.unlock()
        runOnMain { [weak self] in
            guard let self else { return }
            let hadRecords = self.statusTracker.count > 0
            let before = self.statusTracker.current
            self.statusTracker.clear(id: "")
            let after = self.statusTracker.current
            if hadRecords || before != after {
                statusCB?(after)
            }
            // RIS clears the progress indication even when the library did
            // not send a REMOVE report first.
            progressCB?(nil)
            resetCB?()
        }
    }

    private func handleResetCallback() {
        lock.lock()
        performResetCleanupLocked()
        resetNotificationPending = true
        lock.unlock()
    }

    private func writeVTLocked(bytes: Array<UInt8>) {
        guard !bytes.isEmpty else { return }
        try? core.feedVT(Data(bytes))
        flushCoreOutputLocked()
    }

    // MARK: - Clipboard read

    private func clipboardConfirmationDefault(
        request: GuiClipboardReadRequest,
        snapshot: GuiClipboardSnapshot
    ) -> GuiClipboardReadDecision {
        if Thread.isMainThread {
            return GuiClipboardSupport.presentConfirmationOnMain(request: request, snapshot: snapshot)
        }
        if NSApp == nil || NSApp?.isRunning != true {
            return GuiClipboardReadDecision(allow: false)
        }
        let box = NSLock()
        var decision = GuiClipboardReadDecision(allow: false)
        let semaphore = DispatchSemaphore(value: 0)
        let generation = currentClipboardCancelGeneration()
        lock.beginMainWait()
        defer { lock.endMainWait() }
        lock.performOnMain { [weak self] in
            guard let self, !self.clipboardConfirmationCancelled(generation: generation) else {
                semaphore.signal()
                return
            }
            GuiClipboardSupport.presentConfirmationSheetOnMain(
                request: request,
                snapshot: snapshot
            ) { result in
                box.lock()
                decision = result
                box.unlock()
                semaphore.signal()
            }
        }
        let deadline = Date().addingTimeInterval(60.0)
        while !clipboardConfirmationCancelled(generation: generation) {
            if semaphore.wait(timeout: .now() + 0.02) == .success {
                box.lock()
                let result = decision
                box.unlock()
                return result
            }
            if Date() >= deadline { break }
        }
        return GuiClipboardReadDecision(allow: false)
    }

    private func resolveClipboardRead(
        request: GuiClipboardReadRequest
    ) -> GhosttyClipboardReadBridge.Outcome {
        lock.lock()
        let policy = clipboardPolicy
        let reader = clipboardReader
        let customConfirmation = clipboardConfirmation
        lock.unlock()

        let effectiveReader: GuiClipboardReader = reader ?? GuiClipboardSupport.defaultReader
        let effectiveConfirmation: GuiClipboardConfirmation
        if let customConfirmation {
            effectiveConfirmation = customConfirmation
        } else {
            effectiveConfirmation = { [weak self] req, snapshot in
                guard let self else { return GuiClipboardReadDecision(allow: false) }
                return self.clipboardConfirmationDefault(request: req, snapshot: snapshot)
            }
        }
        return GhosttyClipboardReadBridge.evaluate(
            request: request,
            policy: policy,
            reader: effectiveReader,
            confirmation: effectiveConfirmation
        )
    }

    private static func decodeClipboardString(_ value: GuiClipboardString) -> String {
        guard let ptr = value.ptr, value.len > 0 else { return "" }
        return String(bytes: UnsafeBufferPointer(start: ptr, count: Int(value.len)), encoding: .utf8) ?? ""
    }

    private static func decodeClipboardData(_ value: GuiClipboardString) -> Data {
        guard let ptr = value.ptr, value.len > 0 else { return Data() }
        return Data(bytes: ptr, count: Int(value.len))
    }

    private func handleHostClipboardRead(
        req: GuiClipboardReadReq,
        reply: UnsafeMutablePointer<GuiClipboardReadReply>,
        box: ClipboardHostBox
    ) -> Int32 {
        lock.lock(); defer { lock.unlock() }
        guard isActive else {
            reply.pointee.result = Int32(truncatingIfNeeded: GHOSTTY_CLIPBOARD_READ_RESULT_DENIED.rawValue)
            reply.pointee.contents = nil
            reply.pointee.contents_len = 0
            reply.pointee.available = nil
            reply.pointee.available_len = 0
            reply.pointee.remember = 0
            return 1
        }
        // A custom confirmation/writer may wait on the main thread while the
        // parser thread holds the session lock. Mark the wait window so a main
        // thread blocking on SessionLock (including close()) pumps its run loop
        // instead of deadlocking against this callback.
        lock.beginMainWait(); defer { lock.endMainWait() }
        box.clearReadScratch()
        var mimes: [String] = []
        if let mimesPtr = req.mimes, req.mimes_len > 0 {
            mimes.reserveCapacity(Int(req.mimes_len))
            for i in 0..<Int(req.mimes_len) {
                mimes.append(Self.decodeClipboardString(mimesPtr[i]))
            }
        }
        let location: GuiClipboardLocation
        switch req.location {
        case Int32(truncatingIfNeeded: GHOSTTY_CLIPBOARD_LOCATION_SELECTION.rawValue):
            location = .selection
        case Int32(truncatingIfNeeded: GHOSTTY_CLIPBOARD_LOCATION_PRIMARY.rawValue):
            location = .primary
        default:
            location = .standard
        }
        let request = GuiClipboardReadRequest(
            location: location,
            mimes: mimes,
            list: req.list != 0,
            name: Self.decodeClipboardString(req.name),
            granted: req.granted != 0,
            canRemember: req.can_remember != 0
        )
        let outcome = resolveClipboardRead(request: request)

        func allocateString(_ text: String) -> GuiClipboardString {
            return allocateData(Data(text.utf8))
        }
        func allocateData(_ data: Data) -> GuiClipboardString {
            guard !data.isEmpty else { return GuiClipboardString(ptr: nil, len: 0) }
            let ptr = UnsafeMutableRawPointer.allocate(byteCount: data.count, alignment: 1)
            box.readScratch.append(ptr)
            data.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    ptr.copyMemory(from: base, byteCount: data.count)
                }
            }
            return GuiClipboardString(ptr: ptr.assumingMemoryBound(to: UInt8.self), len: data.count)
        }

        var contentsPtr: UnsafeMutablePointer<GuiClipboardContent>?
        var contentsCount = 0
        if outcome.result == GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS && !outcome.contents.isEmpty {
            let buf = UnsafeMutablePointer<GuiClipboardContent>.allocate(capacity: outcome.contents.count)
            box.readScratch.append(UnsafeMutableRawPointer(buf))
            for (index, rep) in outcome.contents.enumerated() {
                buf[index] = GuiClipboardContent(
                    mime: allocateString(rep.mime),
                    data: allocateData(rep.data)
                )
            }
            contentsPtr = buf
            contentsCount = outcome.contents.count
        }

        var availablePtr: UnsafeMutablePointer<GuiClipboardString>?
        var availableCount = 0
        if outcome.result == GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS
            && request.list
            && !outcome.available.isEmpty
        {
            let buf = UnsafeMutablePointer<GuiClipboardString>.allocate(capacity: outcome.available.count)
            box.readScratch.append(UnsafeMutableRawPointer(buf))
            for (index, mime) in outcome.available.enumerated() {
                buf[index] = allocateString(mime)
            }
            availablePtr = buf
            availableCount = outcome.available.count
        }

        reply.pointee.result = Int32(truncatingIfNeeded: outcome.result.rawValue)
        reply.pointee.contents = contentsPtr.map { UnsafePointer($0) }
        reply.pointee.contents_len = contentsCount
        reply.pointee.available = availablePtr.map { UnsafePointer($0) }
        reply.pointee.available_len = availableCount
        reply.pointee.remember = (outcome.result == GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS && outcome.remember) ? 1 : 0
        return 1
    }

    private func handleHostClipboardWrite(
        req: GuiClipboardWriteReq,
        reply: UnsafeMutablePointer<GuiClipboardWriteReply>,
        box: ClipboardHostBox
    ) -> Int32 {
        lock.lock(); defer { lock.unlock() }
        guard isActive else {
            reply.pointee.result = Int32(truncatingIfNeeded: GHOSTTY_CLIPBOARD_WRITE_RESULT_DENIED.rawValue)
            reply.pointee.remember = 0
            return 1
        }
        lock.beginMainWait(); defer { lock.endMainWait() }
        box.clearWriteScratch()
        let location: GuiClipboardLocation
        switch req.location {
        case Int32(truncatingIfNeeded: GHOSTTY_CLIPBOARD_LOCATION_SELECTION.rawValue):
            location = .selection
        case Int32(truncatingIfNeeded: GHOSTTY_CLIPBOARD_LOCATION_PRIMARY.rawValue):
            location = .primary
        default:
            location = .standard
        }

        var contents: [GuiClipboardRepresentation] = []
        if let list = req.contents, req.contents_len > 0 {
            contents.reserveCapacity(Int(req.contents_len))
            for i in 0..<Int(req.contents_len) {
                let item = list[i]
                contents.append(GuiClipboardRepresentation(
                    mime: Self.decodeClipboardString(item.mime),
                    data: Self.decodeClipboardData(item.data)
                ))
            }
        }

        let request = GuiClipboardWriteRequest(
            location: location,
            contents: contents,
            name: Self.decodeClipboardString(req.name),
            granted: req.granted != 0,
            canRemember: req.can_remember != 0
        )

        let policy = _clipboardWritePolicy
        let customConfirmation = _clipboardWriteConfirmation
        let customWriter = _clipboardWriter
        let effectiveConfirmation: GuiClipboardWriteConfirmation
        if let customConfirmation {
            effectiveConfirmation = customConfirmation
        } else {
            effectiveConfirmation = { [weak self] req in
                guard let self else { return GuiClipboardWriteDecision(allow: false) }
                return self.clipboardWriteConfirmationDefault(request: req)
            }
        }

        let outcome = GhosttyClipboardWriteBridge.evaluate(
            request: request,
            policy: policy,
            confirmation: effectiveConfirmation
        )
        var result = outcome.result
        var remember = outcome.remember
        if result == GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS {
            let writer = customWriter ?? GuiClipboardSupport.defaultWriter
            if !writer(request.location, request.contents) {
                result = GHOSTTY_CLIPBOARD_WRITE_RESULT_IO_ERROR
                remember = false
            }
        } else {
            remember = false
        }

        reply.pointee.result = Int32(truncatingIfNeeded: result.rawValue)
        reply.pointee.remember = remember ? 1 : 0
        return 1
    }

    // MARK: - Clipboard write

    private func clipboardWriteConfirmationDefault(
        request: GuiClipboardWriteRequest
    ) -> GuiClipboardWriteDecision {
        if Thread.isMainThread {
            return GuiClipboardSupport.presentWriteConfirmationOnMain(request: request)
        }
        if NSApp == nil || NSApp?.isRunning != true {
            return GuiClipboardWriteDecision(allow: false)
        }
        let box = NSLock()
        var decision = GuiClipboardWriteDecision(allow: false)
        let semaphore = DispatchSemaphore(value: 0)
        let generation = currentClipboardCancelGeneration()
        lock.beginMainWait()
        defer { lock.endMainWait() }
        lock.performOnMain { [weak self] in
            guard let self, !self.clipboardConfirmationCancelled(generation: generation) else {
                semaphore.signal()
                return
            }
            GuiClipboardSupport.presentWriteConfirmationSheetOnMain(request: request) { result in
                box.lock()
                decision = result
                box.unlock()
                semaphore.signal()
            }
        }
        let deadline = Date().addingTimeInterval(60.0)
        while !clipboardConfirmationCancelled(generation: generation) {
            if semaphore.wait(timeout: .now() + 0.02) == .success {
                box.lock()
                let result = decision
                box.unlock()
                return result
            }
            if Date() >= deadline { break }
        }
        return GuiClipboardWriteDecision(allow: false)
    }

    // MARK: - Scrollback compression

    private func memoryUsageFromCore() -> GhosttyMemoryUsage? {
        guard let usage = core.memoryUsage() else { return nil }
        return GhosttyMemoryUsage(
            compressionSupported: usage.compression_supported != 0,
            primaryPages: usage.primary_pages,
            primaryVirtualBytes: usage.primary_virtual_bytes,
            primaryResidentBytes: usage.primary_resident_bytes,
            primaryCompressedPages: usage.primary_compressed_pages,
            primaryCompressedBytes: usage.primary_compressed_bytes,
            primaryImageBytes: usage.primary_image_bytes,
            alternatePages: usage.alternate_pages,
            alternateVirtualBytes: usage.alternate_virtual_bytes,
            alternateResidentBytes: usage.alternate_resident_bytes,
            alternateCompressedPages: usage.alternate_compressed_pages,
            alternateCompressedBytes: usage.alternate_compressed_bytes,
            alternateImageBytes: usage.alternate_image_bytes
        )
    }

    public func memoryUsage() -> GhosttyMemoryUsage? {
        if state == .closed { return closedMemoryUsage }
        lock.lock(); defer { lock.unlock() }
        return memoryUsageFromCore()
    }

    public func compressionActivityToken() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        return core.compressionActivityToken()
    }

    private func emptyMemoryUsage() -> GhosttyMemoryUsage {
        GhosttyMemoryUsage(
            compressionSupported: false,
            primaryPages: 0,
            primaryVirtualBytes: 0,
            primaryResidentBytes: 0,
            primaryCompressedPages: 0,
            primaryCompressedBytes: 0,
            primaryImageBytes: 0,
            alternatePages: 0,
            alternateVirtualBytes: 0,
            alternateResidentBytes: 0,
            alternateCompressedPages: 0,
            alternateCompressedBytes: 0,
            alternateImageBytes: 0
        )
    }

    /// Performs one bounded compression step. Serialized with every other
    /// terminal operation under the session lock; never called while holding
    /// `compressionLock`.
    public func compressScrollbackStep(
        mode: GhosttyTerminalCompressionMode = GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL
    ) -> ScrollbackCompressionOutcome? {
        compressionLock.lock()
        let enabled = compressionEnabled
        compressionLock.unlock()
        guard enabled else {
            let mem = memoryUsage() ?? emptyMemoryUsage()
            return ScrollbackCompressionOutcome(result: .disabled, memory: mem)
        }
        lock.lock()
        guard let raw = core.compressScrollback(mode: Int32(truncatingIfNeeded: mode.rawValue)) else {
            lock.unlock()
            return nil
        }
        let result: ScrollbackCompressionOutcome.Result
        if raw.status == Int32(GHOSTTY_UNSUPPORTED.rawValue) {
            result = .unsupported
        } else if raw.status != Int32(GHOSTTY_SUCCESS.rawValue) {
            result = .invalid
        } else {
            switch raw.result {
            case Int32(GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING.rawValue):
                result = .pending
            case Int32(GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE.rawValue):
                result = .complete
            case Int32(GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED.rawValue):
                result = .unsupported
            default:
                result = .invalid
            }
        }
        let mem = memoryUsageFromCore() ?? emptyMemoryUsage()
        lock.unlock()
        if result == .unsupported {
            compressionLock.lock()
            compressionUnsupported = true
            invalidateCompressionScheduleLocked()
            compressionLock.unlock()
        }
        return ScrollbackCompressionOutcome(result: result, memory: mem)
    }

    private func invalidateCompressionScheduleLocked() {
        compressionGeneration &+= 1
        compressionStarted = false
        compressionWorkScheduled = false
    }

    private func updateCompressionScheduling(_ enabled: Bool) {
        compressionLock.lock()
        let wasEnabled = compressionEnabled
        compressionEnabled = enabled
        if enabled && !wasEnabled {
            compressionLastCompletedActivity = nil
        }
        if !enabled {
            // Cancel any queued tick; re-enabling starts a fresh schedule.
            invalidateCompressionScheduleLocked()
        }
        compressionLock.unlock()
        if enabled {
            startCompressionSchedulerIfNeeded()
        }
    }

    internal var isCompressionSchedulerStarted: Bool {
        compressionLock.lock(); defer { compressionLock.unlock() }
        return compressionStarted
    }

    internal var hasScheduledCompressionWork: Bool {
        compressionLock.lock(); defer { compressionLock.unlock() }
        return compressionWorkScheduled
    }

    internal var isCompressionUnsupportedOnThisPlatform: Bool {
        compressionLock.lock(); defer { compressionLock.unlock() }
        return compressionUnsupported
    }

    private func noteTerminalOutputForCompression() {
        let now = DispatchTime.now().uptimeNanoseconds
        compressionLock.lock()
        compressionLastOutputNs = now
        let enabled = compressionEnabled
        let unsupported = compressionUnsupported
        let closed = compressionClosed
        compressionLock.unlock()
        guard enabled, !unsupported, !closed else { return }
        startCompressionSchedulerIfNeeded()
    }

    private func startCompressionSchedulerIfNeeded() {
        compressionLock.lock()
        if compressionClosed || !compressionEnabled || compressionUnsupported || compressionWorkScheduled {
            compressionLock.unlock()
            return
        }
        compressionStarted = true
        let delay = compressionIdleDelay
        let generation = compressionGeneration
        compressionWorkScheduled = true
        compressionLock.unlock()
        compressionQueue.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.runCompressionTick(generation: generation)
        }
    }

    private func scheduleCompressionWork(after delay: TimeInterval) {
        compressionLock.lock()
        if compressionClosed || !compressionEnabled || compressionUnsupported
            || !compressionStarted || compressionWorkScheduled
        {
            compressionLock.unlock()
            return
        }
        let generation = compressionGeneration
        compressionWorkScheduled = true
        compressionLock.unlock()
        compressionQueue.asyncAfter(deadline: .now() + max(0, delay)) { [weak self] in
            self?.runCompressionTick(generation: generation)
        }
    }

    private func runCompressionTick(generation: UInt64) {
        guard beginAccess() else { return }
        defer { endAccess() }
        compressionLock.lock()
        guard generation == compressionGeneration else {
            compressionLock.unlock()
            return
        }
        compressionWorkScheduled = false
        let enabled = compressionEnabled
        let started = compressionStarted
        let unsupported = compressionUnsupported
        let closed = compressionClosed
        let lastOutput = compressionLastOutputNs
        let idleDelay = compressionIdleDelay
        let stepDelay = compressionStepDelay
        let lastCompleted = compressionLastCompletedActivity
        compressionLock.unlock()
        guard started, enabled, !unsupported, !closed else { return }

        let now = DispatchTime.now().uptimeNanoseconds
        let idleNs = UInt64(max(0, idleDelay) * 1_000_000_000)
        let threshold = lastOutput &+ idleNs
        if now < threshold {
            let remaining = Double(threshold - now) / 1_000_000_000
            scheduleCompressionWork(after: remaining)
            return
        }

        let tokenBefore = compressionActivityToken()
        if let tokenBefore, let lastCompleted, tokenBefore == lastCompleted {
            // No terminal activity since the last completed pass. Stay idle
            // until output notes new activity and restarts the schedule.
            return
        }
        if let mem = memoryUsage(), !mem.compressionSupported {
            compressionLock.lock()
            compressionUnsupported = true
            invalidateCompressionScheduleLocked()
            compressionLock.unlock()
            return
        }
        let outcome = compressScrollbackStep(mode: GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL)
        guard let outcome else { return }
        switch outcome.result {
        case .pending:
            scheduleCompressionWork(after: stepDelay)
        case .complete:
            // The pass covered the state at `tokenBefore`. If output arrived
            // while it ran, `tokenAfter` differs and another pass is needed;
            // recording `tokenAfter` would swallow that new activity.
            let tokenAfter = compressionActivityToken()
            compressionLock.lock()
            compressionLastCompletedActivity = tokenBefore ?? tokenAfter
            compressionLock.unlock()
            if let tokenBefore, let tokenAfter, tokenAfter != tokenBefore {
                scheduleCompressionWork(after: stepDelay)
            }
        case .unsupported:
            compressionLock.lock()
            compressionUnsupported = true
            invalidateCompressionScheduleLocked()
            compressionLock.unlock()
        case .disabled, .invalid:
            break
        }
    }

    public var onFrameDirty: (() -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onFrameDirty }
        set { lock.lock(); _onFrameDirty = newValue; lock.unlock() }
    }
    public var onTitleChanged: ((String) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onTitleChanged }
        set { lock.lock(); _onTitleChanged = newValue; lock.unlock() }
    }
    public var onPwdChanged: ((String) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onPwdChanged }
        set { lock.lock(); _onPwdChanged = newValue; lock.unlock() }
    }
    public var onBell: (() -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onBell }
        set { lock.lock(); _onBell = newValue; lock.unlock() }
    }
    public var onDesktopNotification: ((TerminalDesktopNotification) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onDesktopNotification }
        set { lock.lock(); _onDesktopNotification = newValue; lock.unlock() }
    }
    public var onProgressReport: ((TerminalProgressReport?) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onProgressReport }
        set { lock.lock(); _onProgressReport = newValue; lock.unlock() }
    }
    public var onCommandFinished: ((TerminalCommandFinishEvent) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onCommandFinished }
        set { lock.lock(); _onCommandFinished = newValue; lock.unlock() }
    }
    public var onProgramStatusChanged: ((ProgramStatusInfo?) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onProgramStatusChanged }
        set { lock.lock(); _onProgramStatusChanged = newValue; lock.unlock() }
    }
    public var onExited: ((Int32) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onExited }
        set { lock.lock(); _onExited = newValue; lock.unlock() }
    }
    public var onReset: (() -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _onReset }
        set { lock.lock(); _onReset = newValue; lock.unlock() }
    }

    public init(cols: UInt16 = 80, rows: UInt16 = 24, theme: TerminalTheme) {
        // Process-global PNG decoder registration must happen before any
        // thread touches the terminal library. The static once is synchronized
        // by Swift.
        GhosttySystemInterface.ensureInstalled()
        self._cols = max(2, cols)
        self._rows = max(2, rows)
        self.theme = theme
        self.currentColorScheme = theme.isLight ? GHOSTTY_COLOR_SCHEME_LIGHT : GHOSTTY_COLOR_SCHEME_DARK
        let hostBox = ClipboardHostBox()
        self.clipboardHostBox = hostBox
        self.core = try! GuiCoreSession(
            cols: self._cols,
            rows: self._rows,
            onClipboardRead: { req, reply in
                guard let session = hostBox.session else { return 0 }
                return session.handleHostClipboardRead(req: req, reply: reply, box: hostBox)
            },
            onClipboardWrite: { req, reply in
                guard let session = hostBox.session else { return 0 }
                return session.handleHostClipboardWrite(req: req, reply: reply, box: hostBox)
            }
        )
        hostBox.session = self
        try? core.setModeDefault(2027, enabled: true)
        mirrorKittyImageOptions(storageLimit: GuiConfig.defaultImageStorageLimit)
        applyTerminfoNameLocked()
        try? core.setXtversion(Self.defaultXtversionString())
        applyTheme(theme)
    }

    deinit {
        // `close()` is idempotent. A deinit is only the safety net for a
        // session its owner forgot to destroy; normal callers transition
        // through `close()` so the callback box and core are released in the
        // documented order.
        close()
    }

    private func resetSelectionGestureLocked() {
        try? core.resetSelectionGesture()
    }

    // MARK: - Notifications

    private func runOnMain(_ block: @escaping () -> Void) {
        let invoke = { [weak self] in
            guard let self, self.isActive else { return }
            block()
        }
        if Thread.isMainThread {
            invoke()
        } else {
            DispatchQueue.main.async(execute: invoke)
        }
    }

    private func notifyFrameDirty() {
        if Thread.isMainThread {
            let cb = onFrameDirty
            cb?()
            return
        }
        var schedule = false
        lock.lock()
        if _onFrameDirty != nil && !mainDirtyPending {
            mainDirtyPending = true
            schedule = true
        }
        lock.unlock()
        guard schedule else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.mainDirtyPending = false
            let cb = self._onFrameDirty
            self.lock.unlock()
            guard self.isActive else { return }
            cb?()
        }
    }

    private func handleExit(_ code: Int32) {
        lifecycleCondition.lock()
        if exitNotified || lifecycleState != .active {
            lifecycleCondition.unlock()
            return
        }
        exitNotified = true
        lifecycleCondition.unlock()
        stopTermiosPolling()
        lock.lock()
        passwordInputState = false
        let runtime = Date().timeIntervalSince(startedAt ?? Date())
        updateUI {
            $0.exited = true
            $0.exitCode = code
            $0.runtime = runtime
            $0.atPrompt = false
            $0.commandRunning = false
        }
        let cb = _onExited
        lock.unlock()
        if let cb {
            runOnMain { cb(code) }
        }
        notifyFrameDirty()
    }

    private func handleTitle(_ value: String) {
        lock.lock()
        updateUI { $0.title = value }
        let cb = _onTitleChanged
        lock.unlock()
        if let cb {
            runOnMain { cb(value) }
        }
    }

    private func handlePwd(_ value: String) {
        lock.lock()
        updateUI { $0.pwd = value }
        let cb = _onPwdChanged
        lock.unlock()
        if let cb {
            runOnMain { cb(value) }
        }
    }

    /// Mirrors Ghostty's Surface `.ring_bell`: ignore repeated bells within
    /// 100ms per surface.
    private func handleBell() {
        lock.lock()
        let now = nowNanoseconds()
        if let last = lastBellTimeNs {
            let elapsed = now >= last ? now - last : 0
            if elapsed < 100_000_000 {
                lock.unlock()
                return
            }
        }
        lastBellTimeNs = now
        let cb = _onBell
        lock.unlock()
        if let cb {
            runOnMain { cb() }
        }
    }

    private func handleDesktopNotification(title: String, body: String) {
        lock.lock()
        let enabled = desktopNotificationsEnabled
        let cb = _onDesktopNotification
        lock.unlock()
        guard enabled, let cb else { return }
        let notification = TerminalDesktopNotification(title: title, body: body)
        runOnMain { cb(notification) }
    }

    private func handleProgressReport(
        rawState: Int32,
        progress rawProgress: Int8
    ) {
        let state = TerminalProgressState(rawValue: Int(rawState)) ?? .remove
        let progress: Int? = rawProgress >= 0 ? min(100, Int(rawProgress)) : nil

        lock.lock()
        let enabled = progressStyleEnabled
        let cb = _onProgressReport
        if !enabled {
            progressReportActive = false
            lock.unlock()
            if let cb {
                runOnMain { cb(nil) }
            }
            return
        }
        if state == .remove {
            progressReportActive = false
            lock.unlock()
            if let cb {
                runOnMain { cb(nil) }
            }
            return
        }
        progressReportActive = true
        let report = TerminalProgressReport(state: state, progress: progress)
        lock.unlock()
        if let cb {
            runOnMain { cb(report) }
        }
    }

    private func handleSemanticPrompt(_ event: TerminalSemanticPromptEvent) {
        lock.lock()
        updateUI { $0.shellIntegrationEngaged = true }
        var finished: TerminalCommandFinishEvent?
        switch event.kind {
        case .promptStart, .inputStart:
            semanticPromptActive = true
            pendingPromptRowMark = true
            updateUI { $0.atPrompt = true; $0.commandRunning = false }
        case .outputStart:
            semanticPromptActive = false
            updateUI { $0.atPrompt = false; $0.commandRunning = true }
            // Ghostty's `end_input_start_output` semantic prompt step sends
            // `.start_command`; the timer starts here.
            commandStartNs = nowNanoseconds()
            commandLine = event.command
        case .commandEnd:
            semanticPromptActive = false
            updateUI { $0.atPrompt = false; $0.commandRunning = false }
            // Ghostty's `end_command` sends `.stop_command`; without a prior
            // OUTPUT_START there is no command timer and no finish event.
            if let start = commandStartNs {
                let now = nowNanoseconds()
                let elapsed = now >= start ? now - start : 0
                let command = commandLine.isEmpty ? nil : commandLine
                finished = TerminalCommandFinishEvent(
                    exitCode: event.exitCode,
                    hasExitCode: event.hasExitCode,
                    duration: GhosttyDuration(nanoseconds: elapsed),
                    command: command,
                    error: event.error.isEmpty ? nil : event.error
                )
            }
            commandStartNs = nil
            commandLine = ""
        case .invalid:
            break
        }
        let finishedCB = _onCommandFinished
        lock.unlock()
        if let finished, let cb = finishedCB {
            runOnMain { cb(finished) }
        }
    }

    private func handleRenderHold(_ held: Bool) {
        lock.lock()
        renderHeld = held
        updateUI { $0.renderHeld = held }
        lock.unlock()
    }

    private func dispatchCoreEventsLocked() {
        guard let events = try? core.pollEvents(), !events.isEmpty else { return }
        for event in events {
            switch event.kind {
            case 2:
                handleTitle(event.title)
            case 3:
                handlePwd(event.body)
            case 4:
                handleBell()
            case 6:
                let kind = TerminalSemanticPromptKind(rawValue: Int(event.a)) ?? .invalid
                let promptKind = Int((event.flags >> 1) & 0x7FFF)
                let hasExitCode = (event.flags & 1) != 0
                handleSemanticPrompt(TerminalSemanticPromptEvent(
                    kind: kind,
                    promptKind: promptKind,
                    hasExitCode: hasExitCode,
                    exitCode: Int32(truncatingIfNeeded: event.b),
                    command: event.title,
                    error: event.body
                ))
            case 9:
                handleProgressReport(
                    rawState: Int32(truncatingIfNeeded: event.a),
                    progress: Int8(truncatingIfNeeded: event.b)
                )
            case 10:
                handleDesktopNotification(title: event.title, body: event.body)
            case 11:
                handleProgramStatusEvent(event)
            case 14:
                handleResetCallback()
            case 15:
                handleRenderHold((event.flags & 1) != 0)
            default:
                break
            }
        }
    }

    private func handleProgramStatusEvent(_ event: GuiCoreEvent) {
        let id = core.programStatusText(which: 3)
        let isClear = event.a == Int64(GHOSTTY_PROGRAM_STATUS_STATE_CLEAR.rawValue)
        let state = ProgramState(rawValue: Int(event.a)) ?? .idle
        let kind = ProgramKind(rawValue: Int(event.flags & 0xFF)) ?? .none
        let info = isClear ? nil : ProgramStatusInfo(
            state: state,
            kind: kind,
            progress: Int(event.b),
            id: id,
            app: core.programStatusText(which: 2),
            title: event.title,
            message: event.body
        )
        runOnMain {
            if isClear {
                if self.statusTracker.clear(id: id) {
                    self.onProgramStatusChanged?(self.statusTracker.current)
                }
                return
            }
            if let info, self.statusTracker.apply(info) {
                self.onProgramStatusChanged?(self.statusTracker.current)
            }
        }
    }

    fileprivate func notePromptRowIds(_ ids: Set<UInt64>) {
        lock.lock()
        promptRowIds.formUnion(ids)
        if promptRowIds.count > 8192 {
            promptRowIds.removeAll(keepingCapacity: true)
            promptRowIds.formUnion(ids)
        }
        lock.unlock()
    }

    // MARK: - Lifecycle

    public func startShell(
        command: String,
        workingDirectory: String,
        environment overrideEnvironment: [String: String]? = nil,
        initialInput overrideInput: Data? = nil
    ) {
        guard beginAccess() else { return }
        defer { endAccess() }
        lock.lock()
        updateUI { $0.pwd = workingDirectory }
        ownShellIntegration = false
        ownShellIntegrationOverride = nil
        startedAt = Date()
        let cols = _cols
        let rows = _rows
        let shellIntegration = self.shellIntegration
        let features = self.shellIntegrationFeatures
        let term = self.termName
        let environment = overrideEnvironment ?? configuredEnvironment
        let inputSources = configuredInput
        lock.unlock()

        // Ghostty validates every input source at startup and sends nothing
        // at all if any is missing, unreadable or too large.
        let resolvedInput: Data?
        if let overrideInput {
            resolvedInput = overrideInput
        } else if inputSources.isEmpty {
            resolvedInput = nil
        } else {
            resolvedInput = TerminalInputSource.resolve(inputSources, workingDirectory: workingDirectory)
        }

        pty.onOutput = { [weak self] data in
            self?.enqueueParserWork { [weak self] in
                self?.processOutput(data)
            }
        }
        pty.onExit = { [weak self] code in
            // Queue exit behind every output chunk already read from the PTY:
            // the last batch must reach the frame before the exit notification,
            // and both must be delivered exactly once.
            self?.enqueueParserWork { [weak self] in
                self?.handleExit(code)
            }
        }
        lifecycleCondition.lock()
        processStopped = false
        exitNotified = false
        lifecycleCondition.unlock()
        let started = pty.start(
            command: command,
            workingDirectory: workingDirectory,
            cols: cols,
            rows: rows,
            shellIntegration: shellIntegration,
            shellIntegrationFeatures: features,
            term: term,
            environment: environment,
            initialInput: resolvedInput
        )
        lock.lock()
        ownShellIntegration = started && pty.integrationInjected
        lock.unlock()
        startCompressionSchedulerIfNeeded()
        startTermiosPolling()
    }

    private func startTermiosPolling() {
        stopTermiosPolling()
        let timer = DispatchSource.makeTimerSource(queue: parserQueue)
        timer.schedule(deadline: .now() + .milliseconds(200), repeating: .milliseconds(200))
        timer.setEventHandler { [weak self] in
            guard let self, self.beginAccess() else { return }
            defer { self.endAccess() }
            let active = self.pty.passwordInputActive
            self.lock.lock()
            let changed = active != self.passwordInputState
            self.passwordInputState = active
            self.lock.unlock()
            if changed { self.notifyFrameDirty() }
        }
        lock.lock()
        termiosTimer = timer
        lock.unlock()
        timer.resume()
    }

    private func stopTermiosPolling() {
        lock.lock()
        let timer = termiosTimer
        termiosTimer = nil
        lock.unlock()
        timer?.cancel()
    }

    public var executablePath: String { pty.executablePath }
    public var hasForegroundChild: Bool { pty.hasForegroundChild }

    public func pollWorkingDirectory() -> String? {
        pty.currentWorkingDirectory()
    }

    /// Final destruction. Moves Active -> Closing once, rejects new input and
    /// new work, cancels pending clipboard confirmations, detaches UI
    /// subscriptions, stops timers and PTY I/O, waits for in-flight parse and
    /// render accesses, clears native callbacks and finally releases the Rust
    /// session and its callback context. Calling it again is a no-op.
    public func close() {
        lifecycleCondition.lock()
        guard lifecycleState == .active else {
            lifecycleCondition.unlock()
            return
        }
        lifecycleState = .closing
        lifecycleCondition.unlock()

        // 1. Reject new input/new tasks: every entry point checks `state`;
        //    parser and render work already scheduled is counted in
        //    `activeAccesses` and is drained below.
        // 2. Cancel pending clipboard confirmations before waiting on the
        //    parser thread, which may be parked in a confirmation prompt.
        cancelPendingClipboardConfirmations()

        // 3. Unbind UI subscriptions and stop timers/IO.
        detachUI()
        stopTermiosPolling()
        compressionLock.lock()
        compressionClosed = true
        invalidateCompressionScheduleLocked()
        compressionLock.unlock()
        stopProcess()
        // Do not call back into the Rust core here: close() may be running
        // from inside a native clipboard callback while the VT lock is held.
        // The core is only released in finishClosing once accesses drain.
        lock.lock()
        frameReader = nil
        lock.unlock()

        lifecycleCondition.lock()
        let active = activeAccesses
        lifecycleCondition.unlock()
        if active > 0 {
            // Parser/render work is still in flight (possibly a confirmation
            // that needs the main thread). Never make the caller — especially
            // main — synchronously wait for it: finish on a worker once the
            // accesses drain.
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.finishClosing()
            }
            return
        }
        finishClosing()
    }

    private func finishClosing() {
        // 4. Wait for parser/render accesses already in flight. On the main
        //    thread this pumps the run loop so a main-thread confirmation can
        //    finish instead of deadlocking against the parser.
        waitForActiveAccesses()

        // No callback can still be reading the host reply scratch now.
        clipboardHostBox.clearReadScratch()
        clipboardHostBox.clearWriteScratch()
        clipboardHostBox.session = nil

        // 5. Clear native callbacks and release the Rust session/callback box.
        lock.lock()
        if closedMemoryUsage == nil {
            closedMemoryUsage = memoryUsageFromCore()
        }
        do {
            try core.clearCallbacks()
        } catch {
            // The handle may already be gone; close() is still idempotent.
        }
        let coreRef = core
        coreRef.close(completion: { [weak self] in
            self?.finishClose()
        })
        lock.unlock()
    }

    private func finishClose() {
        lifecycleCondition.lock()
        if lifecycleState == .closing {
            lifecycleState = .closed
        }
        lifecycleCondition.broadcast()
        lifecycleCondition.unlock()
    }

    /// Waits until final destruction has completed. On the main thread the
    /// run loop is pumped while waiting, matching GuiCoreSession's observable
    /// callback cleanup contract.
    public func waitUntilClosed(timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(max(0, timeout))
        while true {
            lifecycleCondition.lock()
            if lifecycleState == .closed {
                lifecycleCondition.unlock()
                return true
            }
            if Date() >= deadline {
                lifecycleCondition.unlock()
                return false
            }
            if Thread.isMainThread {
                lifecycleCondition.unlock()
                RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.002))
            } else {
                _ = lifecycleCondition.wait(until: Date().addingTimeInterval(0.01))
                lifecycleCondition.unlock()
            }
        }
    }

    private func processOutput(_ data: Data) {
        lock.lock()
        try? core.feedVT(data)
        dispatchCoreEventsLocked()
        if !activeSearchNeedle.isEmpty {
            finishSearchLocked()
        }
        updateOutputScrollPin()
        let actions = consumePostActionsLocked()
        lock.unlock()
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    /// Ghostty's `scroll-to-bottom = output`: when the bottom-right pin of the
    /// active screen changed (new content was added), scroll the viewport to
    /// the bottom. Tracking the grid ref's page + coordinates mirrors the
    /// renderer's `last_bottom_node` / `last_bottom_y` comparison.
    private func updateOutputScrollPin() {
        guard scrollToBottomOnOutput else { return }
        guard let raw = core.outputBottomPin(cols: _cols, rows: _rows) else { return }
        let pin = TerminalOutputBottomPin(node: raw.node, x: raw.x, y: raw.y)
        guard pin != lastOutputBottomPin else { return }
        lastOutputBottomPin = pin
        try? core.scrollToBottom()
    }

    /// Feed raw VT bytes directly (useful for testing and headless verification).
    public func feedVT(_ text: String) {
        guard beginAccess() else { return }
        defer { endAccess() }
        let bytes = Array(text.utf8)
        lock.lock()
        writeVTLocked(bytes: bytes)
        dispatchCoreEventsLocked()
        updateOutputScrollPin()
        let actions = consumePostActionsLocked()
        lock.unlock()
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    public func writeToPty(_ data: Data) {
        sendPty(data)
    }

    public func writeText(_ text: String) {
        guard !text.isEmpty else { return }
        sendPty(Data(text.utf8))
    }

    // MARK: - Cursor click to move

    /// True when this session's own launch planned Gui's own prompt
    /// integration (bash/zsh/fish). Derived from the launch plan, not from
    /// inherited environment variables, so nested or third-party shells that
    /// print OSC 133 markers cannot enable click-to-move.
    public var hasOwnShellIntegration: Bool {
        lock.lock(); defer { lock.unlock() }
        return ownShellIntegrationOverride ?? ownShellIntegration
    }

    /// Test hook to model the own-integration launch plan without spawning a
    /// shell. Production code only updates the flag from `startShell`.
    func setOwnShellIntegrationForTesting(_ injected: Bool) {
        lock.lock()
        ownShellIntegrationOverride = injected
        lock.unlock()
    }

    /// Computes the arrow key counts for a click at a viewport cell using
    /// Ghostty's `cl=line` algorithm over the public row/cell API. Returns nil
    /// when the session is not eligible (disabled, no own integration, not at
    /// a prompt, alternate screen, click outside the prompt input area, ...).
    /// A `.zero` result means the click landed on the cursor cell.
    public func promptClickMove(clickCol: Int, clickRow: Int) -> PromptClickMove? {
        lock.lock(); defer { lock.unlock() }
        guard cursorClickToMoveEnabled, (ownShellIntegrationOverride ?? ownShellIntegration)
        else { return nil }
        return promptClickMoveLocked(clickCol: clickCol, clickRow: clickRow)
    }

    /// Applies `promptClickMove` and writes the resulting DECCKM-aware left or
    /// right arrow sequence to the PTY in one write outside the session lock.
    /// Returns true only when at least one arrow was sent.
    @discardableResult
    public func applyPromptClickMove(clickCol: Int, clickRow: Int) -> Bool {
        lock.lock()
        guard cursorClickToMoveEnabled, (ownShellIntegrationOverride ?? ownShellIntegration),
              let move = promptClickMoveLocked(clickCol: clickCol, clickRow: clickRow)
        else {
            lock.unlock()
            return false
        }
        let applicationCursorKeys = (try? core.modeEnabled(1)) ?? false
        lock.unlock()
        guard !move.isEmpty else { return false }

        let leftArrow: [UInt8] = applicationCursorKeys ? [0x1b, 0x4f, 0x44] : [0x1b, 0x5b, 0x44]
        let rightArrow: [UInt8] = applicationCursorKeys ? [0x1b, 0x4f, 0x43] : [0x1b, 0x5b, 0x43]
        var data = Data()
        data.reserveCapacity((move.left + move.right) * leftArrow.count)
        for _ in 0..<move.left { data.append(contentsOf: leftArrow) }
        for _ in 0..<move.right { data.append(contentsOf: rightArrow) }
        sendPty(data)
        return true
    }

    private func promptClickMoveLocked(
        clickCol: Int,
        clickRow: Int
    ) -> PromptClickMove? {
        let cols = Int(_cols)
        let rows = Int(_rows)
        guard cols > 0, rows > 0,
              clickCol >= 0, clickCol < cols,
              clickRow >= 0, clickRow < rows
        else { return nil }

        guard core.activeScreen() == Int32(GHOSTTY_TERMINAL_SCREEN_PRIMARY.rawValue) else {
            return nil
        }
        guard core.cursorAtPrompt() else { return nil }
        guard let cursorScreen = core.cursorScreenCell() else { return nil }
        let canonicalCursorCol = cursorScreen.col
        let canonicalCursorRow = cursorScreen.row

        guard let cursorCell = promptClickCellLocked(
            screenX: canonicalCursorCol,
            screenY: canonicalCursorRow
        ) else { return nil }

        let cursorCellIsInput: Bool
        if cursorCell.semantic == .input {
            cursorCellIsInput = true
        } else if cursorCell.semantic == .output && !cursorCell.hasText {
            // Ghostty checks `cursor.semantic_content == .input` as well as
            // the page cell, so a cursor resting on the blank cell after the
            // last typed character still counts as input. libghostty-vt does
            // not expose cursor.semantic_content; infer it from the cell to
            // the left on the same row (wide characters leave an input
            // spacer tail there).
            if canonicalCursorCol > 0,
               let left = promptClickCellLocked(
                   screenX: canonicalCursorCol - 1,
                   screenY: canonicalCursorRow
               ),
               left.semantic == .input {
                cursorCellIsInput = true
            } else {
                cursorCellIsInput = false
            }
        } else {
            cursorCellIsInput = false
        }
        guard cursorCellIsInput else { return nil }
        let cursorPageCellIsInput = cursorCell.semantic == .input

        guard let clickScreen = core.viewportToScreen(col: clickCol, row: clickRow) else {
            return nil
        }

        return PromptClickMoveCalculator.calculate(
            cols: cols,
            cursorCol: canonicalCursorCol,
            cursorRow: canonicalCursorRow,
            cursorCellIsInput: cursorCellIsInput,
            cursorPageCellIsInput: cursorPageCellIsInput,
            clickCol: clickScreen.col,
            clickRow: clickScreen.row,
            rowAt: { screenY in
                self.promptClickRowLocked(screenY: screenY, cols: cols)
            }
        )
    }

    private func promptClickRowLocked(
        screenY: Int,
        cols: Int
    ) -> PromptClickRowInfo? {
        guard screenY >= 0 else { return nil }
        guard let info = core.promptRowInfo(screenY: screenY, cols: cols) else {
            return nil
        }

        let semanticPrompt: PromptClickRowPrompt
        switch info.semanticPrompt {
        case Int32(GHOSTTY_ROW_SEMANTIC_PROMPT.rawValue):
            semanticPrompt = .prompt
        case Int32(GHOSTTY_ROW_SEMANTIC_PROMPT_CONTINUATION.rawValue):
            semanticPrompt = .promptContinuation
        default:
            semanticPrompt = .none
        }

        let cells = info.cells.map { cell in
            PromptClickCellInfo(
                semantic: Self.mapPromptSemantic(cell.semantic),
                wide: Self.mapPromptWide(cell.wide),
                hasText: cell.has_text != 0
            )
        }
        return PromptClickRowInfo(
            wrap: info.wrap,
            wrapContinuation: info.wrapContinuation,
            semanticPrompt: semanticPrompt,
            cells: cells
        )
    }

    private func promptClickCellLocked(
        screenX: Int,
        screenY: Int
    ) -> PromptClickCellInfo? {
        guard screenX >= 0, screenY >= 0 else { return nil }
        guard let info = core.promptRowInfo(screenY: screenY, cols: screenX + 1),
              let cell = info.cells.last
        else { return nil }
        return PromptClickCellInfo(
            semantic: Self.mapPromptSemantic(cell.semantic),
            wide: Self.mapPromptWide(cell.wide),
            hasText: cell.has_text != 0
        )
    }

    private static func mapPromptSemantic(_ raw: Int32) -> PromptClickCellSemantic {
        switch raw {
        case 1:
            return .input
        case 2:
            return .prompt
        default:
            return .output
        }
    }

    private static func mapPromptWide(_ raw: Int32) -> PromptClickCellWidth {
        switch raw {
        case 1:
            return .wide
        case 2:
            return .spacerTail
        case 3:
            return .spacerHead
        default:
            return .narrow
        }
    }

    public func resize(cols: UInt16, rows: UInt16, cellWidthPx: UInt32, cellHeightPx: UInt32) {
        guard beginAccess() else { return }
        defer { endAccess() }
        let clampedCols = max(2, cols)
        let clampedRows = max(2, rows)
        let cw = max(1, cellWidthPx)
        let ch = max(1, cellHeightPx)
        lock.lock()
        let geometryChanged = clampedCols != _cols || clampedRows != _rows || cw != _cellWidthPx || ch != _cellHeightPx
        let wasHeld = renderHeld
        guard geometryChanged || wasHeld else {
            lock.unlock()
            return
        }
        _cols = clampedCols
        _rows = clampedRows
        _cellWidthPx = cw
        _cellHeightPx = ch
        if geometryChanged {
            let widthPx = UInt16(min(Int(UInt16.max), Int(clampedCols) * Int(cw)))
            let heightPx = UInt16(min(Int(UInt16.max), Int(clampedRows) * Int(ch)))
            pty.resize(cols: clampedCols, rows: clampedRows, widthPx: widthPx, heightPx: heightPx)
        }
        _ = try? core.resize(
            cols: clampedCols,
            rows: clampedRows,
            cellWidthPx: cw,
            cellHeightPx: ch
        )
        dispatchCoreEventsLocked()
        lastOutputBottomPin = nil
        updateOutputScrollPin()
        lock.unlock()
        if geometryChanged || wasHeld {
            notifyFrameDirty()
            noteTerminalOutputForCompression()
        }
    }

    /// Private directory the Kitty temporary-file medium may read from.
    /// Mirrors Ghostty's `allWithTempDir(...)`: file and shared-memory mediums
    /// are enabled, and temporary files are accepted only under this
    /// directory (and the library's built-in temp roots). Created/re-ensured
    /// on every config apply so a cleaned temp root does not strand the medium.
    private static func ensureKittyImageTempDirectory() -> String? {
        let fm = FileManager.default
        let url = fm.temporaryDirectory.appendingPathComponent("gui-kitty-images", isDirectory: true)
        var isDirectory: ObjCBool = false
        let exists = fm.fileExists(atPath: url.path, isDirectory: &isDirectory)
        if !exists || !isDirectory.boolValue {
            do {
                try fm.createDirectory(
                    at: url,
                    withIntermediateDirectories: true,
                    attributes: [.posixPermissions: 0o700]
                )
            } catch {
                return nil
            }
        }
        try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url.path
    }

    /// Apply the Kitty Graphics protocol options that libghostty-vt exposes
    /// per terminal. The library copies the temp-file directory string.
    private func applyKittyImageOptionsLocked(storageLimit: UInt32) {
        mirrorKittyImageOptions(storageLimit: storageLimit)
    }

    public func applyConfig(_ config: GuiConfig, theme: TerminalTheme) {
        var clearProgressCallback: ((TerminalProgressReport?) -> Void)?
        lock.lock()
        self.minimumContrast = config.minimumContrast
        self.shellIntegration = config.shellIntegration
        self.shellIntegrationFeatures = config.shellIntegrationFeatures
        self.cursorClickToMoveEnabled = config.cursorClickToMove
        self.scrollToBottomOnOutput = config.scrollToBottom.output
        self.clipboardPolicy = config.clipboardRead
        self._clipboardWritePolicy = config.clipboardWrite
        self.clipboardCodepointMap = config.clipboardCodepointMap
        self.selectionWordChars = config.selectionWordChars
        self.clickRepeatIntervalMs = config.clickRepeatInterval
        self.configuredEnvironment = config.env
        self.configuredInput = config.input
        self.desktopNotificationsEnabled = config.desktopNotifications
        self.progressStyleEnabled = config.progressStyle
        if !config.progressStyle {
            // Ghostty's progress_report action clears the visible progress
            // when progress-style is disabled. Do it on config reload too.
            progressReportActive = false
            clearProgressCallback = _onProgressReport
        }
        if !configApplied {
            configApplied = true
            applyModeDefaultLocked(config.graphemeWidthMethod)
        }
        // Applied on every config load/reload: the storage limit changes
        // dynamically (0 disables and drops stored images) and the
        // medium options are re-asserted with the temp-file directory.
        applyKittyImageOptionsLocked(storageLimit: config.imageStorageLimit)
        let configuredTerm = config.term.trimmingCharacters(in: .whitespacesAndNewlines)
        termName = configuredTerm.isEmpty ? "xterm-256color" : configuredTerm
        applyTerminfoNameLocked()
        lock.unlock()
        if let clearProgressCallback {
            runOnMain { clearProgressCallback(nil) }
        }
        mirrorConfigToCore(config)
        updateCompressionScheduling(config.scrollbackCompression)
        applyTheme(theme)
    }

    public func applyTheme(_ theme: TerminalTheme) {
        lock.lock()
        self.theme = theme
        mirrorThemeToCore(theme)

        let newScheme: GhosttyColorScheme = theme.isLight ? GHOSTTY_COLOR_SCHEME_LIGHT : GHOSTTY_COLOR_SCHEME_DARK
        let schemeChanged = newScheme != currentColorScheme
        currentColorScheme = newScheme
        let shouldReport = themeInitialized && schemeChanged
            && ((try? core.modeEnabled(2031)) ?? false)
        let report = shouldReport ? encodeColorSchemeReportLocked(newScheme) : Data()
        themeInitialized = true
        lock.unlock()
        if !report.isEmpty {
            sendPty(report)
        }
        notifyFrameDirty()
    }

    public func clearScreen() {
        guard beginAccess() else { return }
        defer { endAccess() }
        lock.lock()
        let atPrompt = readUI { $0.atPrompt }
        writeVTLocked(bytes: Array("\u{1b}[3J".utf8))
        var ptyBytes: Data?
        if atPrompt {
            writeVTLocked(bytes: Array("\u{1b}[2J".utf8))
            ptyBytes = Data([0x0C])
        } else {
            writeVTLocked(bytes: Array("\u{1b}[1J".utf8))
        }
        dispatchCoreEventsLocked()
        let actions = consumePostActionsLocked()
        lock.unlock()
        if let ptyBytes { sendPty(ptyBytes) }
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    public func resetTerminal() {
        guard beginAccess() else { return }
        defer { endAccess() }
        lock.lock()
        try? core.feedVT("\u{1b}c")
        flushCoreOutputLocked()
        dispatchCoreEventsLocked()
        performResetCleanupLocked()
        resetNotificationPending = true
        let actions = consumePostActionsLocked()
        lock.unlock()
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    private func postWriteVT(bytes: Array<UInt8>) {
        writeVTLocked(bytes: bytes)
        dispatchCoreEventsLocked()
        updateOutputScrollPin()
        let actions = consumePostActionsLocked()
        lock.unlock()
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    public func writeVt(_ text: String) {
        guard !text.isEmpty, beginAccess() else { return }
        defer { endAccess() }
        let bytes = Array(text.utf8)
        lock.lock()
        postWriteVT(bytes: bytes)
    }

    public func writeNotice(_ text: String) {
        writeVt("\r\n\u{1b}[1;31m\(text)\u{1b}[0m\r\n")
    }

    public func prepareRestored(text: String, banner: String) {
        writeVt("\u{1b}[?1049l\u{1b}[?1000l\u{1b}[?1002l\u{1b}[?1003l\u{1b}[?1006l\u{1b}[?2004l\u{1b}[?25h\u{1b}[?7h\u{1b}[0m")
        if !text.isEmpty {
            writeVt(text)
        }
        scrollToBottom()
        if !banner.isEmpty {
            writeVt("\r\n\u{1b}[2m\(banner)\u{1b}[0m\r\n")
        }
    }

    public func encodeSnapshot() -> Data? {
        lock.lock()
        defer { lock.unlock() }
        let maxBytes = 128 * 1024 * 1024
        guard let data = try? core.snapshotEncode(), !data.isEmpty else { return nil }
        if data.count > maxBytes { return nil }
        return data
    }

    // MARK: - Scrolling

    public func scrollViewport(deltaRows: Int) {
        guard deltaRows != 0 else { return }
        lock.lock(); defer { lock.unlock() }
        try? core.scroll(delta: Int64(deltaRows))
        notifyFrameDirty()
    }

    public func scrollToRow(_ row: Int) {
        lock.lock(); defer { lock.unlock() }
        try? core.scrollTo(UInt64(max(0, row)))
        notifyFrameDirty()
    }

    public func scrollToTop() {
        lock.lock(); defer { lock.unlock() }
        try? core.scrollToTop()
        notifyFrameDirty()
    }

    public func scrollToBottom() {
        lock.lock(); defer { lock.unlock() }
        try? core.scrollToBottom()
        notifyFrameDirty()
    }

    /// Ghostty `scroll_page_up` / `scroll_page_down`: one full grid row count,
    /// matching `Surface.zig`'s `size.grid().rows`.
    public func scrollPage(up: Bool) {
        let rowCount = Int(rows)
        guard rowCount > 0 else { return }
        scrollViewport(deltaRows: up ? -rowCount : rowCount)
    }

    /// Ghostty `scroll_page_fractional`: positive scrolls down, negative up.
    /// Truncates toward zero like `@intFromFloat(@trunc(fraction * rows))`.
    public func scrollPageFractional(_ fraction: Double) {
        guard fraction.isFinite else { return }
        let rowCount = Int(rows)
        guard rowCount > 0 else { return }
        let product = (fraction * Double(rowCount)).rounded(.towardZero)
        guard product.isFinite else { return }
        // Clamp before converting so extreme keybind values cannot trap.
        let limit = 1_000_000_000.0
        let delta = Int(max(-limit, min(limit, product)))
        scrollViewport(deltaRows: delta)
    }

    /// Ghostty `scroll_page_lines`.
    public func scrollPageLines(_ lines: Int) {
        scrollViewport(deltaRows: lines)
    }

    public func jumpToPrompt(delta: Int) {
        guard delta != 0 else { return }
        lock.lock(); defer { lock.unlock() }
        try? core.scrollPrompt(delta: Int64(delta))
        notifyFrameDirty()
    }

    public func scrollbarState() -> GhosttyTerminalScrollbar? {
        lock.lock(); defer { lock.unlock() }
        guard let sb = try? core.scrollbar() else { return nil }
        return GhosttyTerminalScrollbar(total: sb.total, offset: sb.offset, len: sb.len)
    }

    public func scrollToSelection() {
        lock.lock(); defer { lock.unlock() }
        try? core.scrollToSelection()
    }

    public var isMouseTrackingActive: Bool {
        guard beginAccess() else { return false }
        defer { endAccess() }
        return (try? core.mouseTrackingActive()) ?? false
    }

    /// Pointer shape requested by the application through OSC 22. Resets to
    /// text on an empty report or terminal reset, matching libghostty-vt.
    public var mouseShape: GhosttyMouseShape {
        lock.lock(); defer { lock.unlock() }
        guard let raw = core.mouseShape() else { return GHOSTTY_MOUSE_SHAPE_TEXT }
        return GhosttyMouseShape(rawValue: UInt32(truncatingIfNeeded: raw))
    }

    public var isBracketedPasteActive: Bool {
        guard beginAccess() else { return false }
        defer { endAccess() }
        return (try? core.modeEnabled(2004)) ?? false
    }

    // MARK: - Paste

    public func pasteBracketedEmpty() {
        guard isBracketedPasteActive else { return }
        sendPty(Data("\u{1b}[200~\u{1b}[201~".utf8))
    }

    public func pasteText(_ text: String) {
        guard !text.isEmpty, beginAccess() else { return }
        defer { endAccess() }
        lock.lock(); defer { lock.unlock() }
        try? core.paste(text)
        flushCoreOutputLocked()
    }

    private func flushCoreOutputLocked() {
        guard let output = try? core.drainOutput(), !output.isEmpty else { return }
        sendPty(output)
    }

    // MARK: - Key Encoding

    public func encodeAndSendKey(
        key: GhosttyKey,
        action: GhosttyKeyAction = GHOSTTY_KEY_ACTION_PRESS,
        mods: GhosttyMods,
        consumedMods: GhosttyMods = 0,
        utf8: String?,
        unshiftedCodepoint: UInt32
    ) -> Bool {
        guard beginAccess() else { return false }
        defer { endAccess() }
        lock.lock(); defer { lock.unlock() }
        let bytes = utf8.map { Data($0.utf8) } ?? Data()
        try? core.sendKeyEx(
            key: Int32(truncatingIfNeeded: key.rawValue),
            mods: UInt32(mods),
            utf8: bytes,
            action: UInt32(action.rawValue),
            unshifted: unshiftedCodepoint,
            consumedMods: UInt32(consumedMods)
        )
        guard let output = try? core.drainOutput(), !output.isEmpty else { return false }
        sendPty(output)
        return true
    }

    // MARK: - Mouse Encoding

    public func encodeAndSendMouse(
        action: GhosttyMouseAction,
        button: GhosttyMouseButton?,
        mods: GhosttyMods,
        positionPx: CGPoint,
        screenSizePx: CGSize,
        cellWidthPx: UInt32,
        cellHeightPx: UInt32,
        paddingLeftPx: UInt32,
        paddingTopPx: UInt32,
        paddingRightPx: UInt32,
        paddingBottomPx: UInt32,
        anyButtonPressed: Bool
    ) {
        guard beginAccess() else { return }
        defer { endAccess() }
        lock.lock(); defer { lock.unlock() }
        guard let output = try? core.encodeMouseEx(
            action: Int32(truncatingIfNeeded: action.rawValue),
            button: Int32(truncatingIfNeeded: button?.rawValue ?? 0),
            mods: UInt32(mods),
            positionX: Float(positionPx.x),
            positionY: Float(positionPx.y),
            screenWidth: UInt32(max(1, screenSizePx.width)),
            screenHeight: UInt32(max(1, screenSizePx.height)),
            cellWidth: max(1, cellWidthPx),
            cellHeight: max(1, cellHeightPx),
            paddingLeft: paddingLeftPx,
            paddingTop: paddingTopPx,
            paddingRight: paddingRightPx,
            paddingBottom: paddingBottomPx,
            anyButtonPressed: anyButtonPressed
        ), !output.isEmpty else { return }
        sendPty(output)
    }

    // MARK: - Selection

    private func bumpSelectionGenerationIfChanged(_ changed: Bool) {
        guard changed else { return }
        bumpSelectionGeneration()
        notifyFrameDirty()
    }

    public func setSelection(startCol: Int, startRow: Int, endCol: Int, endRow: Int, rectangle: Bool = false) {
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.setSelectionRect(
            startCol: startCol,
            startRow: startRow,
            endCol: endCol,
            endRow: endRow,
            rectangle: rectangle
        )) ?? false
        bumpSelectionGenerationIfChanged(changed)
    }

    public func setSelectionScreen(startCol: Int, startRow: Int, endCol: Int, endRow: Int, rectangle: Bool = false) {
        lock.lock(); defer { lock.unlock() }
        let total = (try? core.scrollbar().total) ?? UInt64(max(0, Int(_rows)))
        let maxRow = max(0, Int(total) - 1)
        let y1 = max(0, min(maxRow, startRow))
        let y2 = max(0, min(maxRow, endRow))
        let changed = (try? core.setSelectionScreenRect(
            startCol: startCol,
            startRow: y1,
            endCol: endCol,
            endRow: y2,
            rectangle: rectangle
        )) ?? false
        bumpSelectionGenerationIfChanged(changed)
    }

    public func selectWord(col: Int, row: Int) {
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.selectWord(col: col, row: row, boundaries: selectionWordChars)) ?? false
        bumpSelectionGenerationIfChanged(changed)
    }

    /// Nearest word between two viewport cells. Mirrors the double-click drag
    /// semantics used by the selection gesture.
    @discardableResult
    public func selectWordBetween(
        startCol: Int,
        startRow: Int,
        endCol: Int,
        endRow: Int
    ) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.selectWordBetween(
            startCol: startCol,
            startRow: startRow,
            endCol: endCol,
            endRow: endRow,
            boundaries: selectionWordChars
        )) ?? false
        bumpSelectionGenerationIfChanged(changed)
        return changed
    }

    /// Double-click-and-drag word selection: asks for the nearest word search
    /// in both directions and combines the two word bounds, matching Ghostty's
    /// `dragSelectionWord` and the selection gesture's word drag behavior.
    @discardableResult
    public func selectWordsBetween(
        startCol: Int,
        startRow: Int,
        endCol: Int,
        endRow: Int
    ) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.selectWordsBetween(
            startCol: startCol,
            startRow: startRow,
            endCol: endCol,
            endRow: endRow,
            boundaries: selectionWordChars
        )) ?? false
        bumpSelectionGenerationIfChanged(changed)
        return changed
    }

    /// Line selection through the shared core: handles soft-wrapped lines,
    /// trims leading/trailing whitespace by default, and stops at semantic
    /// prompt boundaries like Ghostty's triple-click.
    @discardableResult
    public func selectLine(
        row: Int,
        col: Int = 0,
        semanticPromptBoundary: Bool = true
    ) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.selectLine(
            row: row,
            col: col,
            semanticPromptBoundary: semanticPromptBoundary
        )) ?? false
        bumpSelectionGenerationIfChanged(changed)
        return changed
    }

    /// Selects all selectable content, including scrollback, matching
    /// Ghostty's `select_all` binding. Returns false (leaving any existing
    /// selection untouched) when there is no selectable content.
    @discardableResult
    public func selectAll() -> Bool {
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.selectAll()) ?? false
        bumpSelectionGenerationIfChanged(changed)
        return changed
    }

    /// Semantic command-output selection under a viewport cell. Returns false
    /// and leaves any existing selection alone when the cell is not output or
    /// there is no semantic prompt information.
    @discardableResult
    public func selectOutput(col: Int, row: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.selectOutput(col: col, row: row)) ?? false
        bumpSelectionGenerationIfChanged(changed)
        return changed
    }

    public func clearSelection() {
        lock.lock(); defer { lock.unlock() }
        try? core.clearSelection()
        bumpSelectionGeneration()
        notifyFrameDirty()
    }

    // MARK: - Selection Gesture

    /// Click-repeat interval in nanoseconds: `click-repeat-interval` when set,
    /// otherwise macOS' system double-click interval (or 500ms when the system
    /// reports nothing), matching Ghostty's config finalize step.
    public static func effectiveClickRepeatIntervalNanoseconds(
        configuredMilliseconds: UInt32,
        systemInterval: TimeInterval? = nil
    ) -> UInt64 {
        if configuredMilliseconds > 0 {
            return UInt64(configuredMilliseconds) &* 1_000_000
        }
        let interval = systemInterval ?? NSEvent.doubleClickInterval
        if interval.isFinite, interval > 0 {
            return UInt64((interval * 1_000_000_000).rounded())
        }
        return 500_000_000
    }

    private static func convertGestureResult(_ result: GuiSelectionGestureResult) -> SelectionGestureOutcome {
        var outcome = SelectionGestureOutcome()
        outcome.producedSelection = result.producedSelection
        outcome.clearedSelection = result.clearedSelection
        outcome.clickCount = result.clickCount
        outcome.dragged = result.dragged
        switch result.autoscroll {
        case 1: outcome.autoscroll = .up
        case 2: outcome.autoscroll = .down
        default: outcome.autoscroll = .none
        }
        switch result.behavior {
        case 1: outcome.behavior = .word
        case 2: outcome.behavior = .line
        case 3: outcome.behavior = .output
        default: outcome.behavior = .cell
        }
        return outcome
    }

    /// Feeds a left-button press to the shared core's selection gesture.
    /// Single clicks return no selection and clear an existing selection;
    /// double/triple clicks select a word/line (or command output when
    /// Ctrl/Super is held).
    public func selectionGesturePress(
        positionPx: CGPoint,
        timeNs: UInt64,
        ctrlOrSuper: Bool,
        geometry: TerminalSelectionGeometry
    ) -> SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        let interval = Self.effectiveClickRepeatIntervalNanoseconds(
            configuredMilliseconds: clickRepeatIntervalMs
        )
        let result = (try? core.selectionGesturePress(
            positionX: Double(positionPx.x),
            positionY: Double(positionPx.y),
            timeNs: timeNs,
            ctrlOrSuper: ctrlOrSuper,
            columns: geometry.columns,
            rows: geometry.rows,
            cellWidth: geometry.cellWidthPx,
            cellHeight: geometry.cellHeightPx,
            paddingLeft: geometry.paddingLeftPx,
            paddingTop: geometry.paddingTopPx,
            screenHeight: geometry.screenHeightPx,
            repeatIntervalNs: interval,
            boundaries: selectionWordChars
        )) ?? GuiSelectionGestureResult()
        let outcome = Self.convertGestureResult(result)
        if outcome.producedSelection || outcome.clearedSelection {
            bumpSelectionGeneration()
            notifyFrameDirty()
        }
        return outcome
    }

    /// Feeds a left-button drag to the selection gesture and installs the
    /// resulting selection (including rectangular and word/line/output drags).
    public func selectionGestureDrag(
        positionPx: CGPoint,
        geometry: TerminalSelectionGeometry,
        rectangle: Bool
    ) -> SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        let result = (try? core.selectionGestureDrag(
            positionX: Double(positionPx.x),
            positionY: Double(positionPx.y),
            rectangle: rectangle,
            columns: geometry.columns,
            rows: geometry.rows,
            cellWidth: geometry.cellWidthPx,
            cellHeight: geometry.cellHeightPx,
            paddingLeft: geometry.paddingLeftPx,
            paddingTop: geometry.paddingTopPx,
            screenHeight: geometry.screenHeightPx,
            boundaries: selectionWordChars
        )) ?? GuiSelectionGestureResult()
        let outcome = Self.convertGestureResult(result)
        if outcome.producedSelection || outcome.clearedSelection {
            bumpSelectionGeneration()
            notifyFrameDirty()
        }
        return outcome
    }

    /// Feeds one autoscroll timer tick. The core scrolls the viewport by
    /// exactly one row, continues the drag at the pointer's viewport cell and
    /// reports the resulting selection and autoscroll direction.
    public func selectionGestureAutoscrollTick(
        positionPx: CGPoint,
        geometry: TerminalSelectionGeometry,
        rectangle: Bool
    ) -> SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        let result = (try? core.selectionGestureAutoscrollTick(
            positionX: Double(positionPx.x),
            positionY: Double(positionPx.y),
            rectangle: rectangle,
            columns: geometry.columns,
            rows: geometry.rows,
            cellWidth: geometry.cellWidthPx,
            cellHeight: geometry.cellHeightPx,
            paddingLeft: geometry.paddingLeftPx,
            paddingTop: geometry.paddingTopPx,
            screenHeight: geometry.screenHeightPx,
            boundaries: selectionWordChars
        )) ?? GuiSelectionGestureResult()
        let outcome = Self.convertGestureResult(result)
        if outcome.producedSelection || outcome.clearedSelection {
            bumpSelectionGeneration()
            notifyFrameDirty()
        }
        return outcome
    }

    /// Feeds a left-button release. Passing a position lets the gesture record
    /// whether the pointer moved off the pressed cell; leaving it out records
    /// the pointer as not having mapped to a valid cell.
    public func selectionGestureRelease(
        positionPx: CGPoint? = nil,
        geometry: TerminalSelectionGeometry? = nil
    ) -> SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        let hasPosition = positionPx != nil && geometry != nil
        let result = (try? core.selectionGestureRelease(
            hasPosition: hasPosition,
            positionX: Double(positionPx?.x ?? 0),
            positionY: Double(positionPx?.y ?? 0),
            columns: geometry?.columns ?? 0,
            rows: geometry?.rows ?? 0,
            cellWidth: geometry?.cellWidthPx ?? 1,
            cellHeight: geometry?.cellHeightPx ?? 1,
            paddingLeft: geometry?.paddingLeftPx ?? 0,
            paddingTop: geometry?.paddingTopPx ?? 0,
            screenHeight: geometry?.screenHeightPx ?? 1
        )) ?? GuiSelectionGestureResult()
        let outcome = Self.convertGestureResult(result)
        if outcome.producedSelection || outcome.clearedSelection {
            bumpSelectionGeneration()
            notifyFrameDirty()
        }
        return outcome
    }

    /// Feeds a deep press (force/trackpad pressure) during an active left
    /// drag: selects the pressed word and consumes the clicks/drag state.
    public func selectionGestureDeepPress() -> SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        let result = (try? core.selectionGestureDeepPress(boundaries: selectionWordChars))
            ?? GuiSelectionGestureResult()
        let outcome = Self.convertGestureResult(result)
        if outcome.producedSelection || outcome.clearedSelection {
            bumpSelectionGeneration()
            notifyFrameDirty()
        }
        return outcome
    }

    /// Cancels any active click sequence and releases the gesture's tracked
    /// pin. Used when mouse reporting takes over or the pointer is lost.
    public func resetSelectionGesture() {
        lock.lock(); defer { lock.unlock() }
        try? core.resetSelectionGesture()
    }

    /// Current gesture state snapshot (click count, dragged, autoscroll, behavior).
    public var selectionGestureState: SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        let result = (try? core.selectionGestureState()) ?? GuiSelectionGestureResult()
        return Self.convertGestureResult(result)
    }

    public var selectionGeneration: UInt64 {
        readUI { $0.selectionGeneration }
    }

    private func bumpSelectionGeneration() {
        updateUI { $0.selectionGeneration &+= 1 }
    }

    /// Flattened viewport cell range of the active selection, inclusive,
    /// clamped to the viewport. Mirrors Ghostty's `selectedRange()` offsets.
    public func selectionViewportRange() -> NSRange {
        lock.lock(); defer { lock.unlock() }
        guard let range = try? core.selectionViewportRange(cols: _cols, rows: _rows) else {
            return NSRange(location: 0, length: 0)
        }
        return NSRange(location: Int(range.location), length: Int(range.length))
    }

    /// Top-left viewport cell of the active selection, used for QuickLook and
    /// IME anchoring.
    public func selectionTopLeftViewportCell() -> (col: Int, row: Int)? {
        lock.lock(); defer { lock.unlock() }
        let cell: (col: Int, row: Int)?
        do {
            cell = try core.selectionTopLeftViewportCell()
        } catch {
            cell = nil
        }
        guard let cell else { return nil }
        return (cell.col, cell.row)
    }

    public var hasSelection: Bool {
        lock.lock(); defer { lock.unlock() }
        return (try? core.hasSelection()) ?? false
    }

    public func copySelection(trimTrailingSpaces: Bool = true) -> String? {
        format(selectionOnly: true, emit: GHOSTTY_FORMATTER_FORMAT_PLAIN, trimTrailingSpaces: trimTrailingSpaces)
    }

    public func formatSelection(emit: GhosttyFormatterFormat, trimTrailingSpaces: Bool = true) -> String? {
        format(selectionOnly: true, emit: emit, trimTrailingSpaces: trimTrailingSpaces)
    }

    public func formatScreen(emit: GhosttyFormatterFormat, trimTrailingSpaces: Bool = false) -> String? {
        format(selectionOnly: false, emit: emit, trimTrailingSpaces: trimTrailingSpaces)
    }

    public func copyScreen(trimTrailingSpaces: Bool = false) -> String? {
        formatScreen(emit: GHOSTTY_FORMATTER_FORMAT_PLAIN, trimTrailingSpaces: trimTrailingSpaces)
    }

    public func copySelectionVT() -> String? {
        formatSelection(emit: GHOSTTY_FORMATTER_FORMAT_VT, trimTrailingSpaces: false)
    }

    public func copySelectionHTML() -> String? {
        formatSelection(emit: GHOSTTY_FORMATTER_FORMAT_HTML, trimTrailingSpaces: false)
    }

    private func format(selectionOnly: Bool, emit: GhosttyFormatterFormat, trimTrailingSpaces: Bool) -> String? {
        lock.lock(); defer { lock.unlock() }
        guard let data = try? core.formatFull(
            emit: UInt32(truncatingIfNeeded: emit.rawValue),
            selectionOnly: selectionOnly,
            historyOnly: false,
            trim: trimTrailingSpaces,
            unwrap: true
        ) else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        if emit == GHOSTTY_FORMATTER_FORMAT_PLAIN, !clipboardCodepointMap.isEmpty {
            return clipboardCodepointMap.apply(to: text)
        }
        return text
    }

    /// Formats the scrollback history (`write_scrollback_file`). Returns nil
    /// when there is no history or the terminal is on the alternate screen.
    public func formatHistory(
        emit: GhosttyFormatterFormat = GHOSTTY_FORMATTER_FORMAT_PLAIN,
        trimTrailingSpaces: Bool = false
    ) -> String? {
        lock.lock(); defer { lock.unlock() }
        guard let data = try? core.formatFull(
            emit: UInt32(truncatingIfNeeded: emit.rawValue),
            selectionOnly: false,
            historyOnly: true,
            trim: trimTrailingSpaces,
            unwrap: true
        ) else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        if emit == GHOSTTY_FORMATTER_FORMAT_PLAIN, !clipboardCodepointMap.isEmpty {
            return clipboardCodepointMap.apply(to: text)
        }
        return text
    }

    public func adjustSelection(dx: Int, dy: Int) {
        let adjustment: Int32
        if dx < 0 { adjustment = 0 }
        else if dx > 0 { adjustment = 1 }
        else if dy < 0 { adjustment = 2 }
        else if dy > 0 { adjustment = 3 }
        else { return }
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.adjustSelection(adjustment: adjustment)) ?? false
        bumpSelectionGenerationIfChanged(changed)
    }

    /// Applies one of Ghostty's ten `adjust_selection` directions.
    public func adjustSelection(direction: String) -> Bool {
        let adjustment: Int32
        switch direction {
        case "left": adjustment = 0
        case "right": adjustment = 1
        case "up": adjustment = 2
        case "down": adjustment = 3
        case "home": adjustment = 4
        case "end": adjustment = 5
        case "page_up": adjustment = 6
        case "page_down": adjustment = 7
        case "beginning_of_line": adjustment = 8
        case "end_of_line": adjustment = 9
        default: return false
        }
        lock.lock(); defer { lock.unlock() }
        let changed = (try? core.adjustSelection(adjustment: adjustment)) ?? false
        bumpSelectionGenerationIfChanged(changed)
        return changed
    }

    public func hyperlinkURI(col: Int, row: Int) -> String? {
        guard beginAccess() else { return nil }
        defer { endAccess() }
        let c = UInt16(clamping: max(0, col))
        let r = UInt16(clamping: max(0, row))
        guard let uri = try? core.hyperlink(col: c, row: r) else { return nil }
        return uri
    }

    /// All viewport cells sharing the OSC 8 hyperlink at (col, row), along
    /// with its URI. Matches Ghostty's hovered-link cell set: a link may wrap
    /// across rows, so every viewport cell with the same URI is included.
    public func hyperlinkRange(col: Int, row: Int) -> (uri: String, cells: Set<Int>)? {
        let colCount = Int(_cols)
        let rowCount = Int(_rows)
        guard col >= 0, col < colCount, row >= 0, row < rowCount else { return nil }
        guard let target = hyperlinkURI(col: col, row: row) else { return nil }
        var cells = Set<Int>()
        for y in 0..<rowCount {
            for x in 0..<colCount where hyperlinkURI(col: x, row: y) == target {
                cells.insert(y * 65536 + x)
            }
        }
        guard !cells.isEmpty else { return nil }
        return (target, cells)
    }

    // MARK: - Search

    private func finishSearchLocked() {
        var iterations = 0
        while iterations < 200 {
            guard let complete = try? core.searchTick(budgetMs: 12) else { return }
            if complete { return }
            iterations += 1
        }
    }

    public func updateSearch(needle: String) -> (selectedIndex: Int?, total: Int) {
        lock.lock(); defer { lock.unlock() }
        activeSearchNeedle = needle
        try? core.searchSet(needle.isEmpty ? nil : needle)
        if needle.isEmpty {
            notifyFrameDirty()
            return (nil, 0)
        }
        finishSearchLocked()
        guard let initial = try? core.searchStats() else { return (nil, 0) }
        if initial.total > 0 {
            try? core.searchStep(forward: true)
            finishSearchLocked()
        }
        guard let stats = try? core.searchStats() else { return (nil, 0) }
        notifyFrameDirty()
        return (stats.selected.map { Int($0) }, Int(stats.total))
    }

    public func searchNext() -> (selectedIndex: Int?, total: Int) {
        lock.lock(); defer { lock.unlock() }
        try? core.searchStep(forward: true)
        guard let stats = try? core.searchStats() else { return (nil, 0) }
        notifyFrameDirty()
        return (stats.selected.map { Int($0) }, Int(stats.total))
    }

    public func searchPrevious() -> (selectedIndex: Int?, total: Int) {
        lock.lock(); defer { lock.unlock() }
        try? core.searchStep(forward: false)
        guard let stats = try? core.searchStats() else { return (nil, 0) }
        notifyFrameDirty()
        return (stats.selected.map { Int($0) }, Int(stats.total))
    }

    // MARK: - Kitty Graphics

    /// The Kitty image options as libghostty-vt reports them for the active
    /// screen. Internal so tests can verify the options against the C API
    /// contract instead of implementation constants.
    struct KittyImageOptionSnapshot: Equatable, Sendable {
        var storageLimit: UInt64
        var fileEnabled: Bool
        var tempFileDirectory: String
        var sharedMemoryEnabled: Bool
    }

    func kittyImageOptionsSnapshot() -> KittyImageOptionSnapshot? {
        lock.lock(); defer { lock.unlock() }
        guard let options = core.kittyImageOptions() else { return nil }
        return KittyImageOptionSnapshot(
            storageLimit: options.storageLimit,
            fileEnabled: options.fileEnabled,
            tempFileDirectory: options.tempFileDirectory,
            sharedMemoryEnabled: options.sharedMemoryEnabled
        )
    }

    public func kittyImage(id: UInt32) -> TerminalKittyImage? {
        guard beginAccess() else { return nil }
        defer { endAccess() }
        guard let info = try? core.kittyImageInfo(UInt64(id)) else { return nil }
        let pixels = (try? core.kittyImagePixels(UInt64(id))) ?? Data()
        return TerminalKittyImage(
            width: Int(info.w),
            height: Int(info.h),
            format: Int(info.format),
            generation: info.generation,
            pixels: pixels
        )
    }

    public func kittyAnimationTick(nowMs: UInt64) -> UInt64? {
        guard beginAccess() else { return nil }
        defer { endAccess() }
        return try? core.kittyAnimationTick(nowMs: nowMs)
    }

    // MARK: - Frame Extraction

    public func extractFrame() -> TerminalFrame {
        guard beginAccess() else {
            let bg = theme.background
            let fg = theme.foreground
            let c = Int(_cols)
            let r = Int(_rows)
            return TerminalFrame(
                cols: c, rows: r,
                defaultBg: bg, defaultFg: fg,
                cursor: TerminalCursorState(), scrollbar: TerminalScrollbarState(),
                cellsByRow: [], searchMatchCells: [], activeSearchCells: []
            )
        }
        defer { endAccess() }
        lock.lock()
        if frameReader == nil {
            frameReader = TerminalRenderFrameReader(session: self)
        }
        let reader = frameReader
        lock.unlock()

        var rowsOut: [[TerminalCell]] = []
        var extracted: TerminalRenderMeta?
        if let meta = reader?.readFrame({ meta, row in
            extracted = meta
            rowsOut.append(row.readCells())
        }) {
            extracted = meta
        }
        guard let meta = extracted else {
            lock.lock()
            let bg = theme.background
            let fg = theme.foreground
            let c = Int(_cols)
            let r = Int(_rows)
            lock.unlock()
            return TerminalFrame(
                cols: c, rows: r,
                defaultBg: bg, defaultFg: fg,
                cursor: TerminalCursorState(), scrollbar: TerminalScrollbarState(),
                cellsByRow: [], searchMatchCells: [], activeSearchCells: []
            )
        }
        return TerminalFrame(
            cols: meta.cols,
            rows: meta.rows,
            defaultBg: meta.defaultBg,
            defaultFg: meta.defaultFg,
            cursor: meta.cursor,
            scrollbar: meta.scrollbar,
            cellsByRow: rowsOut,
            searchMatchCells: meta.searchMatchCells,
            activeSearchCells: meta.activeSearchCells
        )
    }

    private func mirrorKittyImageOptions(storageLimit: UInt32) {
        try? core.setKittyImageOptions(
            storageLimit: UInt64(storageLimit),
            fileEnabled: true,
            tempFileDirectory: Self.ensureKittyImageTempDirectory(),
            sharedMemoryEnabled: true
        )
    }

    private func mirrorThemeToCore(_ theme: TerminalTheme) {
        func packed(_ color: Rgb) -> UInt32 {
            (UInt32(color.r) << 16) | (UInt32(color.g) << 8) | UInt32(color.b)
        }
        var palette = [UInt32](repeating: 0, count: 256)
        for (index, color) in theme.palette.enumerated() where index < 256 {
            palette[index] = packed(color)
        }
        let flags: UInt32 = theme.cursor != nil ? UInt32(GUI_THEME_FLAG_CURSOR) : 0
        let native = GuiTheme(
            fg: packed(theme.foreground),
            bg: packed(theme.background),
            cursor: theme.cursor.map(packed) ?? 0,
            flags: flags,
            palette: palette
        )
        try? core.applyTheme(native)
    }

    private func mirrorConfigToCore(_ config: GuiConfig) {
        try? core.setMinimumContrast(Float(config.minimumContrast))
        let maxBytes = config.scrollbackLimit >= UInt64(Int.max) ? Int.max : Int(config.scrollbackLimit)
        let maxLines = config.scrollbackLimitLines.map {
            $0 >= UInt64(Int.max) ? Int.max : Int($0)
        } ?? 0
        try? core.setScrollbackLimits(maxBytes: maxBytes, maxLines: maxLines)
        mirrorKittyImageOptions(storageLimit: config.imageStorageLimit)
        try? core.setTitleReport(config.titleReport)
        try? core.setEnquiryResponse(config.enquiryResponse)
        try? core.setClipboardPolicies(
            readAllowed: config.clipboardRead != .deny,
            writeAllowed: config.clipboardWrite != .deny,
            writeLimitBytes: config.clipboardWriteLimitBytes ?? UInt64.max
        )
        if let format = config.rawValues["osc-color-report-format"] {
            try? core.setOscColorReportFormat(format)
        }
    }

    fileprivate func acquireCoreFrame() -> GuiCoreFrame? {
        guard isActive else { return nil }
        return try? core.acquireFrame()
    }

    fileprivate var frameDefaultCursorColor: Rgb? {
        lock.lock(); defer { lock.unlock() }
        return theme.cursor
    }

    fileprivate func framePasswordInputActive() -> Bool {
        lock.lock(); defer { lock.unlock() }
        return passwordInputState || pty.passwordInputActive
    }

    static func defaultXtversionString() -> String {
        let info = Bundle.main.infoDictionary
        let name = info?["CFBundleName"] as? String
        let version = info?["CFBundleShortVersionString"] as? String
        if name == "Gui", let version, !version.isEmpty {
            return "Gui \(version)"
        }
        return "Gui 1.0.0"
    }

    private static func normalizeOsc7Path(_ raw: String) -> String {
        if raw.hasPrefix("file://"), let url = URL(string: raw) {
            return url.path
        }
        return raw
    }
}

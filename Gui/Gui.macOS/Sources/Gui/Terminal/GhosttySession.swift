import AppKit
import Foundation
import GhosttyVt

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

/// One viewport row borrowed from the render state. `readCells` is only
/// valid while the enclosing `readRenderFrame` callback is running.
public final class TerminalRenderRowReader {
    public let y: Int
    public let dirty: Bool
    public let id: UInt64
    private let cellsHandle: GhosttyRenderStateRowCells
    private let cols: Int
    private let defaultBg: Rgb
    private let defaultFg: Rgb
    private let palette: [Rgb]
    private let minimumContrast: Double

    fileprivate init(
        y: Int,
        dirty: Bool,
        id: UInt64,
        cellsHandle: GhosttyRenderStateRowCells,
        cols: Int,
        defaultBg: Rgb,
        defaultFg: Rgb,
        palette: [Rgb],
        minimumContrast: Double
    ) {
        self.y = y
        self.dirty = dirty
        self.id = id
        self.cellsHandle = cellsHandle
        self.cols = cols
        self.defaultBg = defaultBg
        self.defaultFg = defaultFg
        self.palette = palette
        self.minimumContrast = minimumContrast
    }

    public func readCells() -> [TerminalCell] {
        var cells: [TerminalCell] = []
        cells.reserveCapacity(cols)
        var colIndex = 0
        while ghostty_render_state_row_cells_next(cellsHandle) {
            var rawCell: GhosttyCell = 0
            ghostty_render_state_row_cells_get(cellsHandle, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_RAW, &rawCell)

            var wideVal = GHOSTTY_CELL_WIDE_NARROW
            ghostty_cell_get(rawCell, GHOSTTY_CELL_DATA_WIDE, &wideVal)
            if wideVal == GHOSTTY_CELL_WIDE_SPACER_TAIL || wideVal == GHOSTTY_CELL_WIDE_SPACER_HEAD {
                colIndex += 1
                continue
            }
            let cellWidth = wideVal == GHOSTTY_CELL_WIDE_WIDE ? 2 : 1

            var style = GhosttyStyle()
            ghostty_render_state_row_cells_get(cellsHandle, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_STYLE, &style)

            var cFg = GhosttyColorRgb(r: defaultFg.r, g: defaultFg.g, b: defaultFg.b)
            let hasFg = ghostty_render_state_row_cells_get(cellsHandle, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_FG_COLOR, &cFg) == GHOSTTY_SUCCESS
            var fg = hasFg ? Rgb(cFg.r, cFg.g, cFg.b) : defaultFg

            var cBg = GhosttyColorRgb(r: defaultBg.r, g: defaultBg.g, b: defaultBg.b)
            let hasBg = ghostty_render_state_row_cells_get(cellsHandle, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_BG_COLOR, &cBg) == GHOSTTY_SUCCESS
            var bg: Rgb? = hasBg ? Rgb(cBg.r, cBg.g, cBg.b) : nil

            var selected = false
            ghostty_render_state_row_cells_get(cellsHandle, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_SELECTED, &selected)

            let flags = style.flags
            let inverse = (flags & StyleFlags.inverse) != 0
            if inverse {
                let oldFg = fg
                fg = bg ?? defaultBg
                bg = oldFg
            }

            if minimumContrast > 1.0 {
                fg = Contrast.enforce(fg: fg, bg: bg ?? defaultBg, minimum: minimumContrast)
            }

            let ulStyle = Int((flags >> 8) & 0x7)
            var ulColor: Rgb?
            if ulStyle != 0 {
                switch style.underline_color.tag {
                case UInt8(GHOSTTY_STYLE_COLOR_RGB.rawValue):
                    let rgb = style.underline_color.value.rgb
                    ulColor = Rgb(rgb.r, rgb.g, rgb.b)
                case UInt8(GHOSTTY_STYLE_COLOR_PALETTE.rawValue):
                    let idx = Int(style.underline_color.value.palette)
                    if idx >= 0 && idx < palette.count {
                        ulColor = palette[idx]
                    }
                default:
                    ulColor = nil
                }
            }

            var graphemeLen: UInt32 = 0
            ghostty_render_state_row_cells_get(cellsHandle, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_LEN, &graphemeLen)

            var text = ""
            if graphemeLen > 0 {
                var byteCount = max(8, Int(graphemeLen) * 4)
                for _ in 0..<2 {
                    var buffer = [UInt8](repeating: 0, count: byteCount)
                    var got = false
                    var required = 0
                    buffer.withUnsafeMutableBufferPointer { bytes in
                        var gb = GhosttyBuffer(ptr: bytes.baseAddress, cap: bytes.count, len: 0)
                        let res = ghostty_render_state_row_cells_get(
                            cellsHandle,
                            GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_UTF8,
                            &gb
                        )
                        if res == GHOSTTY_SUCCESS, gb.len > 0, let base = bytes.baseAddress {
                            text = String(bytes: UnsafeBufferPointer(start: base, count: gb.len), encoding: .utf8) ?? ""
                            got = true
                        } else if res == GHOSTTY_OUT_OF_SPACE {
                            required = gb.len
                        }
                    }
                    if got || required <= byteCount { break }
                    byteCount = required
                }
                if text.isEmpty {
                    var cp: UInt32 = 0
                    if ghostty_cell_get(rawCell, GHOSTTY_CELL_DATA_CODEPOINT, &cp) == GHOSTTY_SUCCESS,
                       cp > 0, let scalar = UnicodeScalar(cp)
                    {
                        text = String(scalar)
                    }
                }
            }

            if !text.isEmpty || bg != nil || ulStyle != 0 || selected || (flags & (StyleFlags.strikethrough | StyleFlags.overline)) != 0 {
                cells.append(TerminalCell(
                    text: text,
                    col: colIndex,
                    width: cellWidth,
                    fg: fg,
                    bg: bg,
                    underlineColor: ulColor,
                    bold: (flags & StyleFlags.bold) != 0,
                    italic: (flags & StyleFlags.italic) != 0,
                    faint: (flags & StyleFlags.faint) != 0,
                    strikethrough: (flags & StyleFlags.strikethrough) != 0,
                    overline: (flags & StyleFlags.overline) != 0,
                    invisible: (flags & StyleFlags.invisible) != 0,
                    underlineStyle: ulStyle,
                    selected: selected,
                    fgExplicit: hasFg,
                    inverse: inverse
                ))
            }
            colIndex += 1
        }
        return cells
    }
}

struct TerminalRenderAuxiliary {
    var scrollbar: TerminalScrollbarState
    var searchMatchCells: Set<Int>
    var activeSearchCells: Set<Int>
    var selectionHash: Int
    var selectionRows: Set<Int>
    var palette: [Rgb]
    var minimumContrast: Double
    var defaultCursorColor: Rgb?
    var passwordInput: Bool
    var promptRowIds: Set<UInt64>
    var semanticPromptActive: Bool
    var markPendingPromptRow: Bool
}

/// Owns its own render state handles and can be driven from any single
/// thread (the session uses one for frame extraction, the render worker
/// uses another for live drawing).
public final class TerminalRenderFrameReader {
    private weak var session: GhosttySession?
    private var renderState: GhosttyRenderState?
    private var rowIterator: GhosttyRenderStateRowIterator?
    private var rowCells: GhosttyRenderStateRowCells?
    private var imageIterator: GhosttyRenderStateImageIterator?

    public init(session: GhosttySession) {
        self.session = session
        var rs: GhosttyRenderState?
        ghostty_render_state_new(nil, &rs)
        self.renderState = rs
        var ri: GhosttyRenderStateRowIterator?
        ghostty_render_state_row_iterator_new(nil, &ri)
        self.rowIterator = ri
        var rc: GhosttyRenderStateRowCells?
        ghostty_render_state_row_cells_new(nil, &rc)
        self.rowCells = rc
        var ii: GhosttyRenderStateImageIterator?
        ghostty_render_state_image_iterator_new(nil, &ii)
        self.imageIterator = ii
    }

    deinit {
        if let ii = imageIterator { ghostty_render_state_image_iterator_free(ii) }
        if let rc = rowCells { ghostty_render_state_row_cells_free(rc) }
        if let ri = rowIterator { ghostty_render_state_row_iterator_free(ri) }
        if let rs = renderState { ghostty_render_state_free(rs) }
    }

    @discardableResult
    public func readFrame(
        _ rowHandler: (TerminalRenderMeta, TerminalRenderRowReader) -> Void
    ) -> TerminalRenderMeta? {
        guard let session, let rs = renderState, let ri = rowIterator, let rc = rowCells else {
            return nil
        }
        guard let aux = session.beginRenderUpdate(on: rs) else { return nil }
        ghostty_render_state_end_update(rs)

        var rsCols: UInt16 = 0
        var rsRows: UInt16 = 0
        ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_COLS, &rsCols)
        ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_ROWS, &rsRows)

        var dirty: GhosttyRenderStateDirty = GHOSTTY_RENDER_STATE_DIRTY_FALSE
        ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_DIRTY, &dirty)

        var colors = GhosttyRenderStateColors()
        colors.size = MemoryLayout<GhosttyRenderStateColors>.stride
        ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_COLORS, &colors)

        let defaultBg = Rgb(colors.background.r, colors.background.g, colors.background.b)
        let defaultFg = Rgb(colors.foreground.r, colors.foreground.g, colors.foreground.b)

        var cCursor = GhosttyRenderStateCursor()
        cCursor.size = MemoryLayout<GhosttyRenderStateCursor>.stride
        ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_CURSOR, &cCursor)

        let cursorState = TerminalCursorState(
            visible: cCursor.visible,
            inViewport: cCursor.viewport_has_value,
            col: Int(cCursor.viewport_x),
            row: Int(cCursor.viewport_y),
            wideTail: cCursor.wide_tail,
            blinking: cCursor.blinking,
            style: Int(cCursor.visual_style.rawValue),
            color: colors.cursor_has_value
                ? Rgb(colors.cursor.r, colors.cursor.g, colors.cursor.b)
                : aux.defaultCursorColor,
            passwordInput: cCursor.password_input || aux.passwordInput
        )

        var meta = TerminalRenderMeta(
            cols: Int(rsCols),
            rows: Int(rsRows),
            defaultBg: defaultBg,
            defaultFg: defaultFg,
            cursor: cursorState,
            scrollbar: aux.scrollbar,
            fullDirty: dirty == GHOSTTY_RENDER_STATE_DIRTY_FULL,
            searchMatchCells: aux.searchMatchCells,
            activeSearchCells: aux.activeSearchCells,
            selectionHash: aux.selectionHash,
            selectionRows: aux.selectionRows,
            imagePlacements: readImagePlacements(renderState: rs)
        )

        var riHandle: GhosttyRenderStateRowIterator? = ri
        ghostty_render_state_get(rs, GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR, &riHandle)

        // The C API exposes no per-row semantic prompt metadata, so prompt
        // rows are approximated from row identity (kept across scrollback)
        // and the semantic prompt callback state.
        var promptViewportRows = Set<Int>()
        var newPromptRowIds = Set<UInt64>()
        let cursorPromptRow = cursorState.inViewport ? cursorState.row : nil

        var rowIndex = 0
        while ghostty_render_state_row_iterator_next(ri) {
            var rowDirty = false
            ghostty_render_state_row_get(ri, GHOSTTY_RENDER_STATE_ROW_DATA_DIRTY, &rowDirty)
            var rowId = GhosttyRenderStateRowId()
            ghostty_render_state_row_get(ri, GHOSTTY_RENDER_STATE_ROW_DATA_ID, &rowId)
            var viewportY: Int32 = Int32(rowIndex)
            ghostty_render_state_row_get(ri, GHOSTTY_RENDER_STATE_ROW_DATA_VIEWPORT_Y, &viewportY)
            var rcHandle: GhosttyRenderStateRowCells? = rc
            ghostty_render_state_row_get(ri, GHOSTTY_RENDER_STATE_ROW_DATA_CELLS, &rcHandle)

            let idHash = GhosttySession.rowIdHash(rowId)
            let y = Int(viewportY)
            let cursorMarked = cursorPromptRow == y
                && (aux.semanticPromptActive || (aux.markPendingPromptRow && y == cursorState.row))
            if aux.promptRowIds.contains(idHash) || cursorMarked {
                promptViewportRows.insert(y)
                if !aux.promptRowIds.contains(idHash) {
                    newPromptRowIds.insert(idHash)
                }
            }

            if let rcHandle {
                let reader = TerminalRenderRowReader(
                    y: y,
                    dirty: rowDirty,
                    id: idHash,
                    cellsHandle: rcHandle,
                    cols: Int(rsCols),
                    defaultBg: defaultBg,
                    defaultFg: defaultFg,
                    palette: aux.palette,
                    minimumContrast: aux.minimumContrast
                )
                rowHandler(meta, reader)
            }
            rowIndex += 1
        }

        if !newPromptRowIds.isEmpty {
            session.notePromptRowIds(newPromptRowIds)
        }
        meta.promptRows = promptViewportRows
        ghostty_render_state_clean(rs)
        return meta
    }

    private func readImagePlacements(renderState rs: GhosttyRenderState) -> [TerminalImagePlacement] {
        guard let iterator = imageIterator else { return [] }
        var iteratorHandle: GhosttyRenderStateImageIterator? = iterator
        guard ghostty_render_state_get(
            rs,
            GHOSTTY_RENDER_STATE_DATA_IMAGE_ITERATOR,
            &iteratorHandle
        ) == GHOSTTY_SUCCESS else { return [] }

        var result: [TerminalImagePlacement] = []
        while ghostty_render_state_image_iterator_next(iterator) {
            var protocolValue: GhosttyImageProtocol = GHOSTTY_IMAGE_PROTOCOL_KITTY
            guard ghostty_render_state_image_get(
                iterator,
                GHOSTTY_RENDER_STATE_IMAGE_DATA_PROTOCOL,
                &protocolValue
            ) == GHOSTTY_SUCCESS, protocolValue == GHOSTTY_IMAGE_PROTOCOL_KITTY else { continue }

            var layer: GhosttyImageLayer = GHOSTTY_IMAGE_LAYER_BELOW_BACKGROUND
            var z: Int32 = 0
            var imageID: UInt32 = 0
            var placementID: UInt32 = 0
            var generation: UInt64 = 0
            var viewportCol: Int32 = 0
            var viewportRow: Int32 = 0
            var gridCols: UInt32 = 0
            var gridRows: UInt32 = 0
            var offsetX: UInt32 = 0
            var offsetY: UInt32 = 0
            var pixelWidth: UInt32 = 0
            var pixelHeight: UInt32 = 0
            var sourceX: UInt32 = 0
            var sourceY: UInt32 = 0
            var sourceWidth: UInt32 = 0
            var sourceHeight: UInt32 = 0
            var kittyKind: GhosttyRenderStateKittyPlacementKind = GHOSTTY_RENDER_STATE_KITTY_PLACEMENT_KIND_FIXED

            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_LAYER, &layer)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_Z, &z)
            guard ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_ID, &imageID) == GHOSTTY_SUCCESS,
                  ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_GENERATION, &generation) == GHOSTTY_SUCCESS
            else { continue }
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_PLACEMENT_ID, &placementID)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_COL, &viewportCol)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_ROW, &viewportRow)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_COLS, &gridCols)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_GRID_ROWS, &gridRows)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_X, &offsetX)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_Y, &offsetY)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_WIDTH, &pixelWidth)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_HEIGHT, &pixelHeight)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_X, &sourceX)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_Y, &sourceY)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_WIDTH, &sourceWidth)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_HEIGHT, &sourceHeight)
            ghostty_render_state_image_get(iterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_KITTY_KIND, &kittyKind)

            result.append(TerminalImagePlacement(
                layer: Int(layer.rawValue),
                z: z,
                imageID: imageID,
                placementID: placementID,
                generation: generation,
                viewportCol: viewportCol,
                viewportRow: viewportRow,
                gridCols: gridCols,
                gridRows: gridRows,
                cellOffsetX: offsetX,
                cellOffsetY: offsetY,
                pixelWidth: pixelWidth,
                pixelHeight: pixelHeight,
                sourceX: sourceX,
                sourceY: sourceY,
                sourceWidth: sourceWidth,
                sourceHeight: sourceHeight,
                kittyKind: Int(kittyKind.rawValue)
            ))
        }
        return result
    }

    public func readKittyImage(id: UInt32) -> TerminalKittyImage? {
        session?.kittyImage(id: id)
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
/// `libghostty-vt`'s `GhosttySelectionGestureGeometry` needs the column count,
/// cell width, left padding and surface height for drag threshold and
/// autoscroll decisions, while the caller still has to map a surface pixel
/// position to a viewport cell (which also needs the cell height and top
/// padding). Keeping all of it in one value keeps press, drag and autoscroll
/// ticks on the same coordinate system.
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

    var ghosttyGeometry: GhosttySelectionGestureGeometry {
        GhosttySelectionGestureGeometry(
            columns: columns,
            cell_width: cellWidthPx,
            padding_left: paddingLeftPx,
            screen_height: screenHeightPx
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

public final class GhosttySession: @unchecked Sendable {
    private let lock = SessionLock()
    private let uiLock = NSLock()
    private var uiState = SessionUIState()
    private var terminal: GhosttyTerminal?
    private var keyEncoder: GhosttyKeyEncoder?
    private var keyEvent: GhosttyKeyEvent?
    private var mouseEncoder: GhosttyMouseEncoder?
    private var mouseEvent: GhosttyMouseEvent?
    private var searchHandle: GhosttySearch?
    private var formatter: GhosttyFormatter?
    private var frameReader: TerminalRenderFrameReader?
    private var selectionGesture: GhosttySelectionGesture?
    private var selectionPressEvent: GhosttySelectionGestureEvent?
    private var selectionReleaseEvent: GhosttySelectionGestureEvent?
    private var selectionDragEvent: GhosttySelectionGestureEvent?
    private var selectionAutoscrollEvent: GhosttySelectionGestureEvent?
    private var selectionDeepPressEvent: GhosttySelectionGestureEvent?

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
    private var deferredSearchFrees: [GhosttySearch] = []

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
    private var enquiryStorage: UnsafeMutablePointer<UInt8>?
    private var enquiryLength = 0
    private var xtversionStorage: UnsafeMutablePointer<UInt8>?
    private var xtversionLength = 0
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
        lock.lock(); defer { lock.unlock() }
        return (_cols, _rows, _cellWidthPx, _cellHeightPx)
    }

    public func scrollbackRowCount() -> Int? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var value: Int = 0
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SCROLLBACK_ROWS, &value) == GHOSTTY_SUCCESS else {
            return nil
        }
        return value
    }

    public func totalRowCount() -> Int? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var value: Int = 0
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_TOTAL_ROWS, &value) == GHOSTTY_SUCCESS else {
            return nil
        }
        return value
    }

    /// Reports the effective configured byte limit, or nil when unlimited or
    /// when the library has no value.
    public func reportedScrollbackMaxBytes() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var value: UInt64 = 0
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_BYTES, &value) == GHOSTTY_SUCCESS else {
            return nil
        }
        if value == UInt64.max { return nil }
        return value
    }

    /// Reports the effective configured line limit, or nil when unlimited or
    /// when the library has no value.
    public func reportedScrollbackMaxLines() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var value: UInt64 = 0
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SCROLLBACK_MAX_LINES, &value) == GHOSTTY_SUCCESS else {
            return nil
        }
        if value == UInt64.max { return nil }
        return value
    }
    /// Reports the configured Kitty clipboard write limit in bytes.
    /// `UInt64.max` represents unlimited.
    public func reportedClipboardWriteLimitBytes() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var value: UInt64 = 0
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CLIPBOARD_WRITE_MAX_BYTES, &value) == GHOSTTY_SUCCESS else {
            return nil
        }
        return value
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
        guard !data.isEmpty else { return }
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
        var searchesToFree: [GhosttySearch] = []
    }

    private static func decodeGhosttyString(_ value: GhosttyString) -> String {
        guard let ptr = value.ptr, value.len > 0 else { return "" }
        return String(bytes: UnsafeBufferPointer(start: ptr, count: value.len), encoding: .utf8) ?? ""
    }

    private func replaceStorage(_ text: String, storage: inout UnsafeMutablePointer<UInt8>?, length: inout Int) {
        storage?.deallocate()
        storage = nil
        length = 0
        let bytes = Array(text.utf8)
        guard !bytes.isEmpty else { return }
        let ptr = UnsafeMutablePointer<UInt8>.allocate(capacity: bytes.count)
        bytes.withUnsafeBufferPointer { buf in
            if let base = buf.baseAddress {
                ptr.initialize(from: base, count: buf.count)
            }
        }
        storage = ptr
        length = bytes.count
    }

    private func setEnquiryLocked(_ text: String) {
        replaceStorage(text, storage: &enquiryStorage, length: &enquiryLength)
    }

    private func setXtversionLocked(_ text: String) {
        replaceStorage(text, storage: &xtversionStorage, length: &xtversionLength)
    }

    private func applyTerminfoNameLocked(_ term: GhosttyTerminal) {
        var name = termName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { name = "xterm-256color" }
        let bytes = Array(name.utf8.prefix(128))
        bytes.withUnsafeBufferPointer { buf in
            var gs = GhosttyString(ptr: buf.baseAddress, len: buf.count)
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_TERMINFO_NAME, &gs)
        }
    }

    private func applyModeDefaultLocked(_ method: GraphemeWidthMethod) {
        guard let term = terminal else { return }
        var cfg = GhosttyTerminalModeConfig(
            mode: ghostty_mode_new(2027, false),
            value: method == .unicode
        )
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_MODE_DEFAULT, &cfg)
    }

    private func modeValueLocked(_ mode: GhosttyMode) -> Bool? {
        guard let term = terminal else { return nil }
        var cfg = GhosttyTerminalModeConfig(mode: mode, value: false)
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_MODE, &cfg) == GHOSTTY_SUCCESS else {
            return nil
        }
        return cfg.value
    }

    public func currentMode(_ mode: GhosttyMode) -> Bool? {
        lock.lock(); defer { lock.unlock() }
        return modeValueLocked(mode)
    }

    private func encodeColorSchemeReportLocked(_ scheme: GhosttyColorScheme) -> Data {
        var needed = 0
        _ = ghostty_color_scheme_report_encode(scheme, nil, 0, &needed)
        guard needed > 0 else { return Data() }
        var buf = [UInt8](repeating: 0, count: needed)
        var written = 0
        let res = buf.withUnsafeMutableBufferPointer { out in
            ghostty_color_scheme_report_encode(scheme, out.baseAddress, out.count, &written)
        }
        guard res == GHOSTTY_SUCCESS, written > 0 else { return Data() }
        return Data(buf.prefix(written))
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
        if let s = searchHandle {
            deferredSearchFrees.append(s)
            searchHandle = nil
        }
        activeSearchNeedle = ""
        lastOutputBottomPin = nil
        resetSelectionGestureLocked()
    }

    private func consumePostActionsLocked() -> VTPostActions {
        var actions = VTPostActions()
        if resetNotificationPending {
            resetNotificationPending = false
            actions.needsResetNotification = true
        }
        if !deferredSearchFrees.isEmpty {
            actions.searchesToFree = deferredSearchFrees
            deferredSearchFrees.removeAll(keepingCapacity: true)
        }
        return actions
    }

    private func runPostActions(_ actions: VTPostActions) {
        for s in actions.searchesToFree {
            ghostty_search_free(s)
        }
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

    private func writeVTLocked(term: GhosttyTerminal, bytes: Array<UInt8>) {
        guard !bytes.isEmpty else { return }
        bytes.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return }
            ghostty_terminal_vt_write(term, base, buf.count)
        }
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
        lock.beginMainWait()
        defer { lock.endMainWait() }
        lock.performOnMain {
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
        if semaphore.wait(timeout: .now() + 60.0) == .success {
            box.lock()
            let result = decision
            box.unlock()
            return result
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

    private func handleClipboardRead(_ readPtr: UnsafePointer<GhosttyClipboardRead>) {
        let read = readPtr.pointee
        var mimes: [String] = []
        if let mimePtr = read.mimes, read.mimes_len > 0 {
            for i in 0..<read.mimes_len {
                mimes.append(Self.decodeGhosttyString(mimePtr[i]))
            }
        }
        let location: GuiClipboardLocation
        switch read.location {
        case GHOSTTY_CLIPBOARD_LOCATION_SELECTION:
            location = .selection
        case GHOSTTY_CLIPBOARD_LOCATION_PRIMARY:
            location = .primary
        default:
            location = .standard
        }
        let request = GuiClipboardReadRequest(
            location: location,
            mimes: mimes,
            list: read.list,
            name: Self.decodeGhosttyString(read.name),
            granted: read.granted,
            canRemember: read.can_remember
        )
        let outcome = resolveClipboardRead(request: request)

        var allocated: [UnsafeMutableRawPointer] = []
        func allocateString(_ text: String) -> GhosttyString {
            let bytes = Array(text.utf8)
            guard !bytes.isEmpty else { return GhosttyString(ptr: nil, len: 0) }
            let ptr = UnsafeMutableRawPointer.allocate(byteCount: bytes.count, alignment: 1)
            allocated.append(ptr)
            bytes.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    ptr.copyMemory(from: base, byteCount: bytes.count)
                }
            }
            return GhosttyString(ptr: ptr.assumingMemoryBound(to: UInt8.self), len: bytes.count)
        }
        func allocateData(_ data: Data) -> GhosttyString {
            guard !data.isEmpty else { return GhosttyString(ptr: nil, len: 0) }
            let ptr = UnsafeMutableRawPointer.allocate(byteCount: data.count, alignment: 1)
            allocated.append(ptr)
            data.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    ptr.copyMemory(from: base, byteCount: data.count)
                }
            }
            return GhosttyString(ptr: ptr.assumingMemoryBound(to: UInt8.self), len: data.count)
        }
        defer {
            for ptr in allocated {
                ptr.deallocate()
            }
        }

        var contents: [GhosttyClipboardContent] = []
        if outcome.result == GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS {
            for rep in outcome.contents {
                let mime = allocateString(rep.mime)
                let data = allocateData(rep.data)
                contents.append(GhosttyClipboardContent(mime: mime, data: data))
            }
        }
        var available: [GhosttyString] = []
        if outcome.result == GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS && read.list {
            for mime in outcome.available {
                available.append(allocateString(mime))
            }
        }

        contents.withUnsafeBufferPointer { cbuf in
            available.withUnsafeBufferPointer { abuf in
                var reply = GhosttyClipboardReadReply()
                reply.size = MemoryLayout<GhosttyClipboardReadReply>.stride
                reply.result = outcome.result
                reply.contents = cbuf.baseAddress
                reply.contents_len = cbuf.count
                reply.available = abuf.baseAddress
                reply.available_len = abuf.count
                reply.remember = outcome.result == GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS && outcome.remember
                read.reply?(readPtr, &reply)
            }
        }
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
        lock.beginMainWait()
        defer { lock.endMainWait() }
        lock.performOnMain {
            GuiClipboardSupport.presentWriteConfirmationSheetOnMain(request: request) { result in
                box.lock()
                decision = result
                box.unlock()
                semaphore.signal()
            }
        }
        if semaphore.wait(timeout: .now() + 60.0) == .success {
            box.lock()
            let result = decision
            box.unlock()
            return result
        }
        return GuiClipboardWriteDecision(allow: false)
    }

    private func handleClipboardWrite(_ writePtr: UnsafePointer<GhosttyClipboardWrite>) {
        let write = writePtr.pointee
        let location: GuiClipboardLocation
        switch write.location {
        case GHOSTTY_CLIPBOARD_LOCATION_SELECTION:
            location = .selection
        case GHOSTTY_CLIPBOARD_LOCATION_PRIMARY:
            location = .primary
        default:
            location = .standard
        }

        var contents: [GuiClipboardRepresentation] = []
        if let list = write.contents, write.contents_len > 0 {
            contents.reserveCapacity(write.contents_len)
            for i in 0..<write.contents_len {
                let item = list[i]
                let mime = Self.decodeGhosttyString(item.mime)
                let data: Data
                if let ptr = item.data.ptr, item.data.len > 0 {
                    data = Data(bytes: ptr, count: item.data.len)
                } else {
                    data = Data()
                }
                contents.append(GuiClipboardRepresentation(mime: mime, data: data))
            }
        }

        let request = GuiClipboardWriteRequest(
            location: location,
            contents: contents,
            name: Self.decodeGhosttyString(write.name),
            granted: write.granted,
            canRemember: write.can_remember
        )

        lock.lock()
        let policy = _clipboardWritePolicy
        let customConfirmation = _clipboardWriteConfirmation
        let customWriter = _clipboardWriter
        lock.unlock()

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

        var reply = GhosttyClipboardWriteReply(
            size: MemoryLayout<GhosttyClipboardWriteReply>.stride,
            result: result,
            remember: remember
        )
        write.reply?(writePtr, &reply)
    }

    // MARK: - Scrollback compression

    private func memoryUsageLocked(_ term: GhosttyTerminal) -> GhosttyMemoryUsage? {
        var usage = GhosttyTerminalMemoryUsage()
        usage.size = MemoryLayout<GhosttyTerminalMemoryUsage>.stride
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_MEMORY_USAGE, &usage) == GHOSTTY_SUCCESS else {
            return nil
        }
        return GhosttyMemoryUsage(
            compressionSupported: usage.compression_supported,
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
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        return memoryUsageLocked(term)
    }

    public func compressionActivityToken() -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var token: UInt64 = 0
        guard ghostty_terminal_compression_activity(term, &token) == GHOSTTY_SUCCESS else { return nil }
        return token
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
        guard let term = terminal else {
            lock.unlock()
            return nil
        }
        var rawResult: GhosttyTerminalCompressionResult = GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED
        let status = ghostty_terminal_compress(term, mode, &rawResult)
        let result: ScrollbackCompressionOutcome.Result
        if status == GHOSTTY_UNSUPPORTED {
            result = .unsupported
        } else if status != GHOSTTY_SUCCESS {
            result = .invalid
        } else {
            switch rawResult {
            case GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING:
                result = .pending
            case GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE:
                result = .complete
            case GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED:
                result = .unsupported
            default:
                result = .invalid
            }
        }
        let mem = memoryUsageLocked(term) ?? emptyMemoryUsage()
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
        // Process-global libghostty-vt hooks (PNG decoding) must be installed
        // before any thread touches the library, and ghostty_sys_set is not
        // thread-safe. The static once is synchronized by Swift.
        GhosttySystemInterface.ensureInstalled()
        self._cols = max(2, cols)
        self._rows = max(2, rows)
        self.theme = theme
        self.currentColorScheme = theme.isLight ? GHOSTTY_COLOR_SCHEME_LIGHT : GHOSTTY_COLOR_SCHEME_DARK

        var term: GhosttyTerminal?
        ghostty_terminal_new(nil, &term, self._cols, self._rows)
        self.terminal = term

        var ke: GhosttyKeyEncoder?
        ghostty_key_encoder_new(nil, &ke)
        self.keyEncoder = ke

        var kev: GhosttyKeyEvent?
        ghostty_key_event_new(nil, &kev)
        self.keyEvent = kev

        var me: GhosttyMouseEncoder?
        ghostty_mouse_encoder_new(nil, &me)
        self.mouseEncoder = me

        var mev: GhosttyMouseEvent?
        ghostty_mouse_event_new(nil, &mev)
        self.mouseEvent = mev

        if let term {
            var fmt: GhosttyFormatter?
            ghostty_formatter_terminal_new(nil, &fmt, term)
            self.formatter = fmt
        }

        // Selection gesture state and reusable events. The gesture is not
        // bound to the terminal at creation; every call passes the terminal
        // explicitly. It is freed with the terminal while the terminal is
        // still alive so tracked pins are released through the right screen.
        var gesture: GhosttySelectionGesture?
        if ghostty_selection_gesture_new(nil, &gesture) == GHOSTTY_SUCCESS {
            self.selectionGesture = gesture
        }
        self.selectionPressEvent = Self.makeSelectionGestureEvent(
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS
        )
        self.selectionReleaseEvent = Self.makeSelectionGestureEvent(
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE
        )
        self.selectionDragEvent = Self.makeSelectionGestureEvent(
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG
        )
        self.selectionAutoscrollEvent = Self.makeSelectionGestureEvent(
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_AUTOSCROLL_TICK
        )
        self.selectionDeepPressEvent = Self.makeSelectionGestureEvent(
            GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DEEP_PRESS
        )

        // Ghostty defaults grapheme-width-method to unicode and configures
        // libghostty-vt's mode 2027 reset default accordingly. The first
        // applyConfig replaces this with the user's configured method.
        if let term {
            var mode = GhosttyTerminalModeConfig(mode: ghostty_mode_new(2027, false), value: true)
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_MODE_DEFAULT, &mode)
            applyTerminfoNameLocked(term)
            applyKittyImageOptionsLocked(term: term, storageLimit: GuiConfig.defaultImageStorageLimit)
        }
        setEnquiryLocked("")
        setXtversionLocked(Self.defaultXtversionString())

        installCallbacks()
        applyTheme(theme)
    }

    deinit {
        pty.close()
        frameReader = nil
        if let g = selectionGesture { ghostty_selection_gesture_free(g, terminal) }
        selectionGesture = nil
        if let ev = selectionPressEvent { ghostty_selection_gesture_event_free(ev) }
        if let ev = selectionReleaseEvent { ghostty_selection_gesture_event_free(ev) }
        if let ev = selectionDragEvent { ghostty_selection_gesture_event_free(ev) }
        if let ev = selectionAutoscrollEvent { ghostty_selection_gesture_event_free(ev) }
        if let ev = selectionDeepPressEvent { ghostty_selection_gesture_event_free(ev) }
        if let s = searchHandle { ghostty_search_free(s) }
        for s in deferredSearchFrees { ghostty_search_free(s) }
        if let f = formatter { ghostty_formatter_free(f) }
        if let mev = mouseEvent { ghostty_mouse_event_free(mev) }
        if let me = mouseEncoder { ghostty_mouse_encoder_free(me) }
        if let kev = keyEvent { ghostty_key_event_free(kev) }
        if let ke = keyEncoder { ghostty_key_encoder_free(ke) }
        if let term = terminal { ghostty_terminal_free(term) }
        enquiryStorage?.deallocate()
        xtversionStorage?.deallocate()
    }

    private static func makeSelectionGestureEvent(
        _ type: GhosttySelectionGestureEventType
    ) -> GhosttySelectionGestureEvent? {
        var event: GhosttySelectionGestureEvent?
        guard ghostty_selection_gesture_event_new(nil, &event, type) == GHOSTTY_SUCCESS else {
            return nil
        }
        return event
    }

    private func resetSelectionGestureLocked() {
        guard let term = terminal, let gesture = selectionGesture else { return }
        ghostty_selection_gesture_reset(gesture, term)
    }

    // MARK: - Notifications

    private func runOnMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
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
            cb?()
        }
    }

    private func handleExit(_ code: Int32) {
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
        _ rawState: GhosttyTerminalProgressState,
        progress rawProgress: Int8
    ) {
        let state = TerminalProgressState(rawValue: Int(rawState.rawValue)) ?? .remove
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
            guard let self else { return }
            self.parserQueue.async { [weak self] in
                self?.processOutput(data)
            }
        }
        pty.onExit = { [weak self] code in
            self?.handleExit(code)
        }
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
            guard let self else { return }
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

    public func close() {
        stopTermiosPolling()
        compressionLock.lock()
        compressionClosed = true
        invalidateCompressionScheduleLocked()
        compressionLock.unlock()
        lock.lock()
        resetSelectionGestureLocked()
        lock.unlock()
        pty.close()
    }

    private func processOutput(_ data: Data) {
        lock.lock()
        guard let term = terminal else {
            lock.unlock()
            return
        }
        data.withUnsafeBytes { raw in
            guard let ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self), !raw.isEmpty else { return }
            ghostty_terminal_vt_write(term, ptr, raw.count)
        }
        if !activeSearchNeedle.isEmpty, let searchHandle {
            _ = ghostty_search_run(searchHandle)
        }
        updateOutputScrollPin(term)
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
    private func updateOutputScrollPin(_ term: GhosttyTerminal) {
        guard scrollToBottomOnOutput else { return }
        let pin = Self.outputBottomPin(term: term, cols: _cols, rows: _rows)
        guard pin != lastOutputBottomPin else { return }
        lastOutputBottomPin = pin
        let sv = GhosttyTerminalScrollViewport(
            tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM,
            value: GhosttyTerminalScrollViewportValue(delta: 0)
        )
        ghostty_terminal_scroll_viewport(term, sv)
    }

    static func outputBottomPin(term: GhosttyTerminal, cols: UInt16, rows: UInt16) -> TerminalOutputBottomPin? {
        guard cols > 0, rows > 0 else { return nil }
        let pt = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_ACTIVE,
            value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: cols - 1, y: UInt32(rows - 1)))
        )
        var ref = GhosttyGridRef()
        guard ghostty_terminal_grid_ref(term, pt, &ref) == GHOSTTY_SUCCESS else { return nil }
        return TerminalOutputBottomPin(node: UInt64(UInt(bitPattern: ref.node)), x: Int(ref.x), y: Int(ref.y))
    }

    /// Feed raw VT bytes directly (useful for testing and headless verification).
    public func feedVT(_ text: String) {
        let bytes = Array(text.utf8)
        lock.lock()
        guard let term = terminal else {
            lock.unlock()
            return
        }
        writeVTLocked(term: term, bytes: bytes)
        updateOutputScrollPin(term)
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
        guard cursorClickToMoveEnabled, (ownShellIntegrationOverride ?? ownShellIntegration),
              let term = terminal
        else { return nil }
        return promptClickMoveLocked(term: term, clickCol: clickCol, clickRow: clickRow)
    }

    /// Applies `promptClickMove` and writes the resulting DECCKM-aware left or
    /// right arrow sequence to the PTY in one write outside the session lock.
    /// Returns true only when at least one arrow was sent.
    @discardableResult
    public func applyPromptClickMove(clickCol: Int, clickRow: Int) -> Bool {
        lock.lock()
        guard cursorClickToMoveEnabled, (ownShellIntegrationOverride ?? ownShellIntegration),
              let term = terminal,
              let move = promptClickMoveLocked(term: term, clickCol: clickCol, clickRow: clickRow)
        else {
            lock.unlock()
            return false
        }
        let applicationCursorKeys = modeValueLocked(ghostty_mode_new(1, false)) ?? false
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
        term: GhosttyTerminal,
        clickCol: Int,
        clickRow: Int
    ) -> PromptClickMove? {
        let cols = Int(_cols)
        let rows = Int(_rows)
        guard cols > 0, rows > 0,
              clickCol >= 0, clickCol < cols,
              clickRow >= 0, clickRow < rows
        else { return nil }

        var activeScreen: GhosttyTerminalScreen = GHOSTTY_TERMINAL_SCREEN_PRIMARY
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN, &activeScreen) == GHOSTTY_SUCCESS,
              activeScreen == GHOSTTY_TERMINAL_SCREEN_PRIMARY
        else { return nil }

        var atPrompt = false
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CURSOR_AT_PROMPT, &atPrompt) == GHOSTTY_SUCCESS,
              atPrompt
        else { return nil }

        var cursorX: UInt16 = 0
        var cursorY: UInt16 = 0
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CURSOR_X, &cursorX) == GHOSTTY_SUCCESS,
              ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CURSOR_Y, &cursorY) == GHOSTTY_SUCCESS
        else { return nil }

        // CURSOR_Y is active-area relative (it does not change while the
        // viewport is scrolled). Resolve it through ACTIVE and convert to
        // screen rows so clicks (resolved from VIEWPORT) share one coordinate
        // system across scrollback.
        let cursorPoint = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_ACTIVE,
            value: GhosttyPointValue(
                coordinate: GhosttyPointCoordinate(x: cursorX, y: UInt32(cursorY))
            )
        )
        var cursorRef = GhosttyGridRef()
        guard ghostty_terminal_grid_ref(term, cursorPoint, &cursorRef) == GHOSTTY_SUCCESS else {
            return nil
        }
        var cursorScreen = GhosttyPointCoordinate()
        guard ghostty_terminal_point_from_grid_ref(
            term,
            &cursorRef,
            GHOSTTY_POINT_TAG_SCREEN,
            &cursorScreen
        ) == GHOSTTY_SUCCESS else { return nil }
        let canonicalCursorCol = Int(cursorScreen.x)
        let canonicalCursorRow = Int(cursorScreen.y)

        var cursorCellRaw: GhosttyCell = 0
        guard ghostty_grid_ref_cell(&cursorRef, &cursorCellRaw) == GHOSTTY_SUCCESS,
              let cursorCell = Self.promptClickCellInfo(from: cursorCellRaw)
        else { return nil }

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
                   term: term,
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

        guard var clickRef = viewportGridRefLocked(term: term, col: clickCol, row: clickRow) else {
            return nil
        }
        var clickScreen = GhosttyPointCoordinate()
        guard ghostty_terminal_point_from_grid_ref(
            term,
            &clickRef,
            GHOSTTY_POINT_TAG_SCREEN,
            &clickScreen
        ) == GHOSTTY_SUCCESS else { return nil }

        return PromptClickMoveCalculator.calculate(
            cols: cols,
            cursorCol: canonicalCursorCol,
            cursorRow: canonicalCursorRow,
            cursorCellIsInput: cursorCellIsInput,
            cursorPageCellIsInput: cursorPageCellIsInput,
            clickCol: Int(clickScreen.x),
            clickRow: Int(clickScreen.y),
            rowAt: { screenY in
                self.promptClickRowLocked(term: term, screenY: screenY, cols: cols)
            }
        )
    }

    private func promptClickRowLocked(
        term: GhosttyTerminal,
        screenY: Int,
        cols: Int
    ) -> PromptClickRowInfo? {
        guard screenY >= 0 else { return nil }
        let rowPoint = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_SCREEN,
            value: GhosttyPointValue(
                coordinate: GhosttyPointCoordinate(x: 0, y: UInt32(clamping: screenY))
            )
        )
        var rowRef = GhosttyGridRef()
        guard ghostty_terminal_grid_ref(term, rowPoint, &rowRef) == GHOSTTY_SUCCESS else {
            return nil
        }
        var row: GhosttyRow = 0
        guard ghostty_grid_ref_row(&rowRef, &row) == GHOSTTY_SUCCESS else { return nil }

        var wrap = false
        var wrapContinuation = false
        var rawPrompt: GhosttyRowSemanticPrompt = GHOSTTY_ROW_SEMANTIC_NONE
        guard ghostty_row_get(row, GHOSTTY_ROW_DATA_WRAP, &wrap) == GHOSTTY_SUCCESS,
              ghostty_row_get(row, GHOSTTY_ROW_DATA_WRAP_CONTINUATION, &wrapContinuation) == GHOSTTY_SUCCESS,
              ghostty_row_get(row, GHOSTTY_ROW_DATA_SEMANTIC_PROMPT, &rawPrompt) == GHOSTTY_SUCCESS
        else { return nil }

        let semanticPrompt: PromptClickRowPrompt
        if rawPrompt == GHOSTTY_ROW_SEMANTIC_PROMPT {
            semanticPrompt = .prompt
        } else if rawPrompt == GHOSTTY_ROW_SEMANTIC_PROMPT_CONTINUATION {
            semanticPrompt = .promptContinuation
        } else {
            semanticPrompt = .none
        }

        var cells: [PromptClickCellInfo] = []
        cells.reserveCapacity(cols)
        for x in 0..<cols {
            guard let cell = promptClickCellLocked(term: term, screenX: x, screenY: screenY) else {
                return nil
            }
            cells.append(cell)
        }
        return PromptClickRowInfo(
            wrap: wrap,
            wrapContinuation: wrapContinuation,
            semanticPrompt: semanticPrompt,
            cells: cells
        )
    }

    private func promptClickCellLocked(
        term: GhosttyTerminal,
        screenX: Int,
        screenY: Int
    ) -> PromptClickCellInfo? {
        guard screenX >= 0, screenY >= 0 else { return nil }
        let point = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_SCREEN,
            value: GhosttyPointValue(
                coordinate: GhosttyPointCoordinate(
                    x: UInt16(clamping: screenX),
                    y: UInt32(clamping: screenY)
                )
            )
        )
        var ref = GhosttyGridRef()
        guard ghostty_terminal_grid_ref(term, point, &ref) == GHOSTTY_SUCCESS else { return nil }
        var cell: GhosttyCell = 0
        guard ghostty_grid_ref_cell(&ref, &cell) == GHOSTTY_SUCCESS else { return nil }
        return Self.promptClickCellInfo(from: cell)
    }

    private static func promptClickCellInfo(from cell: GhosttyCell) -> PromptClickCellInfo? {
        var semantic: GhosttyCellSemanticContent = GHOSTTY_CELL_SEMANTIC_OUTPUT
        var wide: GhosttyCellWide = GHOSTTY_CELL_WIDE_NARROW
        var hasText = false
        guard ghostty_cell_get(cell, GHOSTTY_CELL_DATA_SEMANTIC_CONTENT, &semantic) == GHOSTTY_SUCCESS,
              ghostty_cell_get(cell, GHOSTTY_CELL_DATA_WIDE, &wide) == GHOSTTY_SUCCESS,
              ghostty_cell_get(cell, GHOSTTY_CELL_DATA_HAS_TEXT, &hasText) == GHOSTTY_SUCCESS
        else { return nil }

        let mappedSemantic: PromptClickCellSemantic
        if semantic == GHOSTTY_CELL_SEMANTIC_INPUT {
            mappedSemantic = .input
        } else if semantic == GHOSTTY_CELL_SEMANTIC_PROMPT {
            mappedSemantic = .prompt
        } else {
            mappedSemantic = .output
        }

        let mappedWide: PromptClickCellWidth
        if wide == GHOSTTY_CELL_WIDE_WIDE {
            mappedWide = .wide
        } else if wide == GHOSTTY_CELL_WIDE_SPACER_TAIL {
            mappedWide = .spacerTail
        } else if wide == GHOSTTY_CELL_WIDE_SPACER_HEAD {
            mappedWide = .spacerHead
        } else {
            mappedWide = .narrow
        }

        return PromptClickCellInfo(
            semantic: mappedSemantic,
            wide: mappedWide,
            hasText: hasText
        )
    }

    public func resize(cols: UInt16, rows: UInt16, cellWidthPx: UInt32, cellHeightPx: UInt32) {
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
        var applied = false
        if let term = terminal {
            // Even identical dimensions end a synchronized-output hold and
            // apply the terminal-level resize semantics.
            _ = ghostty_terminal_resize(term, clampedCols, clampedRows, cw, ch)
            applied = true
        }
        if geometryChanged {
            let widthPx = UInt16(min(Int(UInt16.max), Int(clampedCols) * Int(cw)))
            let heightPx = UInt16(min(Int(UInt16.max), Int(clampedRows) * Int(ch)))
            pty.resize(cols: clampedCols, rows: clampedRows, widthPx: widthPx, heightPx: heightPx)
        }
        if let term = terminal, applied {
            lastOutputBottomPin = nil
            updateOutputScrollPin(term)
        }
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
    private func applyKittyImageOptionsLocked(term: GhosttyTerminal, storageLimit: UInt32) {
        var limit: UInt64 = UInt64(storageLimit)
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_STORAGE_LIMIT, &limit)

        var allowFile = true
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_FILE, &allowFile)

        if let directory = Self.ensureKittyImageTempDirectory() {
            let utf8 = Array(directory.utf8)
            utf8.withUnsafeBufferPointer { buf in
                var path = GhosttyString(ptr: buf.baseAddress, len: buf.count)
                ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE, &path)
            }
        } else {
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE, nil)
        }

        var allowSharedMemory = true
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM, &allowSharedMemory)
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
        if let term = terminal {
            var maxBytes: UInt64 = config.scrollbackLimit
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_BYTES, &maxBytes)
            if let lines = config.scrollbackLimitLines {
                var maxLines: UInt64 = lines
                ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES, &maxLines)
            } else {
                ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES, nil)
            }
            if !configApplied {
                configApplied = true
                applyModeDefaultLocked(config.graphemeWidthMethod)
            }
            // Applied on every config load/reload: the storage limit changes
            // dynamically (0 disables and drops stored images) and the
            // medium options are re-asserted with the temp-file directory.
            applyKittyImageOptionsLocked(term: term, storageLimit: config.imageStorageLimit)
            let configuredTerm = config.term.trimmingCharacters(in: .whitespacesAndNewlines)
            termName = configuredTerm.isEmpty ? "xterm-256color" : configuredTerm
            applyTerminfoNameLocked(term)
            setEnquiryLocked(config.enquiryResponse)
            var writeLimit: UInt64 = config.clipboardWriteLimitBytes ?? UInt64.max
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE_MAX_BYTES, &writeLimit)
            var titleReport = config.titleReport
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_TITLE_REPORT, &titleReport)
        }
        lock.unlock()
        if let clearProgressCallback {
            runOnMain { clearProgressCallback(nil) }
        }
        updateCompressionScheduling(config.scrollbackCompression)
        applyTheme(theme)
    }

    public func applyTheme(_ theme: TerminalTheme) {
        lock.lock()
        self.theme = theme
        guard let term = terminal else {
            lock.unlock()
            return
        }

        var fg = GhosttyColorRgb(r: theme.foreground.r, g: theme.foreground.g, b: theme.foreground.b)
        var bg = GhosttyColorRgb(r: theme.background.r, g: theme.background.g, b: theme.background.b)
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_COLOR_FOREGROUND, &fg)
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_COLOR_BACKGROUND, &bg)

        if let cursorColor = theme.cursor {
            var cur = GhosttyColorRgb(r: cursorColor.r, g: cursorColor.g, b: cursorColor.b)
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_COLOR_CURSOR, &cur)
        } else {
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_COLOR_CURSOR, nil)
        }

        let cPalette = theme.palette.map { GhosttyColorRgb(r: $0.r, g: $0.g, b: $0.b) }
        _ = cPalette.withUnsafeBufferPointer { buf in
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_COLOR_PALETTE, buf.baseAddress)
        }

        let newScheme: GhosttyColorScheme = theme.isLight ? GHOSTTY_COLOR_SCHEME_LIGHT : GHOSTTY_COLOR_SCHEME_DARK
        let schemeChanged = newScheme != currentColorScheme
        currentColorScheme = newScheme
        let shouldReport = themeInitialized && schemeChanged
            && (modeValueLocked(ghostty_mode_new(2031, false)) ?? false)
        let report = shouldReport ? encodeColorSchemeReportLocked(newScheme) : Data()
        themeInitialized = true
        lock.unlock()
        if !report.isEmpty {
            sendPty(report)
        }
        notifyFrameDirty()
    }

    public func clearScreen() {
        lock.lock()
        guard let term = terminal else {
            lock.unlock()
            return
        }
        let atPrompt = readUI { $0.atPrompt }
        writeVTLocked(term: term, bytes: Array("\u{1b}[3J".utf8))
        var ptyBytes: Data?
        if atPrompt {
            writeVTLocked(term: term, bytes: Array("\u{1b}[2J".utf8))
            ptyBytes = Data([0x0C])
        } else {
            writeVTLocked(term: term, bytes: Array("\u{1b}[1J".utf8))
        }
        let actions = consumePostActionsLocked()
        lock.unlock()
        if let ptyBytes { sendPty(ptyBytes) }
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    public func resetTerminal() {
        lock.lock()
        guard let term = terminal else {
            lock.unlock()
            return
        }
        ghostty_terminal_reset(term)
        performResetCleanupLocked()
        resetNotificationPending = true
        let actions = consumePostActionsLocked()
        lock.unlock()
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    private func postWriteVT(term: GhosttyTerminal, bytes: Array<UInt8>) {
        writeVTLocked(term: term, bytes: bytes)
        updateOutputScrollPin(term)
        let actions = consumePostActionsLocked()
        lock.unlock()
        runPostActions(actions)
        notifyFrameDirty()
        noteTerminalOutputForCompression()
    }

    public func writeVt(_ text: String) {
        guard !text.isEmpty else { return }
        let bytes = Array(text.utf8)
        lock.lock()
        guard let term = terminal else {
            lock.unlock()
            return
        }
        postWriteVT(term: term, bytes: bytes)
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
        guard let term = terminal else { return nil }
        let maxBytes = 128 * 1024 * 1024
        var ptr: UnsafeMutablePointer<UInt8>?
        var len = 0
        guard ghostty_snapshot_encode_alloc(term, nil, &ptr, &len) == GHOSTTY_SUCCESS,
              let ptr, len > 0
        else { return nil }
        defer { ghostty_free(nil, ptr, len) }
        if len > maxBytes { return nil }
        return Data(bytes: ptr, count: len)
    }

    // MARK: - Scrolling

    public func scrollViewport(deltaRows: Int) {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal, deltaRows != 0 else { return }
        let sv = GhosttyTerminalScrollViewport(
            tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA,
            value: GhosttyTerminalScrollViewportValue(delta: deltaRows)
        )
        ghostty_terminal_scroll_viewport(term, sv)
        notifyFrameDirty()
    }

    public func scrollToRow(_ row: Int) {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        let sv = GhosttyTerminalScrollViewport(
            tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_ROW,
            value: GhosttyTerminalScrollViewportValue(row: max(0, row))
        )
        ghostty_terminal_scroll_viewport(term, sv)
        notifyFrameDirty()
    }

    public func scrollToTop() {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        let sv = GhosttyTerminalScrollViewport(
            tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_TOP,
            value: GhosttyTerminalScrollViewportValue(delta: 0)
        )
        ghostty_terminal_scroll_viewport(term, sv)
        notifyFrameDirty()
    }

    public func scrollToBottom() {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        let sv = GhosttyTerminalScrollViewport(
            tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM,
            value: GhosttyTerminalScrollViewportValue(delta: 0)
        )
        ghostty_terminal_scroll_viewport(term, sv)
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
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal, delta != 0 else { return }
        let sv = GhosttyTerminalScrollViewport(
            tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA_PROMPT,
            value: GhosttyTerminalScrollViewportValue(delta_prompt: delta)
        )
        ghostty_terminal_scroll_viewport(term, sv)
        notifyFrameDirty()
    }

    public func scrollbarState() -> GhosttyTerminalScrollbar? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var sb = GhosttyTerminalScrollbar()
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SCROLLBAR, &sb) == GHOSTTY_SUCCESS else {
            return nil
        }
        return sb
    }

    public func scrollToSelection() {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        var sel = GhosttySelection()
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) == GHOSTTY_SUCCESS else { return }
        var ordered = GhosttySelection()
        guard ghostty_terminal_selection_ordered(term, &sel, GHOSTTY_SELECTION_ORDER_FORWARD, &ordered) == GHOSTTY_SUCCESS else {
            return
        }
        var pt = GhosttyPointCoordinate()
        guard ghostty_terminal_point_from_grid_ref(term, &ordered.start, GHOSTTY_POINT_TAG_SCREEN, &pt) == GHOSTTY_SUCCESS else {
            return
        }
        scrollToRow(Int(pt.y))
    }

    public var isMouseTrackingActive: Bool {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return false }
        var active = false
        ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_MOUSE_TRACKING, &active)
        return active
    }

    /// Pointer shape requested by the application through OSC 22. Resets to
    /// text on an empty report or terminal reset, matching libghostty-vt.
    public var mouseShape: GhosttyMouseShape {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return GHOSTTY_MOUSE_SHAPE_TEXT }
        var shape: GhosttyMouseShape = GHOSTTY_MOUSE_SHAPE_TEXT
        if ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_MOUSE_SHAPE, &shape) != GHOSTTY_SUCCESS {
            return GHOSTTY_MOUSE_SHAPE_TEXT
        }
        return shape
    }

    public var isBracketedPasteActive: Bool {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return false }
        var cfg = GhosttyTerminalModeConfig(mode: ghostty_mode_new(2004, false), value: false)
        if ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_MODE, &cfg) == GHOSTTY_SUCCESS {
            return cfg.value
        }
        return false
    }

    // MARK: - Paste

    public func pasteBracketedEmpty() {
        guard isBracketedPasteActive else { return }
        sendPty(Data("\u{1b}[200~\u{1b}[201~".utf8))
    }

    public func pasteText(_ text: String) {
        lock.lock(); defer { lock.unlock() }
        guard !text.isEmpty else { return }
        var inputBytes = Array(text.utf8).map { CChar(bitPattern: $0) }
        let bracketed = isBracketedPasteActive
        var needed = 0
        let res = inputBytes.withUnsafeMutableBufferPointer { buf in
            ghostty_paste_encode(buf.baseAddress, buf.count, bracketed, nil, 0, &needed)
        }
        if res == GHOSTTY_OUT_OF_SPACE, needed > 0 {
            var out = [UInt8](repeating: 0, count: needed)
            var written = 0
            let res2 = inputBytes.withUnsafeMutableBufferPointer { inBuf in
                out.withUnsafeMutableBufferPointer { outBuf in
                    ghostty_paste_encode(inBuf.baseAddress, inBuf.count, bracketed, outBuf.baseAddress, outBuf.count, &written)
                }
            }
            if res2 == GHOSTTY_SUCCESS && written > 0 {
                sendPty(Data(out.prefix(written)))
            }
        } else if res == GHOSTTY_SUCCESS && needed == 0 {
            sendPty(Data(text.utf8))
        }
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
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal, let ke = keyEncoder, let kev = keyEvent else { return false }
        ghostty_key_encoder_set_from_terminal(ke, term)
        var optAsAlt = GHOSTTY_OPTION_AS_ALT_TRUE
        ghostty_key_encoder_set(ke, GHOSTTY_KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT, &optAsAlt)

        ghostty_key_event_set_action(kev, action)
        ghostty_key_event_set_key(kev, key)
        ghostty_key_event_set_mods(kev, mods)
        ghostty_key_event_set_consumed_mods(kev, consumedMods)
        ghostty_key_event_set_composing(kev, false)
        ghostty_key_event_set_unshifted_codepoint(kev, unshiftedCodepoint)

        var out = [CChar](repeating: 0, count: 128)
        var written = 0
        let status: GhosttyResult

        if let utf8, !utf8.isEmpty {
            let bytes = Array(utf8.utf8)
            status = bytes.withUnsafeBufferPointer { buf in
                let gs = GhosttyString(ptr: buf.baseAddress, len: buf.count)
                ghostty_key_event_set_utf8(kev, gs)
                return out.withUnsafeMutableBufferPointer { outBuf in
                    ghostty_key_encoder_encode(ke, kev, outBuf.baseAddress, outBuf.count, &written)
                }
            }
        } else {
            ghostty_key_event_set_utf8(kev, GhosttyString(ptr: nil, len: 0))
            status = out.withUnsafeMutableBufferPointer { outBuf in
                ghostty_key_encoder_encode(ke, kev, outBuf.baseAddress, outBuf.count, &written)
            }
        }

        if status == GHOSTTY_SUCCESS && written > 0 {
            let bytes = out.prefix(written).map { UInt8(bitPattern: $0) }
            sendPty(Data(bytes))
            return true
        }
        return false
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
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal, let me = mouseEncoder, let mev = mouseEvent else { return }
        ghostty_mouse_encoder_set_from_terminal(me, term)

        var size = GhosttyMouseEncoderSize(
            size: MemoryLayout<GhosttyMouseEncoderSize>.stride,
            screen_width: UInt32(max(1, screenSizePx.width)),
            screen_height: UInt32(max(1, screenSizePx.height)),
            cell_width: max(1, cellWidthPx),
            cell_height: max(1, cellHeightPx),
            padding_top: paddingTopPx,
            padding_bottom: paddingBottomPx,
            padding_right: paddingRightPx,
            padding_left: paddingLeftPx
        )
        ghostty_mouse_encoder_set(me, GHOSTTY_MOUSE_ENCODER_OPT_SIZE, &size)
        var anyBtn = anyButtonPressed
        ghostty_mouse_encoder_set(me, GHOSTTY_MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED, &anyBtn)
        var trackLast = true
        ghostty_mouse_encoder_set(me, GHOSTTY_MOUSE_ENCODER_OPT_TRACK_LAST_CELL, &trackLast)

        ghostty_mouse_event_set_action(mev, action)
        if let button {
            ghostty_mouse_event_set_button(mev, button)
        } else {
            ghostty_mouse_event_clear_button(mev)
        }
        ghostty_mouse_event_set_mods(mev, mods)
        ghostty_mouse_event_set_position(mev, GhosttyMousePosition(x: Float(positionPx.x), y: Float(positionPx.y)))

        var out = [CChar](repeating: 0, count: 64)
        var written = 0
        let res = out.withUnsafeMutableBufferPointer { buf in
            ghostty_mouse_encoder_encode(me, mev, buf.baseAddress, buf.count, &written)
        }
        if res == GHOSTTY_SUCCESS && written > 0 {
            let bytes = out.prefix(written).map { UInt8(bitPattern: $0) }
            sendPty(Data(bytes))
        }
    }

    // MARK: - Selection

    private func viewportPoint(col: Int, row: Int) -> GhosttyPoint {
        GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_VIEWPORT,
            value: GhosttyPointValue(
                coordinate: GhosttyPointCoordinate(
                    x: UInt16(clamping: max(0, col)),
                    y: UInt32(clamping: max(0, row))
                )
            )
        )
    }

    private func viewportGridRefLocked(
        term: GhosttyTerminal,
        col: Int,
        row: Int
    ) -> GhosttyGridRef? {
        var ref = GhosttyGridRef()
        let point = viewportPoint(col: col, row: row)
        guard ghostty_terminal_grid_ref(term, point, &ref) == GHOSTTY_SUCCESS else { return nil }
        return ref
    }

    private func hasSelectionLocked(term: GhosttyTerminal) -> Bool {
        var sel = GhosttySelection()
        return ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) == GHOSTTY_SUCCESS
    }

    private func installSelectionLocked(term: GhosttyTerminal, selection: GhosttySelection) {
        var sel = selection
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, &sel)
        bumpSelectionGeneration()
        notifyFrameDirty()
    }

    public func setSelection(startCol: Int, startRow: Int, endCol: Int, endRow: Int, rectangle: Bool = false) {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        let p1 = viewportPoint(col: startCol, row: startRow)
        let p2 = viewportPoint(col: endCol, row: endRow)

        var sel = GhosttySelection()
        sel.rectangle = rectangle

        if ghostty_terminal_grid_ref(term, p1, &sel.start) == GHOSTTY_SUCCESS,
           ghostty_terminal_grid_ref(term, p2, &sel.end) == GHOSTTY_SUCCESS
        {
            installSelectionLocked(term: term, selection: sel)
        }
    }

    public func setSelectionScreen(startCol: Int, startRow: Int, endCol: Int, endRow: Int, rectangle: Bool = false) {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        let maxRow = max(0, Int(scrollbarState()?.total ?? UInt64(max(0, Int(rows)))) - 1)
        let y1 = UInt32(max(0, min(maxRow, startRow)))
        let y2 = UInt32(max(0, min(maxRow, endRow)))
        let p1 = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_SCREEN,
            value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: UInt16(clamping: max(0, startCol)), y: y1))
        )
        let p2 = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_SCREEN,
            value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: UInt16(clamping: max(0, endCol)), y: y2))
        )

        var sel = GhosttySelection()
        sel.rectangle = rectangle
        if ghostty_terminal_grid_ref(term, p1, &sel.start) == GHOSTTY_SUCCESS,
           ghostty_terminal_grid_ref(term, p2, &sel.end) == GHOSTTY_SUCCESS
        {
            installSelectionLocked(term: term, selection: sel)
        }
    }

    public func selectWord(col: Int, row: Int) {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal,
              let ref = viewportGridRefLocked(term: term, col: col, row: row)
        else { return }

        var opts = GhosttyTerminalSelectWordOptions()
        opts.size = MemoryLayout<GhosttyTerminalSelectWordOptions>.stride
        opts.ref = ref
        var sel = GhosttySelection()
        let boundaries = selectionWordChars
        let result: GhosttyResult = boundaries.withUnsafeBufferPointer { buf in
            if buf.isEmpty {
                opts.boundary_codepoints = nil
                opts.boundary_codepoints_len = 0
            } else {
                opts.boundary_codepoints = buf.baseAddress
                opts.boundary_codepoints_len = buf.count
            }
            return ghostty_terminal_select_word(term, &opts, &sel)
        }
        if result == GHOSTTY_SUCCESS {
            installSelectionLocked(term: term, selection: sel)
        }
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
        guard let term = terminal,
              let start = viewportGridRefLocked(term: term, col: startCol, row: startRow),
              let end = viewportGridRefLocked(term: term, col: endCol, row: endRow)
        else { return false }

        var opts = GhosttyTerminalSelectWordBetweenOptions()
        opts.size = MemoryLayout<GhosttyTerminalSelectWordBetweenOptions>.stride
        opts.start = start
        opts.end = end
        var sel = GhosttySelection()
        let boundaries = selectionWordChars
        let result: GhosttyResult = boundaries.withUnsafeBufferPointer { buf in
            if buf.isEmpty {
                opts.boundary_codepoints = nil
                opts.boundary_codepoints_len = 0
            } else {
                opts.boundary_codepoints = buf.baseAddress
                opts.boundary_codepoints_len = buf.count
            }
            return ghostty_terminal_select_word_between(term, &opts, &sel)
        }
        guard result == GHOSTTY_SUCCESS else { return false }
        installSelectionLocked(term: term, selection: sel)
        return true
    }

    private func wordBetweenLocked(
        term: GhosttyTerminal,
        start: GhosttyGridRef,
        end: GhosttyGridRef,
        boundaries: [UInt32]
    ) -> GhosttySelection? {
        var opts = GhosttyTerminalSelectWordBetweenOptions()
        opts.size = MemoryLayout<GhosttyTerminalSelectWordBetweenOptions>.stride
        opts.start = start
        opts.end = end
        var sel = GhosttySelection()
        let result: GhosttyResult = boundaries.withUnsafeBufferPointer { buf in
            if buf.isEmpty {
                opts.boundary_codepoints = nil
                opts.boundary_codepoints_len = 0
            } else {
                opts.boundary_codepoints = buf.baseAddress
                opts.boundary_codepoints_len = buf.count
            }
            return ghostty_terminal_select_word_between(term, &opts, &sel)
        }
        return result == GHOSTTY_SUCCESS ? sel : nil
    }

    private func screenPointLocked(
        term: GhosttyTerminal,
        ref: GhosttyGridRef
    ) -> GhosttyPointCoordinate? {
        var refValue = ref
        var pt = GhosttyPointCoordinate()
        guard ghostty_terminal_point_from_grid_ref(
            term,
            &refValue,
            GHOSTTY_POINT_TAG_SCREEN,
            &pt
        ) == GHOSTTY_SUCCESS else { return nil }
        return pt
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
        guard let term = terminal,
              let startRef = viewportGridRefLocked(term: term, col: startCol, row: startRow),
              let endRef = viewportGridRefLocked(term: term, col: endCol, row: endRow),
              let startPt = screenPointLocked(term: term, ref: startRef),
              let endPt = screenPointLocked(term: term, ref: endRef)
        else { return false }
        let boundaries = selectionWordChars
        guard let wordStart = wordBetweenLocked(
            term: term,
            start: startRef,
            end: endRef,
            boundaries: boundaries
        ), let wordCurrent = wordBetweenLocked(
            term: term,
            start: endRef,
            end: startRef,
            boundaries: boundaries
        ) else { return false }

        let dragBeforeStart = endPt.y < startPt.y || (endPt.y == startPt.y && endPt.x < startPt.x)
        var sel = GhosttySelection()
        sel.rectangle = false
        if dragBeforeStart {
            sel.start = wordCurrent.start
            sel.end = wordStart.end
        } else {
            sel.start = wordStart.start
            sel.end = wordCurrent.end
        }
        installSelectionLocked(term: term, selection: sel)
        return true
    }

    /// Line selection through libghostty-vt: handles soft-wrapped lines,
    /// trims leading/trailing whitespace by default, and stops at semantic
    /// prompt boundaries like Ghostty's triple-click.
    @discardableResult
    public func selectLine(
        row: Int,
        col: Int = 0,
        semanticPromptBoundary: Bool = true
    ) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal,
              let ref = viewportGridRefLocked(term: term, col: col, row: row)
        else { return false }

        var opts = GhosttyTerminalSelectLineOptions()
        opts.size = MemoryLayout<GhosttyTerminalSelectLineOptions>.stride
        opts.ref = ref
        opts.whitespace = nil
        opts.whitespace_len = 0
        opts.semantic_prompt_boundary = semanticPromptBoundary
        var sel = GhosttySelection()
        guard ghostty_terminal_select_line(term, &opts, &sel) == GHOSTTY_SUCCESS else {
            return false
        }
        installSelectionLocked(term: term, selection: sel)
        return true
    }

    /// Selects all selectable content, including scrollback, matching
    /// Ghostty's `select_all` binding. Returns false (leaving any existing
    /// selection untouched) when there is no selectable content.
    @discardableResult
    public func selectAll() -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return false }
        var sel = GhosttySelection()
        guard ghostty_terminal_select_all(term, &sel) == GHOSTTY_SUCCESS else {
            return false
        }
        installSelectionLocked(term: term, selection: sel)
        return true
    }

    /// Semantic command-output selection under a viewport cell. Returns false
    /// and leaves any existing selection alone when the cell is not output or
    /// there is no semantic prompt information.
    @discardableResult
    public func selectOutput(col: Int, row: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal,
              let ref = viewportGridRefLocked(term: term, col: col, row: row)
        else { return false }
        var refValue = ref
        var sel = GhosttySelection()
        guard ghostty_terminal_select_output(term, &refValue, &sel) == GHOSTTY_SUCCESS else {
            return false
        }
        installSelectionLocked(term: term, selection: sel)
        return true
    }

    public func clearSelection() {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, nil)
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

    private static func behavior(from raw: GhosttySelectionGestureBehavior) -> SelectionGestureBehavior {
        if raw == GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD { return .word }
        if raw == GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE { return .line }
        if raw == GHOSTTY_SELECTION_GESTURE_BEHAVIOR_OUTPUT { return .output }
        return .cell
    }

    private static func autoscroll(from raw: GhosttySelectionGestureAutoscroll) -> SelectionGestureAutoscroll {
        if raw == GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_UP { return .up }
        if raw == GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_DOWN { return .down }
        return .none
    }

    private func gestureOutcomeLocked(
        gesture: GhosttySelectionGesture,
        term: GhosttyTerminal
    ) -> SelectionGestureOutcome {
        var outcome = SelectionGestureOutcome()
        var count: UInt8 = 0
        if ghostty_selection_gesture_get(
            gesture,
            term,
            GHOSTTY_SELECTION_GESTURE_DATA_CLICK_COUNT,
            &count
        ) == GHOSTTY_SUCCESS {
            outcome.clickCount = Int(count)
        }
        var dragged = false
        if ghostty_selection_gesture_get(
            gesture,
            term,
            GHOSTTY_SELECTION_GESTURE_DATA_DRAGGED,
            &dragged
        ) == GHOSTTY_SUCCESS {
            outcome.dragged = dragged
        }
        var autoscroll: GhosttySelectionGestureAutoscroll = GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE
        if ghostty_selection_gesture_get(
            gesture,
            term,
            GHOSTTY_SELECTION_GESTURE_DATA_AUTOSCROLL,
            &autoscroll
        ) == GHOSTTY_SUCCESS {
            outcome.autoscroll = Self.autoscroll(from: autoscroll)
        }
        var behavior: GhosttySelectionGestureBehavior = GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL
        if ghostty_selection_gesture_get(
            gesture,
            term,
            GHOSTTY_SELECTION_GESTURE_DATA_BEHAVIOR,
            &behavior
        ) == GHOSTTY_SUCCESS {
            outcome.behavior = Self.behavior(from: behavior)
        }
        return outcome
    }

    @discardableResult
    private func applyGestureWordBoundariesLocked(
        event: GhosttySelectionGestureEvent,
        boundaries: [UInt32]
    ) -> GhosttyResult {
        if boundaries.isEmpty {
            return ghostty_selection_gesture_event_set(
                event,
                GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS,
                nil
            )
        }
        return boundaries.withUnsafeBufferPointer { buf in
            var codepoints = GhosttyCodepoints(ptr: buf.baseAddress, len: buf.count)
            return ghostty_selection_gesture_event_set(
                event,
                GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS,
                &codepoints
            )
        }
    }

    @discardableResult
    private func setGestureOption(
        _ event: GhosttySelectionGestureEvent,
        _ option: GhosttySelectionGestureEventOption,
        _ value: UnsafeRawPointer?
    ) -> GhosttyResult {
        ghostty_selection_gesture_event_set(event, option, value)
    }

    /// Feeds a left-button press to libghostty-vt's selection gesture.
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
        guard let term = terminal,
              let gesture = selectionGesture,
              let event = selectionPressEvent
        else { return SelectionGestureOutcome() }

        let cell = geometry.viewportCell(x: Double(positionPx.x), y: Double(positionPx.y))
        guard let ref = viewportGridRefLocked(term: term, col: cell.col, row: cell.row) else {
            return gestureOutcomeLocked(gesture: gesture, term: term)
        }

        var refValue = ref
        guard setGestureOption(
            event,
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
            &refValue
        ) == GHOSTTY_SUCCESS else {
            return gestureOutcomeLocked(gesture: gesture, term: term)
        }
        var position = GhosttySurfacePosition(
            x: Double(positionPx.x),
            y: Double(positionPx.y)
        )
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, &position)
        var time = timeNs
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_TIME_NS, &time)
        var interval = Self.effectiveClickRepeatIntervalNanoseconds(
            configuredMilliseconds: clickRepeatIntervalMs
        )
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_INTERVAL_NS, &interval)
        var distance = Double(geometry.cellWidthPx)
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_DISTANCE, &distance)
        _ = applyGestureWordBoundariesLocked(event: event, boundaries: selectionWordChars)
        var behaviors = GhosttySelectionGestureBehaviors(
            single_click: GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL,
            double_click: GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD,
            triple_click: ctrlOrSuper
                ? GHOSTTY_SELECTION_GESTURE_BEHAVIOR_OUTPUT
                : GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE
        )
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_BEHAVIORS, &behaviors)

        var selection = GhosttySelection()
        let result = ghostty_selection_gesture_event(gesture, term, event, &selection)
        var outcome = gestureOutcomeLocked(gesture: gesture, term: term)
        if result == GHOSTTY_SUCCESS {
            installSelectionLocked(term: term, selection: selection)
            outcome.producedSelection = true
        } else if result == GHOSTTY_NO_VALUE {
            // Surface clears an existing selection on a fresh single click
            // (cell behavior returns no selection on press).
            if outcome.clickCount == 1, hasSelectionLocked(term: term) {
                ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, nil)
                bumpSelectionGeneration()
                notifyFrameDirty()
                outcome.clearedSelection = true
            }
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
        guard let term = terminal,
              let gesture = selectionGesture,
              let event = selectionDragEvent
        else { return SelectionGestureOutcome() }

        var outcome = gestureOutcomeLocked(gesture: gesture, term: term)
        guard outcome.clickCount > 0 else { return outcome }

        let cell = geometry.viewportCell(x: Double(positionPx.x), y: Double(positionPx.y))
        guard let ref = viewportGridRefLocked(term: term, col: cell.col, row: cell.row) else {
            return outcome
        }

        var refValue = ref
        guard setGestureOption(
            event,
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
            &refValue
        ) == GHOSTTY_SUCCESS else { return outcome }
        var position = GhosttySurfacePosition(
            x: Double(positionPx.x),
            y: Double(positionPx.y)
        )
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, &position)
        var isRectangle = rectangle
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE, &isRectangle)
        _ = applyGestureWordBoundariesLocked(event: event, boundaries: selectionWordChars)
        var libGeometry = geometry.ghosttyGeometry
        guard setGestureOption(
            event,
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY,
            &libGeometry
        ) == GHOSTTY_SUCCESS else { return outcome }

        var selection = GhosttySelection()
        let result = ghostty_selection_gesture_event(gesture, term, event, &selection)
        outcome = gestureOutcomeLocked(gesture: gesture, term: term)
        if result == GHOSTTY_SUCCESS {
            installSelectionLocked(term: term, selection: selection)
            outcome.producedSelection = true
        } else if result == GHOSTTY_NO_VALUE, outcome.clickCount > 0 {
            // Surface applies `setSelection(drag_selection)` even when the drag
            // produced null (for example before crossing the cell threshold).
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, nil)
            bumpSelectionGeneration()
            notifyFrameDirty()
            outcome.clearedSelection = true
        }
        return outcome
    }

    /// Feeds one autoscroll timer tick. The library scrolls the viewport by
    /// exactly one row, continues the drag at the pointer's viewport cell and
    /// reports the resulting selection and autoscroll direction.
    public func selectionGestureAutoscrollTick(
        positionPx: CGPoint,
        geometry: TerminalSelectionGeometry,
        rectangle: Bool
    ) -> SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal,
              let gesture = selectionGesture,
              let event = selectionAutoscrollEvent
        else { return SelectionGestureOutcome() }

        var outcome = gestureOutcomeLocked(gesture: gesture, term: term)
        guard outcome.clickCount > 0 else {
            outcome.autoscroll = .none
            return outcome
        }

        let cell = geometry.viewportCell(x: Double(positionPx.x), y: Double(positionPx.y))
        var viewport = GhosttyPointCoordinate(
            x: UInt16(clamping: max(0, cell.col)),
            y: UInt32(clamping: max(0, cell.row))
        )
        guard setGestureOption(
            event,
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_VIEWPORT,
            &viewport
        ) == GHOSTTY_SUCCESS else { return outcome }
        var position = GhosttySurfacePosition(
            x: Double(positionPx.x),
            y: Double(positionPx.y)
        )
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, &position)
        var isRectangle = rectangle
        _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE, &isRectangle)
        _ = applyGestureWordBoundariesLocked(event: event, boundaries: selectionWordChars)
        var libGeometry = geometry.ghosttyGeometry
        guard setGestureOption(
            event,
            GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY,
            &libGeometry
        ) == GHOSTTY_SUCCESS else { return outcome }

        var selection = GhosttySelection()
        let result = ghostty_selection_gesture_event(gesture, term, event, &selection)
        outcome = gestureOutcomeLocked(gesture: gesture, term: term)
        if result == GHOSTTY_SUCCESS {
            installSelectionLocked(term: term, selection: selection)
            outcome.producedSelection = true
        } else if result == GHOSTTY_NO_VALUE {
            if outcome.clickCount == 0 {
                // The tracked press pin is no longer on the active screen;
                // libghostty reset the gesture. Leave any existing selection
                // alone and let the caller stop the timer.
                outcome.autoscroll = .none
            } else if outcome.autoscroll != .none {
                ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, nil)
                bumpSelectionGeneration()
                notifyFrameDirty()
                outcome.clearedSelection = true
            }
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
        guard let term = terminal,
              let gesture = selectionGesture,
              let event = selectionReleaseEvent
        else { return SelectionGestureOutcome() }

        var releaseRef: GhosttyGridRef?
        if let positionPx, let geometry {
            let cell = geometry.viewportCell(x: Double(positionPx.x), y: Double(positionPx.y))
            releaseRef = viewportGridRefLocked(term: term, col: cell.col, row: cell.row)
        }
        if var ref = releaseRef {
            _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF, &ref)
        } else {
            _ = setGestureOption(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF, nil)
        }
        _ = ghostty_selection_gesture_event(gesture, term, event, nil)
        return gestureOutcomeLocked(gesture: gesture, term: term)
    }

    /// Feeds a deep press (force/trackpad pressure) during an active left
    /// drag: selects the pressed word and consumes the clicks/drag state.
    public func selectionGestureDeepPress() -> SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal,
              let gesture = selectionGesture,
              let event = selectionDeepPressEvent
        else { return SelectionGestureOutcome() }

        _ = applyGestureWordBoundariesLocked(event: event, boundaries: selectionWordChars)
        var selection = GhosttySelection()
        let result = ghostty_selection_gesture_event(gesture, term, event, &selection)
        var outcome = gestureOutcomeLocked(gesture: gesture, term: term)
        if result == GHOSTTY_SUCCESS {
            installSelectionLocked(term: term, selection: selection)
            outcome.producedSelection = true
        }
        return outcome
    }

    /// Cancels any active click sequence and releases the gesture's tracked
    /// pin. Used when mouse reporting takes over or the pointer is lost.
    public func resetSelectionGesture() {
        lock.lock(); defer { lock.unlock() }
        resetSelectionGestureLocked()
    }

    /// Current gesture state snapshot (click count, dragged, autoscroll, behavior).
    public var selectionGestureState: SelectionGestureOutcome {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal, let gesture = selectionGesture else {
            return SelectionGestureOutcome()
        }
        return gestureOutcomeLocked(gesture: gesture, term: term)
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
        guard let term = terminal else { return NSRange(location: 0, length: 0) }
        var sel = GhosttySelection()
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) == GHOSTTY_SUCCESS else {
            return NSRange(location: 0, length: 0)
        }
        guard var ordered = orderedSelection(term: term, selection: sel) else {
            return NSRange(location: 0, length: 0)
        }
        let cols = Int(_cols)
        let rows = Int(_rows)
        guard cols > 0, rows > 0 else { return NSRange(location: 0, length: 0) }
        let maxIndex = rows * cols - 1
        var startPt = GhosttyPointCoordinate()
        var endPt = GhosttyPointCoordinate()
        let startOK = ghostty_terminal_point_from_grid_ref(
            term, &ordered.start, GHOSTTY_POINT_TAG_VIEWPORT, &startPt
        ) == GHOSTTY_SUCCESS
        let endOK = ghostty_terminal_point_from_grid_ref(
            term, &ordered.end, GHOSTTY_POINT_TAG_VIEWPORT, &endPt
        ) == GHOSTTY_SUCCESS
        if startOK && endOK {
            let start = max(0, min(maxIndex, Int(startPt.y) * cols + Int(startPt.x)))
            let end = max(0, min(maxIndex, Int(endPt.y) * cols + Int(endPt.x)))
            return TerminalAccessibilityText.selectionRange(start: start, end: end)
        }
        if startOK {
            let start = max(0, min(maxIndex, Int(startPt.y) * cols + Int(startPt.x)))
            return TerminalAccessibilityText.selectionRange(start: start, end: maxIndex)
        }
        if endOK {
            let end = max(0, min(maxIndex, Int(endPt.y) * cols + Int(endPt.x)))
            return TerminalAccessibilityText.selectionRange(start: 0, end: end)
        }
        let corners = [(0, 0), (cols - 1, rows - 1)]
        for (col, row) in corners {
            let pt = GhosttyPoint(
                tag: GHOSTTY_POINT_TAG_VIEWPORT,
                value: GhosttyPointValue(
                    coordinate: GhosttyPointCoordinate(x: UInt16(col), y: UInt32(row))
                )
            )
            var inside = false
            if ghostty_terminal_selection_contains(term, &sel, pt, &inside) == GHOSTTY_SUCCESS, inside {
                return NSRange(location: 0, length: rows * cols)
            }
        }
        return NSRange(location: 0, length: 0)
    }

    /// Top-left viewport cell of the active selection, used for QuickLook and
    /// IME anchoring.
    public func selectionTopLeftViewportCell() -> (col: Int, row: Int)? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var sel = GhosttySelection()
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) == GHOSTTY_SUCCESS else {
            return nil
        }
        guard var ordered = orderedSelection(term: term, selection: sel) else { return nil }
        var pt = GhosttyPointCoordinate()
        if ghostty_terminal_point_from_grid_ref(
            term, &ordered.start, GHOSTTY_POINT_TAG_VIEWPORT, &pt
        ) == GHOSTTY_SUCCESS {
            return (Int(pt.x), Int(pt.y))
        }
        let origin = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_VIEWPORT,
            value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: 0, y: 0))
        )
        var inside = false
        if ghostty_terminal_selection_contains(term, &sel, origin, &inside) == GHOSTTY_SUCCESS, inside {
            return (0, 0)
        }
        return (0, 0)
    }

    private func orderedSelection(term: GhosttyTerminal, selection: GhosttySelection) -> GhosttySelection? {
        var sel = selection
        var ordered = GhosttySelection()
        if ghostty_terminal_selection_ordered(
            term, &sel, GHOSTTY_SELECTION_ORDER_FORWARD, &ordered
        ) == GHOSTTY_SUCCESS {
            return ordered
        }
        return nil
    }

    public var hasSelection: Bool {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return false }
        var sel = GhosttySelection()
        return ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) == GHOSTTY_SUCCESS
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
        guard let term = terminal, let fmt = formatter else { return nil }

        var selection = GhosttySelection()
        var hasSelection = false
        if selectionOnly {
            guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &selection) == GHOSTTY_SUCCESS else {
                return nil
            }
            hasSelection = true
        }
        return formatLocked(
            term: term,
            fmt: fmt,
            emit: emit,
            selection: hasSelection ? selection : nil,
            trimTrailingSpaces: trimTrailingSpaces
        )
    }

    /// Formats the scrollback history (`write_scrollback_file`). Returns nil
    /// when there is no history or the terminal is on the alternate screen.
    public func formatHistory(
        emit: GhosttyFormatterFormat = GHOSTTY_FORMATTER_FORMAT_PLAIN,
        trimTrailingSpaces: Bool = false
    ) -> String? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal, let fmt = formatter else { return nil }
        // Ghostty's `write_scrollback_file:history` does not support the
        // alternate screen (it has no scrollback of its own).
        var activeScreen: GhosttyTerminalScreen = GHOSTTY_TERMINAL_SCREEN_PRIMARY
        if ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN, &activeScreen) == GHOSTTY_SUCCESS,
           activeScreen == GHOSTTY_TERMINAL_SCREEN_ALTERNATE
        {
            return nil
        }
        var historyRows: Int = 0
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SCROLLBACK_ROWS, &historyRows) == GHOSTTY_SUCCESS,
              historyRows > 0
        else { return nil }
        let cols = Int(_cols)
        guard cols > 0 else { return nil }
        let p1 = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_HISTORY,
            value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: 0, y: 0))
        )
        let p2 = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_HISTORY,
            value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: UInt16(max(0, cols - 1)), y: UInt32(max(0, historyRows - 1))))
        )
        var selection = GhosttySelection()
        selection.rectangle = false
        guard ghostty_terminal_grid_ref(term, p1, &selection.start) == GHOSTTY_SUCCESS,
              ghostty_terminal_grid_ref(term, p2, &selection.end) == GHOSTTY_SUCCESS
        else { return nil }
        return formatLocked(
            term: term,
            fmt: fmt,
            emit: emit,
            selection: selection,
            trimTrailingSpaces: trimTrailingSpaces
        )
    }

    private func formatLocked(
        term: GhosttyTerminal,
        fmt: GhosttyFormatter,
        emit: GhosttyFormatterFormat,
        selection: GhosttySelection?,
        trimTrailingSpaces: Bool
    ) -> String? {
        var emitValue = emit
        var unwrap = true
        var trim = trimTrailingSpaces
        ghostty_formatter_set(fmt, GHOSTTY_FORMATTER_OPT_EMIT, &emitValue)
        ghostty_formatter_set(fmt, GHOSTTY_FORMATTER_OPT_UNWRAP, &unwrap)
        ghostty_formatter_set(fmt, GHOSTTY_FORMATTER_OPT_TRIM, &trim)
        if var selection {
            ghostty_formatter_set(fmt, GHOSTTY_FORMATTER_OPT_SELECTION, &selection)
        } else {
            ghostty_formatter_set(fmt, GHOSTTY_FORMATTER_OPT_SELECTION, nil)
        }

        var ptr: UnsafeMutablePointer<UInt8>?
        var len = 0
        let res = ghostty_formatter_format_alloc(fmt, nil, &ptr, &len)
        if selection != nil {
            ghostty_formatter_set(fmt, GHOSTTY_FORMATTER_OPT_SELECTION, nil)
        }
        guard res == GHOSTTY_SUCCESS, let ptr, len > 0 else { return nil }
        defer { ghostty_free(nil, ptr, len) }
        guard let text = String(bytes: UnsafeBufferPointer(start: ptr, count: len), encoding: .utf8) else {
            return nil
        }
        // clipboard-codepoint-map applies to plain text copying only; VT and
        // HTML output keep their own encodings (matching Ghostty).
        if emit == GHOSTTY_FORMATTER_FORMAT_PLAIN, !clipboardCodepointMap.isEmpty {
            return clipboardCodepointMap.apply(to: text)
        }
        return text
    }

    public func adjustSelection(dx: Int, dy: Int) {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return }
        var sel = GhosttySelection()
        if ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) != GHOSTTY_SUCCESS {
            var cursorX: UInt16 = 0
            var cursorY: UInt16 = 0
            ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CURSOR_X, &cursorX)
            ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CURSOR_Y, &cursorY)
            let pt = GhosttyPoint(
                tag: GHOSTTY_POINT_TAG_VIEWPORT,
                value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: cursorX, y: UInt32(cursorY)))
            )
            var ref = GhosttyGridRef()
            guard ghostty_terminal_grid_ref(term, pt, &ref) == GHOSTTY_SUCCESS else { return }
            var fresh = GhosttySelection()
            fresh.rectangle = false
            fresh.start = ref
            fresh.end = ref
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, &fresh)
            guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) == GHOSTTY_SUCCESS else { return }
        }

        let adjustment: GhosttySelectionAdjust?
        if dx < 0 {
            adjustment = GHOSTTY_SELECTION_ADJUST_LEFT
        } else if dx > 0 {
            adjustment = GHOSTTY_SELECTION_ADJUST_RIGHT
        } else if dy < 0 {
            adjustment = GHOSTTY_SELECTION_ADJUST_UP
        } else if dy > 0 {
            adjustment = GHOSTTY_SELECTION_ADJUST_DOWN
        } else {
            adjustment = nil
        }
        guard let adjustment else { return }

        if ghostty_terminal_selection_adjust(term, &sel, adjustment) == GHOSTTY_SUCCESS {
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, &sel)
            bumpSelectionGeneration()
            notifyFrameDirty()
        }
    }

    /// Applies one of Ghostty's ten `adjust_selection` directions.
    public func adjustSelection(direction: String) -> Bool {
        let adjustment: GhosttySelectionAdjust
        switch direction {
        case "left": adjustment = GHOSTTY_SELECTION_ADJUST_LEFT
        case "right": adjustment = GHOSTTY_SELECTION_ADJUST_RIGHT
        case "up": adjustment = GHOSTTY_SELECTION_ADJUST_UP
        case "down": adjustment = GHOSTTY_SELECTION_ADJUST_DOWN
        case "page_up": adjustment = GHOSTTY_SELECTION_ADJUST_PAGE_UP
        case "page_down": adjustment = GHOSTTY_SELECTION_ADJUST_PAGE_DOWN
        case "home": adjustment = GHOSTTY_SELECTION_ADJUST_HOME
        case "end": adjustment = GHOSTTY_SELECTION_ADJUST_END
        case "beginning_of_line": adjustment = GHOSTTY_SELECTION_ADJUST_BEGINNING_OF_LINE
        case "end_of_line": adjustment = GHOSTTY_SELECTION_ADJUST_END_OF_LINE
        default: return false
        }
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return false }
        var sel = GhosttySelection()
        if ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) != GHOSTTY_SUCCESS {
            var cursorX: UInt16 = 0
            var cursorY: UInt16 = 0
            ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CURSOR_X, &cursorX)
            ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_CURSOR_Y, &cursorY)
            let pt = GhosttyPoint(
                tag: GHOSTTY_POINT_TAG_VIEWPORT,
                value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: cursorX, y: UInt32(cursorY)))
            )
            var ref = GhosttyGridRef()
            guard ghostty_terminal_grid_ref(term, pt, &ref) == GHOSTTY_SUCCESS else { return false }
            var fresh = GhosttySelection()
            fresh.rectangle = false
            fresh.start = ref
            fresh.end = ref
            ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, &fresh)
            guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &sel) == GHOSTTY_SUCCESS else { return false }
        }
        guard ghostty_terminal_selection_adjust(term, &sel, adjustment) == GHOSTTY_SUCCESS else {
            return false
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SELECTION, &sel)
        bumpSelectionGeneration()
        notifyFrameDirty()
        return true
    }

    public func hyperlinkURI(col: Int, row: Int) -> String? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        return hyperlinkURI(term: term, col: col, row: row)
    }

    /// All viewport cells sharing the OSC 8 hyperlink at (col, row), along
    /// with its URI. Matches Ghostty's hovered-link cell set: a link may wrap
    /// across rows, so every viewport cell with the same URI is included.
    public func hyperlinkRange(col: Int, row: Int) -> (uri: String, cells: Set<Int>)? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        let colCount = Int(_cols)
        let rowCount = Int(_rows)
        guard col >= 0, col < colCount, row >= 0, row < rowCount else { return nil }
        guard let target = hyperlinkURI(term: term, col: col, row: row) else { return nil }
        var cells = Set<Int>()
        for y in 0..<rowCount {
            for x in 0..<colCount where hyperlinkURI(term: term, col: x, row: y) == target {
                cells.insert(y * 65536 + x)
            }
        }
        guard !cells.isEmpty else { return nil }
        return (target, cells)
    }

    private func hyperlinkURI(term: GhosttyTerminal, col: Int, row: Int) -> String? {
        let pt = GhosttyPoint(
            tag: GHOSTTY_POINT_TAG_VIEWPORT,
            value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: UInt16(max(0, col)), y: UInt32(max(0, row))))
        )
        var ref = GhosttyGridRef()
        guard ghostty_terminal_grid_ref(term, pt, &ref) == GHOSTTY_SUCCESS else { return nil }

        var needed = 0
        let res = ghostty_grid_ref_hyperlink_uri(&ref, nil, 0, &needed)
        guard res == GHOSTTY_OUT_OF_SPACE || (res == GHOSTTY_SUCCESS && needed > 0), needed > 0 else { return nil }
        var buf = [UInt8](repeating: 0, count: needed)
        var written = 0
        let res2 = buf.withUnsafeMutableBufferPointer { b in
            ghostty_grid_ref_hyperlink_uri(&ref, b.baseAddress, b.count, &written)
        }
        guard res2 == GHOSTTY_SUCCESS, written > 0 else { return nil }
        return String(bytes: buf.prefix(written), encoding: .utf8)
    }

    // MARK: - Search

    public func updateSearch(needle: String) -> (selectedIndex: Int?, total: Int) {
        lock.lock(); defer { lock.unlock() }
        activeSearchNeedle = needle
        guard let term = terminal else { return (nil, 0) }
        if needle.isEmpty {
            if let s = searchHandle {
                ghostty_search_free(s)
                searchHandle = nil
            }
            notifyFrameDirty()
            return (nil, 0)
        }

        if searchHandle == nil {
            var s: GhosttySearch?
            ghostty_search_new(nil, &s, term)
            searchHandle = s
        }
        guard let s = searchHandle else { return (nil, 0) }

        let bytes = Array(needle.utf8)
        bytes.withUnsafeBufferPointer { buf in
            var gs = GhosttyString(ptr: buf.baseAddress, len: buf.count)
            ghostty_search_set(s, GHOSTTY_SEARCH_OPT_NEEDLE, &gs)
        }
        _ = ghostty_search_run(s)

        var total = 0
        ghostty_search_get(s, GHOSTTY_SEARCH_DATA_TOTAL_MATCHES, &total)
        if total > 0 {
            _ = ghostty_search_select_next(s)
        }
        var selectedIdx = 0
        let hasSel = ghostty_search_get(s, GHOSTTY_SEARCH_DATA_SELECTED_INDEX, &selectedIdx) == GHOSTTY_SUCCESS
        notifyFrameDirty()
        return (hasSel ? selectedIdx : nil, total)
    }

    public func searchNext() -> (selectedIndex: Int?, total: Int) {
        lock.lock(); defer { lock.unlock() }
        guard let s = searchHandle else { return (nil, 0) }
        _ = ghostty_search_select_next(s)
        var total = 0
        ghostty_search_get(s, GHOSTTY_SEARCH_DATA_TOTAL_MATCHES, &total)
        var idx = 0
        let hasSel = ghostty_search_get(s, GHOSTTY_SEARCH_DATA_SELECTED_INDEX, &idx) == GHOSTTY_SUCCESS
        notifyFrameDirty()
        return (hasSel ? idx : nil, total)
    }

    public func searchPrevious() -> (selectedIndex: Int?, total: Int) {
        lock.lock(); defer { lock.unlock() }
        guard let s = searchHandle else { return (nil, 0) }
        _ = ghostty_search_select_prev(s)
        var total = 0
        ghostty_search_get(s, GHOSTTY_SEARCH_DATA_TOTAL_MATCHES, &total)
        var idx = 0
        let hasSel = ghostty_search_get(s, GHOSTTY_SEARCH_DATA_SELECTED_INDEX, &idx) == GHOSTTY_SUCCESS
        notifyFrameDirty()
        return (hasSel ? idx : nil, total)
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
        guard let term = terminal else { return nil }
        var storageLimit: UInt64 = 0
        var fileEnabled = false
        var tempDir = GhosttyString()
        var sharedMemoryEnabled = false
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_STORAGE_LIMIT, &storageLimit) == GHOSTTY_SUCCESS,
              ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_FILE, &fileEnabled) == GHOSTTY_SUCCESS,
              ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_TEMP_FILE, &tempDir) == GHOSTTY_SUCCESS,
              ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_KITTY_IMAGE_MEDIUM_SHARED_MEM, &sharedMemoryEnabled) == GHOSTTY_SUCCESS
        else { return nil }
        let directory: String
        if let ptr = tempDir.ptr, tempDir.len > 0 {
            directory = String(bytes: UnsafeBufferPointer(start: ptr, count: tempDir.len), encoding: .utf8) ?? ""
        } else {
            directory = ""
        }
        return KittyImageOptionSnapshot(
            storageLimit: storageLimit,
            fileEnabled: fileEnabled,
            tempFileDirectory: directory,
            sharedMemoryEnabled: sharedMemoryEnabled
        )
    }

    public func kittyImage(id: UInt32) -> TerminalKittyImage? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var graphics: GhosttyKittyGraphics?
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_KITTY_GRAPHICS, &graphics) == GHOSTTY_SUCCESS,
              let graphics,
              let image = ghostty_kitty_graphics_image(graphics, id)
        else { return nil }

        var width: UInt32 = 0
        var height: UInt32 = 0
        var format: GhosttyKittyImageFormat = GHOSTTY_KITTY_IMAGE_FORMAT_RGBA
        var generation: UInt64 = 0
        var pixels = GhosttyString()
        guard ghostty_kitty_graphics_image_get(image, GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_WIDTH, &width) == GHOSTTY_SUCCESS,
              ghostty_kitty_graphics_image_get(image, GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_HEIGHT, &height) == GHOSTTY_SUCCESS,
              ghostty_kitty_graphics_image_get(image, GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_FORMAT, &format) == GHOSTTY_SUCCESS,
              ghostty_kitty_graphics_image_get(image, GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_GENERATION, &generation) == GHOSTTY_SUCCESS,
              ghostty_kitty_graphics_image_get(image, GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_PIXELS, &pixels) == GHOSTTY_SUCCESS,
              let ptr = pixels.ptr, pixels.len > 0, width > 0, height > 0
        else { return nil }

        let data = Data(bytes: ptr, count: pixels.len)
        return TerminalKittyImage(
            width: Int(width),
            height: Int(height),
            format: Int(format.rawValue),
            generation: generation,
            pixels: data
        )
    }

    public func kittyAnimationTick(nowMs: UInt64) -> UInt64? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        var graphics: GhosttyKittyGraphics?
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_KITTY_GRAPHICS, &graphics) == GHOSTTY_SUCCESS,
              let graphics
        else { return nil }
        var nextMs: UInt64 = 0
        guard ghostty_kitty_graphics_animation_tick(graphics, nowMs, &nextMs) == GHOSTTY_SUCCESS else {
            return nil
        }
        return nextMs
    }

    // MARK: - Frame Extraction

    public func extractFrame() -> TerminalFrame {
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

    /// Copy the terminal into the caller-owned render state under the
    /// terminal lock, then collect the auxiliary state that has no render
    /// state counterpart (scrollbar, search highlights, selection, palette).
    fileprivate func beginRenderUpdate(on state: GhosttyRenderState) -> TerminalRenderAuxiliary? {
        lock.lock(); defer { lock.unlock() }
        guard let term = terminal else { return nil }
        guard ghostty_render_state_begin_update(state, term) == GHOSTTY_SUCCESS else { return nil }

        var sb = GhosttyTerminalScrollbar()
        ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SCROLLBAR, &sb)
        let scrollbar = TerminalScrollbarState(total: Int(sb.total), offset: Int(sb.offset), len: Int(sb.len))
        let (searchAll, searchActive) = collectViewportSearchHighlights()
        let selectionHash = currentSelectionHash(term: term)
        let selectionRows = currentSelectionRows(term: term)
        let markPending = pendingPromptRowMark || semanticPromptActive
        pendingPromptRowMark = false
        return TerminalRenderAuxiliary(
            scrollbar: scrollbar,
            searchMatchCells: searchAll,
            activeSearchCells: searchActive,
            selectionHash: selectionHash,
            selectionRows: selectionRows,
            palette: theme.palette,
            minimumContrast: minimumContrast,
            defaultCursorColor: theme.cursor,
            passwordInput: pty.passwordInputActive,
            promptRowIds: promptRowIds,
            semanticPromptActive: semanticPromptActive,
            markPendingPromptRow: markPending
        )
    }

    private func currentSelectionHash(term: GhosttyTerminal) -> Int {
        var selection = GhosttySelection()
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &selection) == GHOSTTY_SUCCESS else {
            return 0
        }
        var hasher = Hasher()
        withUnsafeBytes(of: selection) { raw in
            for byte in raw {
                hasher.combine(byte)
            }
        }
        return hasher.finalize()
    }

    private func currentSelectionRows(term: GhosttyTerminal) -> Set<Int> {
        let rowCount = Int(rows)
        let colCount = Int(cols)
        guard rowCount > 0, colCount > 0 else { return [] }
        var selection = GhosttySelection()
        guard ghostty_terminal_get(term, GHOSTTY_TERMINAL_DATA_SELECTION, &selection) == GHOSTTY_SUCCESS else {
            return []
        }
        var ordered = GhosttySelection()
        guard ghostty_terminal_selection_ordered(term, &selection, GHOSTTY_SELECTION_ORDER_FORWARD, &ordered) == GHOSTTY_SUCCESS else {
            return []
        }
        var pStart = GhosttyPointCoordinate()
        var pEnd = GhosttyPointCoordinate()
        let startResult = ghostty_terminal_point_from_grid_ref(term, &ordered.start, GHOSTTY_POINT_TAG_VIEWPORT, &pStart)
        let endResult = ghostty_terminal_point_from_grid_ref(term, &ordered.end, GHOSTTY_POINT_TAG_VIEWPORT, &pEnd)
        if startResult == GHOSTTY_SUCCESS, endResult == GHOSTTY_SUCCESS {
            let lo = max(0, min(Int(pStart.y), Int(pEnd.y)))
            let hi = min(rowCount - 1, max(Int(pStart.y), Int(pEnd.y)))
            guard lo <= hi else { return [] }
            return Set(lo...hi)
        }
        // Selections whose ends reach into scrollback cannot be expressed in
        // viewport coordinates, so probe the visible rows against the snapshot.
        let rawX = [0, colCount - 1, Int(ordered.start.x), Int(ordered.end.x)]
        let candidateXs = Array(Set(rawX.map { max(0, min(colCount - 1, $0)) }))
        var out = Set<Int>()
        for y in 0..<rowCount {
            for x in candidateXs {
                let pt = GhosttyPoint(
                    tag: GHOSTTY_POINT_TAG_VIEWPORT,
                    value: GhosttyPointValue(coordinate: GhosttyPointCoordinate(x: UInt16(x), y: UInt32(y)))
                )
                var contains = false
                if ghostty_terminal_selection_contains(term, &selection, pt, &contains) == GHOSTTY_SUCCESS, contains {
                    out.insert(y)
                    break
                }
            }
        }
        return out
    }

    static func rowIdHash(_ id: GhosttyRenderStateRowId) -> UInt64 {
        withUnsafeBytes(of: id) { raw in
            guard raw.count >= 16 else { return 0 }
            let low = raw.loadUnaligned(fromByteOffset: 0, as: UInt64.self)
            let high = raw.loadUnaligned(fromByteOffset: 8, as: UInt64.self)
            return low &* 0x9E3779B97F4A7C15 &+ high
        }
    }

    private func collectViewportSearchHighlights() -> (Set<Int>, Set<Int>) {
        guard let term = terminal, let s = searchHandle, !activeSearchNeedle.isEmpty else {
            return ([], [])
        }
        var allSet = Set<Int>()
        var activeSet = Set<Int>()

        func markSelection(_ sel: GhosttySelection, into target: inout Set<Int>) {
            var input = sel
            var ordered = GhosttySelection()
            guard ghostty_terminal_selection_ordered(term, &input, GHOSTTY_SELECTION_ORDER_FORWARD, &ordered) == GHOSTTY_SUCCESS else {
                return
            }
            var pStart = GhosttyPointCoordinate()
            var pEnd = GhosttyPointCoordinate()
            guard ghostty_terminal_point_from_grid_ref(term, &ordered.start, GHOSTTY_POINT_TAG_VIEWPORT, &pStart) == GHOSTTY_SUCCESS,
                  ghostty_terminal_point_from_grid_ref(term, &ordered.end, GHOSTTY_POINT_TAG_VIEWPORT, &pEnd) == GHOSTTY_SUCCESS
            else { return }

            let y0 = Int(pStart.y)
            let x0 = Int(pStart.x)
            let y1 = Int(pEnd.y)
            let x1 = Int(pEnd.x)

            let lo = max(0, y0)
            let hi = min(Int(rows) - 1, y1)
            guard lo <= hi else { return }
            for y in lo...hi {
                let cStart = (y == y0) ? x0 : 0
                let cEnd = (y == y1) ? x1 : Int(cols) - 1
                if cStart <= cEnd {
                    for x in cStart...cEnd {
                        target.insert(y * 65536 + x)
                    }
                }
            }
        }

        var queryBuf = GhosttySelectionBuffer(ptr: nil, cap: 0, len: 0)
        _ = ghostty_search_get(s, GHOSTTY_SEARCH_DATA_VIEWPORT_MATCHES, &queryBuf)
        if queryBuf.len > 0 {
            var storage = [GhosttySelection](repeating: GhosttySelection(), count: queryBuf.len)
            storage.withUnsafeMutableBufferPointer { buf in
                var fillBuf = GhosttySelectionBuffer(ptr: buf.baseAddress, cap: buf.count, len: 0)
                if ghostty_search_get(s, GHOSTTY_SEARCH_DATA_VIEWPORT_MATCHES, &fillBuf) == GHOSTTY_SUCCESS {
                    for i in 0..<fillBuf.len {
                        markSelection(buf[i], into: &allSet)
                    }
                }
            }
        }

        var selectedMatch = GhosttySelection()
        if ghostty_search_get(s, GHOSTTY_SEARCH_DATA_SELECTED_MATCH, &selectedMatch) == GHOSTTY_SUCCESS {
            markSelection(selectedMatch, into: &activeSet)
        }

        return (allSet, activeSet)
    }

    // MARK: - Native Callbacks

    private func installCallbacks() {
        guard let term = terminal else { return }
        let userdata = Unmanaged.passUnretained(self).toOpaque()
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_USERDATA, userdata)

        let writePtyFn: GhosttyTerminalWritePtyFn = { _, ud, data, len in
            guard let ud, let data, len > 0 else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            let bytes = Data(bytes: data, count: len)
            session.sendPty(bytes)
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_WRITE_PTY, unsafeBitCast(writePtyFn, to: UnsafeRawPointer.self))

        let titleFn: GhosttyTerminalTitleChangedFn = { termHandle, ud in
            guard let ud else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            var gs = GhosttyString()
            if ghostty_terminal_get(termHandle, GHOSTTY_TERMINAL_DATA_TITLE, &gs) == GHOSTTY_SUCCESS,
               let ptr = gs.ptr, gs.len > 0
            {
                let str = String(bytes: UnsafeBufferPointer(start: ptr, count: gs.len), encoding: .utf8) ?? ""
                session.handleTitle(str)
            }
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_TITLE_CHANGED, unsafeBitCast(titleFn, to: UnsafeRawPointer.self))

        let pwdFn: GhosttyTerminalPwdChangedFn = { termHandle, ud in
            guard let ud else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            var gs = GhosttyString()
            if ghostty_terminal_get(termHandle, GHOSTTY_TERMINAL_DATA_PWD, &gs) == GHOSTTY_SUCCESS,
               let ptr = gs.ptr, gs.len > 0
            {
                let raw = String(bytes: UnsafeBufferPointer(start: ptr, count: gs.len), encoding: .utf8) ?? ""
                let normalized = GhosttySession.normalizeOsc7Path(raw)
                session.handlePwd(normalized)
            }
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_PWD_CHANGED, unsafeBitCast(pwdFn, to: UnsafeRawPointer.self))

        let bellFn: GhosttyTerminalBellFn = { _, ud in
            guard let ud else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.handleBell()
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_BELL, unsafeBitCast(bellFn, to: UnsafeRawPointer.self))

        let desktopNotificationFn: GhosttyTerminalDesktopNotificationFn = { _, ud, notificationPtr in
            guard let ud, let notification = notificationPtr?.pointee else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            // Both strings are borrowed and only valid during the callback.
            let title = GhosttySession.decodeGhosttyString(notification.title)
            let body = GhosttySession.decodeGhosttyString(notification.body)
            session.handleDesktopNotification(title: title, body: body)
        }
        ghostty_terminal_set(
            term,
            GHOSTTY_TERMINAL_OPT_DESKTOP_NOTIFICATION,
            unsafeBitCast(desktopNotificationFn, to: UnsafeRawPointer.self)
        )

        let progressReportFn: GhosttyTerminalProgressReportFn = { _, ud, reportPtr in
            guard let ud, let report = reportPtr?.pointee else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.handleProgressReport(report.state, progress: report.progress)
        }
        ghostty_terminal_set(
            term,
            GHOSTTY_TERMINAL_OPT_PROGRESS_REPORT,
            unsafeBitCast(progressReportFn, to: UnsafeRawPointer.self)
        )

        let programStatusFn: GhosttyTerminalProgramStatusFn = { _, ud, reportPtr in
            guard let ud, let report = reportPtr?.pointee else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()

            func decode(_ gs: GhosttyString) -> String {
                guard let ptr = gs.ptr, gs.len > 0 else { return "" }
                return String(bytes: UnsafeBufferPointer(start: ptr, count: gs.len), encoding: .utf8) ?? ""
            }

            let id = decode(report.id)
            let isClear = report.state == GHOSTTY_PROGRAM_STATUS_STATE_CLEAR
            let state = ProgramState(rawValue: Int(report.state.rawValue)) ?? .idle
            let kind = ProgramKind(rawValue: Int(report.kind.rawValue)) ?? .none
            let info = isClear ? nil : ProgramStatusInfo(
                state: state,
                kind: kind,
                progress: Int(report.progress),
                id: id,
                app: decode(report.app),
                title: decode(report.title),
                message: decode(report.message)
            )

            session.runOnMain {
                if isClear {
                    if session.statusTracker.clear(id: id) {
                        session.onProgramStatusChanged?(session.statusTracker.current)
                    }
                    return
                }
                if let info, session.statusTracker.apply(info) {
                    session.onProgramStatusChanged?(session.statusTracker.current)
                }
            }
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_PROGRAM_STATUS, unsafeBitCast(programStatusFn, to: UnsafeRawPointer.self))

        let semanticPromptFn: GhosttyTerminalSemanticPromptFn = { _, ud, eventPtr in
            guard let ud, let event = eventPtr?.pointee else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            let kind = TerminalSemanticPromptKind(rawValue: Int(event.kind.rawValue)) ?? .invalid
            let promptEvent = TerminalSemanticPromptEvent(
                kind: kind,
                promptKind: Int(event.prompt_kind.rawValue),
                hasExitCode: event.has_exit_code,
                exitCode: event.exit_code,
                command: GhosttySession.decodeGhosttyString(event.command),
                error: GhosttySession.decodeGhosttyString(event.error)
            )
            session.handleSemanticPrompt(promptEvent)
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SEMANTIC_PROMPT, unsafeBitCast(semanticPromptFn, to: UnsafeRawPointer.self))

        let colorSchemeFn: GhosttyTerminalColorSchemeFn = { _, ud, outPtr in
            guard let ud, let out = outPtr else { return false }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.lock.lock()
            let scheme = session.currentColorScheme
            session.lock.unlock()
            out.pointee = scheme
            return true
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_COLOR_SCHEME, unsafeBitCast(colorSchemeFn, to: UnsafeRawPointer.self))

        let deviceAttributesFn: GhosttyTerminalDeviceAttributesFn = { _, _, outPtr in
            guard let out = outPtr else { return false }
            // Matches Ghostty's macOS surface: VT220 with ANSI color and
            // clipboard support (the clipboard write callback is installed),
            // VT220 firmware 10, and no custom tertiary unit ID.
            out.pointee.primary.conformance_level = UInt16(GHOSTTY_DA_CONFORMANCE_VT220)
            out.pointee.primary.features.0 = UInt16(GHOSTTY_DA_FEATURE_ANSI_COLOR)
            out.pointee.primary.features.1 = UInt16(GHOSTTY_DA_FEATURE_CLIPBOARD)
            out.pointee.primary.num_features = 2
            out.pointee.secondary.device_type = UInt16(GHOSTTY_DA_DEVICE_TYPE_VT220)
            out.pointee.secondary.firmware_version = 10
            out.pointee.secondary.rom_cartridge = 0
            out.pointee.tertiary.unit_id = 0
            return true
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_DEVICE_ATTRIBUTES, unsafeBitCast(deviceAttributesFn, to: UnsafeRawPointer.self))

        let sizeFn: GhosttyTerminalSizeFn = { _, ud, outPtr in
            guard let ud, let out = outPtr else { return false }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.lock.lock()
            out.pointee.rows = session._rows
            out.pointee.columns = session._cols
            out.pointee.cell_width = session._cellWidthPx
            out.pointee.cell_height = session._cellHeightPx
            session.lock.unlock()
            return true
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_SIZE, unsafeBitCast(sizeFn, to: UnsafeRawPointer.self))

        let enquiryFn: GhosttyTerminalEnquiryFn = { _, ud in
            guard let ud else { return GhosttyString(ptr: nil, len: 0) }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.lock.lock(); defer { session.lock.unlock() }
            guard session.enquiryLength > 0, let ptr = session.enquiryStorage else {
                return GhosttyString(ptr: nil, len: 0)
            }
            return GhosttyString(ptr: ptr, len: session.enquiryLength)
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_ENQUIRY, unsafeBitCast(enquiryFn, to: UnsafeRawPointer.self))

        let xtversionFn: GhosttyTerminalXtversionFn = { _, ud in
            guard let ud else { return GhosttyString(ptr: nil, len: 0) }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.lock.lock(); defer { session.lock.unlock() }
            guard session.xtversionLength > 0, let ptr = session.xtversionStorage else {
                return GhosttyString(ptr: nil, len: 0)
            }
            return GhosttyString(ptr: ptr, len: session.xtversionLength)
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_XTVERSION, unsafeBitCast(xtversionFn, to: UnsafeRawPointer.self))

        let renderHoldFn: GhosttyTerminalRenderHoldFn = { _, ud, held in
            guard let ud else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.handleRenderHold(held)
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_RENDER_HOLD, unsafeBitCast(renderHoldFn, to: UnsafeRawPointer.self))

        let resetFn: GhosttyTerminalResetFn = { _, ud in
            guard let ud else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.handleResetCallback()
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_RESET, unsafeBitCast(resetFn, to: UnsafeRawPointer.self))

        let clipboardReadFn: GhosttyTerminalClipboardReadFn = { _, ud, readPtr in
            guard let ud, let readPtr else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.handleClipboardRead(readPtr)
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_CLIPBOARD_READ, unsafeBitCast(clipboardReadFn, to: UnsafeRawPointer.self))

        let clipboardWriteFn: GhosttyTerminalClipboardWriteFn = { _, ud, writePtr in
            guard let ud, let writePtr else { return }
            let session = Unmanaged<GhosttySession>.fromOpaque(ud).takeUnretainedValue()
            session.handleClipboardWrite(writePtr)
        }
        ghostty_terminal_set(term, GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE, unsafeBitCast(clipboardWriteFn, to: UnsafeRawPointer.self))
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

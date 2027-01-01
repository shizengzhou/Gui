import Foundation
import GuiCoreFFI

/// Swift value copy of one terminal cell from a frame snapshot.
public struct GuiFrameCell: Equatable, Sendable {
    public var x: Int
    public var y: Int
    public var graphemeOffset: UInt32
    public var graphemeLen: UInt32
    public var fgRGB: UInt32
    public var bgRGB: UInt32
    public var underlineRGB: UInt32
    public var styleFlags: UInt32
    public var cellWidth: UInt32
    public var hyperlinkId: UInt32

    public var isBold: Bool { (styleFlags & UInt32(GUI_CELL_BOLD)) != 0 }
    public var isItalic: Bool { (styleFlags & UInt32(GUI_CELL_ITALIC)) != 0 }
    public var underlineStyle: UInt32 { (styleFlags & UInt32(GUI_CELL_UNDERLINE_MASK)) >> UInt32(GUI_CELL_UNDERLINE_SHIFT) }
    public var hasHyperlink: Bool { (styleFlags & UInt32(GUI_CELL_HAS_LINK)) != 0 }
}

/// Retained frame snapshot. Owns an independent reference to the Rust `FrameSnapshot`,
/// so it remains readable after its originating session has been closed and released.
public final class GuiCoreFrame {
    private let handle: UInt64
    private let view: GuiFrameView

    public let images: [GuiImagePlacement]
    public let cols: Int
    public let rows: Int
    public let revision: UInt64
    public let defaultBg: UInt32
    public let defaultFg: UInt32
    public let cursorX: Int
    public let cursorY: Int
    public let cursorStyle: UInt32
    public let cursorFlags: UInt32
    public let cursorColor: UInt32
    public let selectionHash: UInt64
    public let searchTotal: UInt64
    public let searchSelected: UInt64?

    public var cursorVisible: Bool { (cursorFlags & UInt32(GUI_CURSOR_VISIBLE)) != 0 }
    public var cursorInViewport: Bool { (cursorFlags & UInt32(GUI_CURSOR_IN_VIEWPORT)) != 0 }

    init(acquiredHandle: UInt64) throws {
        var v = GuiFrameView()
        let status = gui_frame_view(acquiredHandle, &v)
        if status != 0 {
            gui_frame_release(acquiredHandle)
            throw makeGuiError(status)
        }
        self.handle = acquiredHandle
        self.view = v
        self.cols = Int(v.cols)
        self.rows = Int(v.rows)
        self.revision = v.revision
        self.defaultBg = v.default_bg
        self.defaultFg = v.default_fg
        self.cursorX = Int(v.cursor_x)
        self.cursorY = Int(v.cursor_y)
        self.cursorStyle = v.cursor_style
        self.cursorFlags = v.cursor_flags
        self.cursorColor = v.cursor_color
        self.selectionHash = v.selection_hash
        self.searchTotal = v.search_total
        self.searchSelected = v.search_selected == UInt64.max ? nil : v.search_selected

        if v.image_count > 0, let ptr = v.images {
            self.images = Array(UnsafeBufferPointer(start: ptr, count: v.image_count))
        } else {
            self.images = []
        }
    }

    deinit {
        gui_frame_release(handle)
    }

    /// Raw frame pointers are only valid while this frame is retained. They are
    /// intentionally kept private to the frame owner; callers outside GuiCore
    /// read copies through the accessors below so a pointer can never outlive
    /// the frame it came from.
    var rawView: GuiCoreFFI.GuiFrameView { view }

    public var rowCount: Int { Int(view.row_count) }
    public var cellCount: Int { Int(view.cell_count) }

    /// Copies one row header out of the frame. The returned value owns no
    /// native pointer, so it stays valid after this frame is released.
    public func rowInfo(at index: Int) -> GuiCoreFFI.GuiFrameRow? {
        guard index >= 0, index < Int(view.row_count), let rows = view.row_items else { return nil }
        return rows[index]
    }

    /// Copies one cell out of the frame without exposing its native backing
    /// buffer. Callers must still read text through `text(at:length:)` while
    /// this frame is alive.
    public func cellInfo(at index: Int) -> GuiCoreFFI.GuiFrameCell? {
        guard index >= 0, index < Int(view.cell_count), let cells = view.cell_items else { return nil }
        return cells[index]
    }

    public var rowItems: [GuiCoreFFI.GuiFrameRow] {
        guard view.row_count > 0, let rowsPtr = view.row_items else { return [] }
        return Array(UnsafeBufferPointer(start: rowsPtr, count: Int(view.row_count)))
    }

    public var cellItems: [GuiCoreFFI.GuiFrameCell] {
        guard view.cell_count > 0, let cellsPtr = view.cell_items else { return [] }
        return Array(UnsafeBufferPointer(start: cellsPtr, count: Int(view.cell_count)))
    }

    public var stringBytes: [UInt8] {
        guard view.strings_len > 0, let ptr = view.strings else { return [] }
        return Array(UnsafeBufferPointer(start: ptr, count: Int(view.strings_len)))
    }

    public func text(at offset: UInt32, length: UInt32) -> String {
        let start = Int(offset)
        let len = Int(length)
        guard len > 0, start >= 0, start + len <= view.strings_len, let strings = view.strings else {
            return ""
        }
        return String(decoding: UnsafeBufferPointer(start: strings + start, count: len), as: UTF8.self)
    }

    public var isFullDirty: Bool { view.dirty == 2 }

    public var scrollbar: (total: UInt64, offset: UInt64, len: UInt64) {
        (view.scrollbar_total, view.scrollbar_offset, view.scrollbar_len)
    }

    private func rowSlot(for y: Int) -> Int? {
        guard y >= 0, y < rows else { return nil }
        guard view.row_count > 0, let rowsPtr = view.row_items else { return nil }
        for slot in 0..<min(view.row_count, rows) {
            if rowsPtr[slot].viewport_y == Int32(y) { return slot }
        }
        return y < view.row_count ? y : nil
    }

    public func cell(x: Int, y: Int) -> GuiFrameCell? {
        guard x >= 0, x < cols, let slot = rowSlot(for: y) else { return nil }
        let index = slot * cols + x
        guard index >= 0, index < view.cell_count, let cells = view.cell_items else { return nil }
        let c = cells[index]
        return GuiFrameCell(
            x: x,
            y: y,
            graphemeOffset: c.grapheme_offset,
            graphemeLen: c.grapheme_len,
            fgRGB: c.fg_rgb,
            bgRGB: c.bg_rgb,
            underlineRGB: c.underline_rgb,
            styleFlags: c.style_flags,
            cellWidth: c.cell_width,
            hyperlinkId: c.hyperlink_id
        )
    }

    public func text(of cell: GuiFrameCell) -> String {
        let start = Int(cell.graphemeOffset)
        let length = Int(cell.graphemeLen)
        guard length > 0, start >= 0, start + length <= view.strings_len, let strings = view.strings else {
            return ""
        }
        let slice = UnsafeBufferPointer(start: strings + start, count: length)
        return String(decoding: slice, as: UTF8.self)
    }

    public func cellText(x: Int, y: Int) -> String {
        guard let cell = cell(x: x, y: y) else { return "" }
        return text(of: cell)
    }

    /// Concatenates non-empty cell strings in row order (spacer tails contribute "").
    public func rowText(_ y: Int) -> String {
        guard y >= 0, y < rows else { return "" }
        var out = String()
        out.reserveCapacity(cols)
        for x in 0..<cols {
            if let cell = cell(x: x, y: y), cell.graphemeLen > 0 {
                out.append(text(of: cell))
            }
        }
        return out
    }

    /// All viewport rows joined with newline.
    public func fullText() -> String {
        (0..<rows).map { rowText($0) }.joined(separator: "\n")
    }

    public func text() -> String {
        fullText()
    }
}

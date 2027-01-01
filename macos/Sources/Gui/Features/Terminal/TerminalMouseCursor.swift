import AppKit
import Foundation
import GuiCoreFFI

/// Maps the terminal's OSC 22 mouse shape and host hover overrides to the
/// macOS pointer, following Ghostty's `CursorStyle` mapping.
enum TerminalMouseCursor {
    enum Kind: Equatable {
        case arrow
        case iBeam
        case verticalIBeam
        case pointingHand
        case openHand
        case closedHand
        case crosshair
        case contextMenu
        case notAllowed
        case columnResizeLeft
        case columnResizeRight
        case columnResizeBoth
        case rowResizeUp
        case rowResizeDown
        case rowResizeBoth
        case frameResizeTopLeft
        case frameResizeTopRight
        case frameResizeBottomLeft
        case frameResizeBottomRight
        case frameResizeNESW
        case frameResizeNWSE
        case zoomIn
        case zoomOut
    }

    static func kind(for shape: GhosttyMouseShape) -> Kind? {
        switch shape {
        case GHOSTTY_MOUSE_SHAPE_DEFAULT:
            return .arrow
        case GHOSTTY_MOUSE_SHAPE_TEXT:
            return .iBeam
        case GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT:
            return .verticalIBeam
        case GHOSTTY_MOUSE_SHAPE_POINTER:
            return .pointingHand
        case GHOSTTY_MOUSE_SHAPE_GRAB:
            return .openHand
        case GHOSTTY_MOUSE_SHAPE_GRABBING:
            return .closedHand
        case GHOSTTY_MOUSE_SHAPE_CROSSHAIR:
            return .crosshair
        case GHOSTTY_MOUSE_SHAPE_CONTEXT_MENU:
            return .contextMenu
        case GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED, GHOSTTY_MOUSE_SHAPE_NO_DROP:
            return .notAllowed
        case GHOSTTY_MOUSE_SHAPE_W_RESIZE:
            return .columnResizeLeft
        case GHOSTTY_MOUSE_SHAPE_E_RESIZE:
            return .columnResizeRight
        case GHOSTTY_MOUSE_SHAPE_EW_RESIZE, GHOSTTY_MOUSE_SHAPE_COL_RESIZE:
            return .columnResizeBoth
        case GHOSTTY_MOUSE_SHAPE_N_RESIZE:
            return .rowResizeUp
        case GHOSTTY_MOUSE_SHAPE_S_RESIZE:
            return .rowResizeDown
        case GHOSTTY_MOUSE_SHAPE_NS_RESIZE, GHOSTTY_MOUSE_SHAPE_ROW_RESIZE:
            return .rowResizeBoth
        case GHOSTTY_MOUSE_SHAPE_NW_RESIZE:
            return .frameResizeTopLeft
        case GHOSTTY_MOUSE_SHAPE_NE_RESIZE:
            return .frameResizeTopRight
        case GHOSTTY_MOUSE_SHAPE_SW_RESIZE:
            return .frameResizeBottomLeft
        case GHOSTTY_MOUSE_SHAPE_SE_RESIZE:
            return .frameResizeBottomRight
        case GHOSTTY_MOUSE_SHAPE_NESW_RESIZE:
            return .frameResizeNESW
        case GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE:
            return .frameResizeNWSE
        case GHOSTTY_MOUSE_SHAPE_ZOOM_IN:
            return .zoomIn
        case GHOSTTY_MOUSE_SHAPE_ZOOM_OUT:
            return .zoomOut
        default:
            return nil
        }
    }

    static func resolve(
        shape: GhosttyMouseShape,
        linkHover: Bool,
        draggingSelection: Bool,
        current: Kind
    ) -> Kind {
        if linkHover { return .pointingHand }
        if draggingSelection { return .iBeam }
        if let kind = kind(for: shape) { return kind }
        return current
    }

    static func cursor(for kind: Kind) -> NSCursor {
        switch kind {
        case .arrow:
            return .arrow
        case .iBeam:
            return .iBeam
        case .verticalIBeam:
            return .iBeamCursorForVerticalLayout
        case .pointingHand:
            return .pointingHand
        case .openHand:
            return .openHand
        case .closedHand:
            return .closedHand
        case .crosshair:
            return .crosshair
        case .contextMenu:
            return .contextualMenu
        case .notAllowed:
            return .operationNotAllowed
        case .columnResizeLeft:
            return .columnResize(directions: .left)
        case .columnResizeRight:
            return .columnResize(directions: .right)
        case .columnResizeBoth:
            return .columnResize
        case .rowResizeUp:
            return .rowResize(directions: .up)
        case .rowResizeDown:
            return .rowResize(directions: .down)
        case .rowResizeBoth:
            return .rowResize
        case .frameResizeTopLeft:
            return .frameResize(position: .topLeft, directions: .all)
        case .frameResizeTopRight:
            return .frameResize(position: .topRight, directions: .all)
        case .frameResizeBottomLeft:
            return .frameResize(position: .bottomLeft, directions: .all)
        case .frameResizeBottomRight:
            return .frameResize(position: .bottomRight, directions: .all)
        case .frameResizeNESW:
            return .frameResize(position: .topRight, directions: .all)
        case .frameResizeNWSE:
            return .frameResize(position: .topLeft, directions: .all)
        case .zoomIn:
            return .zoomIn
        case .zoomOut:
            return .zoomOut
        }
    }
}

/// Process-wide pointer visibility for `mouse-hide-while-typing`. Typing hides
/// the system pointer via `NSCursor.setHiddenUntilMouseMoves(true)` (Ghostty's
/// macOS apprt behavior); any mouse use or a new window/tab/split restores it.
@MainActor
final class TerminalMouseVisibility {
    static let shared = TerminalMouseVisibility()
    private let apply: (Bool) -> Void
    private(set) var isHidden = false

    init(apply: @escaping (Bool) -> Void = { hidden in
        NSCursor.setHiddenUntilMouseMoves(hidden)
    }) {
        self.apply = apply
    }

    func hide() {
        guard !isHidden else { return }
        isHidden = true
        apply(true)
    }

    func show() {
        guard isHidden else { return }
        isHidden = false
        apply(false)
    }
}

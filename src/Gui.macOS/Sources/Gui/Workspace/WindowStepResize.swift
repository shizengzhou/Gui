import AppKit
import Foundation

/// `window-step-resize`: resize the window in discrete increments of the
/// focused surface's cell size, following Ghostty's macOS implementation
/// (`BaseTerminalController.cellSizeDidChange`).
enum WindowStepResize {
    /// AppKit's default for `NSWindow.contentResizeIncrements` (1 point).
    static let defaultIncrements = NSSize(width: 1, height: 1)

    /// Converts the renderer's cell size in backing pixels into window points.
    static func cellSizePoints(
        cellWidthPx: CGFloat,
        cellHeightPx: CGFloat,
        scale: CGFloat
    ) -> NSSize? {
        guard scale > 0, cellWidthPx > 0, cellHeightPx > 0 else { return nil }
        return NSSize(width: cellWidthPx / scale, height: cellHeightPx / scale)
    }

    /// The increments to apply, or nil when the value should be ignored:
    /// Ghostty skips zero or negative cell sizes so AppKit does not assert.
    /// Disabling step resize restores AppKit's default increments.
    static func targetIncrements(enabled: Bool, cellSize: NSSize?) -> NSSize? {
        guard enabled else { return defaultIncrements }
        guard let cellSize, cellSize.width > 0, cellSize.height > 0 else { return nil }
        return cellSize
    }

    @MainActor
    static func apply(to window: NSWindow?, enabled: Bool, cellSize: NSSize?) {
        guard let window, let target = targetIncrements(enabled: enabled, cellSize: cellSize) else { return }
        if window.contentResizeIncrements != target {
            window.contentResizeIncrements = target
        }
    }
}

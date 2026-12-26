import CoreGraphics

/// Layout gap shared by the AppKit titlebar and the SwiftUI pane island.
enum WorkspaceMetrics {
    /// Gap between the tab bar and the window top, between the tab bar and the pane
    /// island, and between the pane island and the window edges. Compact mode only
    /// removes it from the panes; the native tab bar keeps it.
    static let inset: CGFloat = 6
}

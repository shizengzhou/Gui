import AppKit
import SwiftUI

@MainActor
public final class QuickTerminalController: NSObject, NSWindowDelegate {
    public static let shared = QuickTerminalController()

    private var panel: NSPanel?
    private var store: WorkspaceStore?
    private var isVisible = false

    private override init() {
        super.init()
    }

    public func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    public func show() {
        let config = GuiConfig.load()
        if panel == nil {
            let quickStore = WorkspaceStore(
                config: config,
                isQuickMode: true,
                notificationPresenter: UserNotificationPresenter.shared
            )
            let hosting = NSHostingView(rootView: WorkspaceView(store: quickStore))
            let p = NSPanel(
                contentRect: targetFrame(for: config),
                styleMask: [.borderless, .nonactivatingPanel, .resizable],
                backing: .buffered,
                defer: false
            )
            p.contentView = hosting
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.delegate = self
            self.store = quickStore
            self.panel = p
        }

        guard let panel else { return }
        let frame = targetFrame(for: config)
        panel.setFrame(frame, display: true)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        store?.focusActivePane()
        isVisible = true
    }

    public func hide() {
        panel?.orderOut(nil)
        isVisible = false
    }

    public func windowDidResignKey(_ notification: Notification) {
        let config = GuiConfig.load()
        if config.quickTerminalAutohide {
            hide()
        }
    }

    private func targetFrame(for config: GuiConfig) -> NSRect {
        let screen = screenUnderMouse() ?? NSScreen.main ?? NSScreen.screens.first!
        let visible = screen.visibleFrame
        let primaryExtent = parseSize(config.quickTerminalSize, axisLength: {
            switch config.quickTerminalPosition {
            case .top, .bottom, .center: return visible.height
            case .left, .right: return visible.width
            }
        }(), fallback: 400)

        switch config.quickTerminalPosition {
        case .top:
            return NSRect(x: visible.minX, y: visible.maxY - primaryExtent, width: visible.width, height: primaryExtent)
        case .bottom:
            return NSRect(x: visible.minX, y: visible.minY, width: visible.width, height: primaryExtent)
        case .left:
            return NSRect(x: visible.minX, y: visible.minY, width: primaryExtent, height: visible.height)
        case .right:
            return NSRect(x: visible.maxX - primaryExtent, y: visible.minY, width: primaryExtent, height: visible.height)
        case .center:
            let w = min(visible.width * 0.72, 920)
            let h = min(primaryExtent, visible.height * 0.72)
            return NSRect(x: visible.midX - w / 2, y: visible.midY - h / 2, width: w, height: h)
        }
    }

    private func screenUnderMouse() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(loc, $0.frame, false) }
    }

    private func parseSize(_ raw: String, axisLength: CGFloat, fallback: CGFloat) -> CGFloat {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasSuffix("%"), let pct = Double(trimmed.dropLast()) {
            return max(180, min(axisLength, axisLength * CGFloat(pct / 100.0)))
        }
        if trimmed.hasSuffix("px"), let px = Double(trimmed.dropLast(2)) {
            return max(180, min(axisLength, CGFloat(px)))
        }
        if let px = Double(trimmed) {
            return max(180, min(axisLength, CGFloat(px)))
        }
        return min(axisLength * 0.45, fallback)
    }
}

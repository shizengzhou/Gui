import AppKit
import SwiftUI

/// Window subclass for the native-tab style: puts a unified-compact toolbar in the
/// titlebar row and relocates AppKit's private NSTabBar into that same row (right of
/// the traffic lights), the way Ghostty's macOS 26+ tabs style does.
final class TerminalTabWindow: NSWindow, NSToolbarDelegate {
    static let toolbarIdentifier = NSToolbar.Identifier("GuiTerminalTitlebar")
    private static let tabBarAccessoryIdentifier = NSUserInterfaceItemIdentifier("_guiTabBar")

    private let titleModel = TitleToolbarModel()
    private lazy var titleHostingView = ClickThroughHostingView(
        rootView: TitleToolbarItem(model: titleModel)
    )
    private var tabBarObserver: NSObjectProtocol?
    private var tabBarConstraints: [NSLayoutConstraint] = []
    private weak var constrainedClipView: NSView?
    private weak var constrainedAccessoryView: NSView?
    private weak var observedTabBarView: NSView?
    private var tabBarShowPending = false

    var displayTitle: String = "" {
        didSet {
            let value = displayTitle
            DispatchQueue.main.async { [weak self] in
                guard let self, self.titleModel.title != value else { return }
                self.titleModel.title = value
            }
        }
    }

    /// True when the window should keep its native tab bar visible even with a single tab.
    var keepsTabBarVisible = true {
        didSet {
            if keepsTabBarVisible {
                titleModel.hasTabBar = true
            }
        }
    }

    func ensureTabBarVisible() {
        guard keepsTabBarVisible else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.keepsTabBarVisible, self.isVisible, !self.tabBarShowPending else { return }
            // Only single-tab windows need forcing; multi-tab groups always show their tab bar.
            guard let group = self.tabGroup, group.windows.count == 1, !group.isTabBarVisible else { return }
            self.tabBarShowPending = true
            self.toggleTabBar(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.tabBarShowPending = false
            }
        }
    }

    private(set) var hasTabBar = false {
        didSet {
            let hasBar = hasTabBar
            updateHasTabBarModel(hasBar)
        }
    }

    override init(
        contentRect: NSRect,
        styleMask style: NSWindow.StyleMask,
        backing backingStoreType: NSWindow.BackingStoreType,
        defer flag: Bool
    ) {
        super.init(
            contentRect: contentRect,
            styleMask: style,
            backing: backingStoreType,
            defer: flag
        )
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        titleModel.hasTabBar = true
        let toolbar = NSToolbar(identifier: Self.toolbarIdentifier)
        toolbar.delegate = self
        toolbar.centeredItemIdentifiers.insert(.guiTitle)
        self.toolbar = toolbar
        toolbarStyle = .unifiedCompact
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        clearTabBarObserver()
    }

    private func updateHasTabBarModel(_ present: Bool) {
        let effective = present || keepsTabBarVisible
        guard titleModel.hasTabBar != effective else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.titleModel.hasTabBar != effective else { return }
            self.titleModel.hasTabBar = effective
        }
    }

    private func clearTabBarObserver() {
        if let tabBarObserver {
            NotificationCenter.default.removeObserver(tabBarObserver)
            self.tabBarObserver = nil
        }
    }

    override func becomeMain() {
        super.becomeMain()
        DispatchQueue.main.async { [weak self] in
            self?.titleModel.isMainWindow = true
        }
        setupTabBar()
        ensureTabBarVisible()
    }

    override func resignMain() {
        super.resignMain()
        DispatchQueue.main.async { [weak self] in
            self?.titleModel.isMainWindow = false
        }
    }

    // MARK: - Titlebar accessory hook (native tab bar)

    override func addTitlebarAccessoryViewController(_ childViewController: NSTitlebarAccessoryViewController) {
        guard isTabBarAccessory(childViewController) else {
            super.addTitlebarAccessoryViewController(childViewController)
            return
        }

        clearTabBarObserver()
        childViewController.identifier = Self.tabBarAccessoryIdentifier
        childViewController.layoutAttribute = .right
        super.addTitlebarAccessoryViewController(childViewController)

        // Apply right away when AppKit has already built the views; the async pass
        // catches the cases where the tab bar is attached a tick after the accessory.
        setupTabBar()
        DispatchQueue.main.async { [weak self] in
            self?.setupTabBar()
        }
    }

    override func removeTitlebarAccessoryViewController(at index: Int) {
        if titlebarAccessoryViewControllers.indices.contains(index),
           isTabBarAccessory(titlebarAccessoryViewControllers[index]) {
            clearTabBarObserver()
            NSLayoutConstraint.deactivate(tabBarConstraints)
            tabBarConstraints = []
            constrainedClipView = nil
            constrainedAccessoryView = nil
            observedTabBarView = nil
            if hasTabBar {
                hasTabBar = false
            }
            super.removeTitlebarAccessoryViewController(at: index)
            return
        }
        super.removeTitlebarAccessoryViewController(at: index)
    }

    private func isTabBarAccessory(_ controller: NSTitlebarAccessoryViewController) -> Bool {
        if controller.identifier == Self.tabBarAccessoryIdentifier {
            return true
        }
        if controller.identifier == nil {
            if controller.view.containsView(className: "NSTabBar") {
                return true
            }
            if controller.layoutAttribute == .bottom,
               controller.view.classNameString == "NSView",
               controller.view.subviews.isEmpty {
                return true
            }
        }
        return false
    }

    // MARK: - Tab bar relocation

    private var titlebarView: NSView? {
        guard let themeFrame = contentView?.windowRootView else { return nil }
        guard themeFrame.responds(to: Selector(("titlebarView"))) else { return nil }
        return themeFrame.value(forKey: "titlebarView") as? NSView
    }

    private var tabBarView: NSView? {
        titlebarView?.firstDescendantView(className: "NSTabBar")
    }

    private var titlebarContainer: NSView? {
        if !styleMask.contains(.fullScreen) {
            return contentView?.firstViewFromWindowRoot(className: "NSTitlebarContainerView")
        }
        for window in NSApplication.shared.windows
        where window.classNameString == "NSToolbarFullScreenWindow" && window.parent === self {
            return window.contentView?.firstViewFromWindowRoot(className: "NSTitlebarContainerView")
        }
        return nil
    }

    /// Moves AppKit's NSTabBar from its own accessory row up into the toolbar row.
    /// Safe to call repeatedly: constraints are only rebuilt when the accessory views
    /// change or AppKit drops them, so ordinary tab resizes do not re-layout the bar.
    func setupTabBar() {
        guard let titlebarView, let tabBarView else { return }

        if !hasTabBar {
            hasTabBar = true
        }

        // macOS 26: NSTitlebarAccessoryClipView
        // macOS 27: NSTitlebarAccessoryContainerView
        guard let clipView = tabBarView.firstSuperviewView(className: "NSTitlebarAccessoryClipView")
            ?? tabBarView.firstSuperviewView(className: "NSTitlebarAccessoryContainerView"),
            let accessoryView = clipView.subviews.first,
            let toolbarView = titlebarView.firstDescendantView(className: "NSToolbarView"),
            let titlebarContainer = clipView.firstSuperviewView(className: "NSTitlebarContainerView")
        else { return }

        let sameViews = clipView === constrainedClipView && accessoryView === constrainedAccessoryView
        let constraintsValid = !tabBarConstraints.isEmpty && tabBarConstraints.allSatisfy(\.isActive)

        if !sameViews || !constraintsValid {
            clipView.translatesAutoresizingMaskIntoConstraints = false
            accessoryView.translatesAutoresizingMaskIntoConstraints = false

            NSLayoutConstraint.deactivate(tabBarConstraints)
            let inset = WorkspaceMetrics.inset
            let constraints = [
                clipView.leftAnchor.constraint(equalTo: toolbarView.leftAnchor, constant: 70),
                clipView.rightAnchor.constraint(equalTo: toolbarView.rightAnchor),
                clipView.topAnchor.constraint(equalTo: titlebarContainer.topAnchor, constant: inset),
                clipView.bottomAnchor.constraint(equalTo: titlebarContainer.bottomAnchor, constant: -inset),
                accessoryView.leftAnchor.constraint(equalTo: clipView.leftAnchor),
                accessoryView.rightAnchor.constraint(equalTo: clipView.rightAnchor),
                accessoryView.topAnchor.constraint(equalTo: clipView.topAnchor),
                accessoryView.heightAnchor.constraint(equalTo: clipView.heightAnchor),
            ]
            NSLayoutConstraint.activate(constraints)
            tabBarConstraints = constraints
            constrainedClipView = clipView
            constrainedAccessoryView = accessoryView

            clipView.needsLayout = true
            accessoryView.needsLayout = true

            if #available(macOS 27.0, *) {
                DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(50)) { [weak self] in
                    self?.reduceTabBarBackgroundGoldenGate()
                }
            }
        }

        titlebarContainer.layoutSubtreeIfNeeded()
        syncTabBarFrame(tabBarView, accessoryView: accessoryView)

        if tabBarObserver == nil || observedTabBarView !== tabBarView {
            clearTabBarObserver()
            observedTabBarView = tabBarView
            tabBarView.postsFrameChangedNotifications = true
            tabBarObserver = NotificationCenter.default.addObserver(
                forName: NSView.frameDidChangeNotification,
                object: tabBarView,
                queue: .main
            ) { [weak self] _ in
                guard let self else { return }
                let lost = self.tabBarConstraints.isEmpty
                    || self.tabBarConstraints.contains { !$0.isActive }
                    || self.constrainedClipView?.superview == nil
                    || self.constrainedAccessoryView?.superview == nil
                if lost {
                    self.clearTabBarObserver()
                    DispatchQueue.main.async {
                        self.setupTabBar()
                    }
                    return
                }
                if let tabBarView = self.observedTabBarView,
                   let accessoryView = self.constrainedAccessoryView {
                    self.syncTabBarFrame(tabBarView, accessoryView: accessoryView)
                }
            }
        }
    }

    /// Stretches AppKit's NSTabBar to fill the accessory row. It has to stay frame-driven:
    /// constraining it with Auto Layout switches a single tab from the centered full-width
    /// pill to a fixed-width chip on a bare track.
    private func syncTabBarFrame(_ tabBarView: NSView, accessoryView: NSView) {
        guard tabBarView.translatesAutoresizingMaskIntoConstraints else { return }
        let target = accessoryView.bounds
        guard target.width > 0, target.height > 0 else { return }
        if tabBarView.autoresizingMask != [.width, .height] {
            tabBarView.autoresizingMask = [.width, .height]
        }
        if tabBarView.frame != target {
            tabBarView.frame = target
        }
    }

    @available(macOS 27.0, *)
    private func reduceTabBarBackgroundGoldenGate() {
        titlebarContainer?
            .firstDescendantView(className: "NSSubduedGlassEffectView")?
            .subviews.first?.alphaValue = 0.5
    }

    // MARK: - NSToolbarDelegate

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.guiTitle, .flexibleSpace, .space]
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, .guiTitle, .flexibleSpace]
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        switch itemIdentifier {
        case .guiTitle:
            let item = NSToolbarItem(itemIdentifier: .guiTitle)
            item.view = titleHostingView
            item.view?.setContentCompressionResistancePriority(.required, for: .horizontal)
            item.visibilityPriority = .user
            item.isEnabled = false
            item.isBordered = false
            return item
        default:
            return NSToolbarItem(itemIdentifier: itemIdentifier)
        }
    }
}

extension NSToolbarItem.Identifier {
    static let guiTitle = NSToolbarItem.Identifier("GuiTitle")
}

private final class TitleToolbarModel: ObservableObject {
    @Published var title: String = ""
    @Published var hasTabBar: Bool = false
    @Published var isMainWindow: Bool = true
}

private struct TitleToolbarItem: View {
    @ObservedObject var model: TitleToolbarModel

    var body: some View {
        if model.hasTabBar {
            // A zero-sized view makes NSToolbar drop the item on Tahoe; 1x1 keeps it.
            Color.clear.frame(width: 1, height: 1)
        } else {
            Text(model.title.isEmpty ? " " : model.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(model.isMainWindow ? .primary : .secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .greatestFiniteMagnitude, alignment: .center)
        }
    }
}

private final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

// MARK: - View hierarchy helpers

private extension NSWindow {
    var classNameString: String {
        String(describing: type(of: self))
    }
}

private extension NSView {
    var classNameString: String {
        String(describing: type(of: self))
    }

    var windowRootView: NSView {
        var root = self
        while let superview = root.superview {
            root = superview
        }
        return root
    }

    func containsView(className name: String) -> Bool {
        if classNameString == name { return true }
        return subviews.contains { $0.containsView(className: name) }
    }

    func firstSuperviewView(className name: String) -> NSView? {
        var current = superview
        while let view = current {
            if view.classNameString == name { return view }
            current = view.superview
        }
        return nil
    }

    func firstDescendantView(className name: String) -> NSView? {
        for subview in subviews {
            if subview.classNameString == name { return subview }
            if let found = subview.firstDescendantView(className: name) { return found }
        }
        return nil
    }

    func firstViewFromWindowRoot(className name: String) -> NSView? {
        let root = windowRootView
        if root.classNameString == name { return root }
        return root.firstDescendantView(className: name)
    }
}

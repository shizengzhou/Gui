import AppKit
import SwiftUI

/// The SwiftUI content of one window. Normal terminal windows host one tab each
/// (native macOS window tabs are managed by `TerminalWindowManager`); the quick
/// terminal hosts its single active tab the same way.
public struct WorkspaceView: View {
    @Bindable public var store: WorkspaceStore
    public var tab: TabModel?

    public init(store: WorkspaceStore, tab: TabModel? = nil) {
        self.store = store
        self.tab = tab
    }

    public var body: some View {
        if let resolved = tab ?? store.activeTab {
            content(tab: resolved)
        }
    }

    @ViewBuilder
    private func content(tab: TabModel) -> some View {
        let tokens = store.tokens
        let s = store.strings
        let compact = store.effectiveCompact

        ZStack {
            windowBackdrop(tokens: tokens)

            paneContentIsland(tab: tab, compact: compact)

            if tab.paletteVisible {
                CommandPaletteView(store: store, tab: tab)
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                    .zIndex(20)
            }

            WindowChromeConfigurator(
                title: store.windowTitle(for: tab),
                background: tokens.contentBg().withAlpha(store.config.windowBackgroundOpacity),
                isLight: tokens.windowLight,
                isQuickMode: store.isQuickMode
            )
            .frame(width: 0, height: 0)
        }
        .animation(.easeOut(duration: 0.14), value: tab.paletteVisible)
        .sheet(isPresented: Binding(
            get: { tab.renaming },
            set: { if !$0 { store.cancelRenameTab(for: tab) } }
        )) {
            RenameTabSheet(store: store, tab: tab)
        }
        .alert(
            s.zh ? "粘贴多行文本" : "Paste Multi-line Text",
            isPresented: Binding(
                get: { tab.pendingPasteText != nil },
                set: { if !$0 { store.cancelPendingPaste(for: tab) } }
            )
        ) {
            Button(s.cancel, role: .cancel) { store.cancelPendingPaste(for: tab) }
            Button(s.paste) { store.confirmPendingPaste(for: tab) }
        } message: {
            let preview = (tab.pendingPasteText ?? "").prefix(240)
            Text(s.zh ? "剪贴板包含换行符，确认要发送到终端吗？\n\n\(preview)" : "The clipboard contains newlines that may run commands immediately.\n\n\(preview)")
        }
        .preferredColorScheme(tokens.windowLight ? .light : .dark)
    }

    @ViewBuilder
    private func windowBackdrop(tokens: ThemeTokens) -> some View {
        let opacity = store.config.windowBackgroundOpacity
        if opacity < 0.999 {
            ZStack {
                MacVisualEffectView(
                    material: .underWindowBackground,
                    blendingMode: .behindWindow
                )
                tokens.contentBg().withAlpha(opacity)
            }
            .ignoresSafeArea()
        } else {
            tokens.contentBg().swiftUIColor
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func paneContentIsland(tab: TabModel, compact: Bool) -> some View {
        let inset: CGFloat = compact ? 0 : WorkspaceMetrics.inset

        Group {
            if tab.zoomed, let focused = tab.focusedPane {
                TerminalPaneView(store: store, tab: tab, pane: focused)
            } else {
                SplitContainerView(
                    store: store,
                    tab: tab,
                    node: tab.root,
                    layoutRevision: tab.layoutRevision
                )
            }
        }
        .padding(.leading, inset)
        .padding(.trailing, inset)
        .padding(.bottom, inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct RenameTabSheet: View {
    @Bindable var store: WorkspaceStore
    @Bindable var tab: TabModel
    @FocusState private var focused: Bool

    var body: some View {
        let s = store.strings
        VStack(alignment: .leading, spacing: 14) {
            Text(s.renameTab)
                .font(.headline)
            Text(s.renameTabPrompt)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TextField("", text: $tab.renameDraft)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit { store.commitRenameTab(for: tab) }
            HStack {
                Spacer()
                Button(s.cancel) { store.cancelRenameTab(for: tab) }
                    .keyboardShortcut(.cancelAction)
                Button(s.confirm) { store.commitRenameTab(for: tab) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 340)
        .onAppear { focused = true }
    }
}

public struct MacVisualEffectView: NSViewRepresentable {
    public let material: NSVisualEffectView.Material
    public let blendingMode: NSVisualEffectView.BlendingMode

    public init(material: NSVisualEffectView.Material, blendingMode: NSVisualEffectView.BlendingMode) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blendingMode
        v.state = .active
        return v
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

private struct WindowChromeConfigurator: NSViewRepresentable {
    let title: String
    let background: Color
    let isLight: Bool
    let isQuickMode: Bool

    func makeNSView(context: Context) -> TerminalWindowChromeView {
        TerminalWindowChromeView()
    }

    func updateNSView(_ view: TerminalWindowChromeView, context: Context) {
        view.title = title
        view.background = NSColor(background)
        view.isLight = isLight
        view.isQuickMode = isQuickMode
        view.applyChrome()
    }
}

@MainActor
final class TerminalWindowChromeView: NSView {
    static let tabbingIdentifier = TerminalWindowManager.tabbingIdentifier

    var title = "Gui"
    var background = NSColor.windowBackgroundColor
    var isLight = true
    var isQuickMode = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyChrome()
    }

    func applyChrome() {
        guard let window else { return }
        if !isQuickMode {
            if window.title != title {
                window.title = title
            }
            (window as? TerminalTabWindow)?.displayTitle = title
            if window.tabbingIdentifier != Self.tabbingIdentifier {
                window.tabbingIdentifier = Self.tabbingIdentifier
            }
            if window.titleVisibility != .hidden {
                window.titleVisibility = .hidden
            }
            if !window.titlebarAppearsTransparent {
                window.titlebarAppearsTransparent = true
            }
            if window.titlebarSeparatorStyle != .none {
                window.titlebarSeparatorStyle = .none
            }
        }
        let opaque = isQuickMode ? false : background.alphaComponent >= 0.999
        if window.isOpaque != opaque {
            window.isOpaque = opaque
        }
        if window.backgroundColor != background {
            window.backgroundColor = background
        }
        let appearance = NSAppearance(named: isLight ? .aqua : .darkAqua)
        if window.appearance?.name != appearance?.name {
            window.appearance = appearance
        }
    }
}

import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct TerminalPaneView: View {
    @Bindable public var store: WorkspaceStore
    public let tab: TabModel
    @Bindable public var pane: TerminalPaneModel

    @State private var hovered = false
    @State private var topBandHovered = false

    public var body: some View {
        let tokens = store.tokens
        let s = store.strings
        let config = store.config
        let compact = store.effectiveCompact
        let cornerRadius: CGFloat = compact ? 0 : 10
        let isFocused = tab.focusedPaneId == pane.id
        let hasMultiplePanes = tab.paneCount > 1
        let canDrag = !tab.zoomed && (config.dragHandle == "always" || (config.dragHandle == "auto" && hasMultiplePanes))
        let showHeader = config.paneHeader == .show && !store.isQuickMode

        GeometryReader { geo in
            ZStack {
                VStack(spacing: 0) {
                    if showHeader {
                        paneHeader(
                            tokens: tokens,
                            strings: s,
                            isFocused: isFocused,
                            hasMultiplePanes: hasMultiplePanes,
                            canDrag: canDrag
                        )
                        .background(tokens.termSurfaceBg().withAlpha(config.backgroundOpacity))
                    }

                    ZStack {
                        TerminalCanvasView(
                            pane: pane,
                            config: config,
                            tokens: tokens,
                            isFocused: isFocused,
                            onFocus: { store.focusPane(pane.id, in: tab) },
                            onAction: { actionId in
                                store.focusPane(pane.id, in: tab)
                                store.performAction(actionId)
                            },
                            canPerformAction: { actionId in
                                store.canPerformAction(actionId, pane: pane)
                            },
                            onAllPanesAction: { actionId in
                                store.performActionOnAllPanes(actionId)
                            },
                            writeAllPanes: { data in
                                store.writeToAllPanes(data)
                            }
                        )

                        // OSC 9;4 progress bar, overlaid at the top of the
                        // terminal surface and never hit-testable.
                        if let report = pane.progressReport, report.state != .remove {
                            VStack(spacing: 0) {
                                TerminalProgressBar(report: report, tokens: tokens)
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                        }

                        // Unfocused split dimming
                        if hasMultiplePanes && !isFocused && !tab.zoomed && config.unfocusedSplitOpacity < 0.999 {
                            tokens.termSurfaceBg().swiftUIColor
                                .opacity(max(0, min(0.85, 1.0 - config.unfocusedSplitOpacity)))
                                .allowsHitTesting(false)
                        }

                        // Hidden pane-header 3-dot top grab handle
                        if !showHeader && canDrag {
                            VStack {
                                ThreeDotGrabHandle(tokens: tokens, visible: topBandHovered)
                                    .padding(.top, 4)
                                    .onDrag {
                                        tab.draggingPaneId = pane.id
                                        return NSItemProvider(object: pane.id.uuidString as NSString)
                                    }
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        }

                        // In-pane Search bar overlay
                        if pane.searchActive {
                            VStack {
                                HStack {
                                    Spacer()
                                    PaneSearchBar(
                                        pane: pane,
                                        tokens: tokens,
                                        strings: s
                                    )
                                    .padding(.top, 8)
                                    .padding(.trailing, 10)
                                }
                                Spacer()
                            }
                        }

                        // Link hover preview pill
                        if let url = pane.hoveredLinkURL, !url.isEmpty,
                           pane.shouldShowLinkPreview(config: config) {
                            VStack {
                                Spacer()
                                HStack {
                                    Text(url)
                                        .font(.system(size: ThemeTokens.fontSmall, design: .monospaced))
                                        .foregroundStyle(tokens.textStrong().swiftUIColor)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .glassEffect(.regular, in: .capsule)
                                        .padding(8)
                                    Spacer()
                                }
                            }
                            .allowsHitTesting(false)
                        }
                    }
                }

                // Split drag-and-drop highlight overlay
                if tab.dropTargetPaneId == pane.id, let zone = tab.dropZone, tab.draggingPaneId != pane.id {
                    DropZoneOverlay(zone: zone, size: geo.size, tokens: tokens)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        borderColor(
                            tokens: tokens,
                            isFocused: isFocused,
                            hasMultiplePanes: hasMultiplePanes,
                            compact: compact,
                            showBellBorder: config.bellFeatures.border
                        ),
                        lineWidth: 1
                    )
            )
            .onHover { inside in
                hovered = inside
                if !inside { topBandHovered = false }
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    let bandHeight = max(16.0, geo.size.height * 0.2)
                    topBandHovered = location.y <= bandHeight
                case .ended:
                    topBandHovered = false
                }
            }
            .onDrop(
                of: [UTType.text],
                delegate: PaneSplitDropDelegate(
                    store: store,
                    tab: tab,
                    targetPaneId: pane.id,
                    paneSize: geo.size
                )
            )
        }
    }

    private func borderColor(
        tokens: ThemeTokens,
        isFocused: Bool,
        hasMultiplePanes: Bool,
        compact: Bool,
        showBellBorder: Bool
    ) -> Color {
        if showBellBorder && pane.bellActive {
            return tokens.danger().swiftUIColor
        }
        if compact {
            return .clear
        }
        if isFocused && hasMultiplePanes {
            return tokens.accentStroke().swiftUIColor
        }
        return hovered ? tokens.paneStrokeHover().swiftUIColor : tokens.paneStroke().swiftUIColor
    }

    private func paneHeader(
        tokens: ThemeTokens,
        strings s: Strings,
        isFocused: Bool,
        hasMultiplePanes: Bool,
        canDrag: Bool
    ) -> some View {
        HStack(spacing: 6) {
            // Grab area: monochrome >_ glyph + status dot + "zsh ~" title (Rex style)
            HStack(spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: "terminal")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(isFocused ? tokens.paneIconStrong().swiftUIColor : tokens.paneIconFaint().swiftUIColor)
                        .frame(width: 15, height: 15)
                    if let status = pane.programStatus, status.isVisibleBadge {
                        Circle()
                            .fill(tokens.programStatusColor(status.state).swiftUIColor)
                            .frame(width: 6, height: 6)
                            .overlay(Circle().stroke(tokens.termSurfaceBg().swiftUIColor, lineWidth: 1))
                            .offset(x: 2, y: 2)
                    }
                }

                Text(pane.headerTitle)
                    .font(.system(size: ThemeTokens.fontBody, weight: isFocused ? .medium : .regular))
                    .foregroundStyle(isFocused ? tokens.textStrong().swiftUIColor : tokens.textBody().swiftUIColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .contentShape(Rectangle())
            .onTapGesture { store.focusPane(pane.id, in: tab) }
            .modifier(ConditionalPaneDragModifier(enabled: canDrag, paneId: pane.id, tab: tab))

            // OSC 7501 Program Status Badge
            if let status = pane.programStatus, status.isVisibleBadge {
                let statusColor = tokens.programStatusColor(status.state).swiftUIColor
                HStack(spacing: 4) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 5, height: 5)
                    Text(status.summaryText)
                        .font(.system(size: ThemeTokens.fontCaption, weight: .medium))
                        .foregroundStyle(statusColor)
                        .lineLimit(1)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(statusColor.opacity(0.14), in: Capsule())
            }

            if pane.isReadOnly {
                Text(s.readOnlyStatus)
                    .font(.system(size: ThemeTokens.fontCaption, weight: .medium))
                    .foregroundStyle(tokens.warning().swiftUIColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(tokens.warning().swiftUIColor.opacity(0.14), in: Capsule())
            }

            Spacer(minLength: 4)

            // Always-visible Rex-style 4-icon pane action group
            HStack(spacing: 4) {
                PaneHeaderButton(systemName: "rectangle.split.2x1", tooltip: s.splitRight, tokens: tokens) {
                    store.splitPane(pane.id, in: tab, direction: .right)
                }
                PaneHeaderButton(systemName: "rectangle.split.1x2", tooltip: s.splitDown, tokens: tokens) {
                    store.splitPane(pane.id, in: tab, direction: .down)
                }
                PaneHeaderButton(
                    systemName: tab.zoomed ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                    tooltip: tab.zoomed ? s.unzoomPane : s.zoomPane,
                    tokens: tokens,
                    disabled: !hasMultiplePanes
                ) {
                    store.focusPane(pane.id, in: tab)
                    store.toggleZoom()
                }
                PaneHeaderButton(systemName: "xmark", tooltip: s.closePane, tokens: tokens) {
                    store.closePane(pane.id, in: tab)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(tokens.paneStroke().swiftUIColor)
                .frame(height: 1)
        }
    }

}

private struct ConditionalPaneDragModifier: ViewModifier {
    let enabled: Bool
    let paneId: UUID
    let tab: TabModel

    func body(content: Content) -> some View {
        if enabled {
            content
                .onHover { inside in
                    if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
                }
                .onDrag {
                    tab.draggingPaneId = paneId
                    return NSItemProvider(object: paneId.uuidString as NSString)
                }
        } else {
            content
        }
    }
}

private struct ThreeDotGrabHandle: View {
    let tokens: ThemeTokens
    let visible: Bool

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(tokens.textFaint().swiftUIColor)
                    .frame(width: 3, height: 3)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .opacity(visible ? 0.85 : 0.0)
        .animation(.easeInOut(duration: 0.12), value: visible)
    }
}

private struct PaneHeaderButton: View {
    let systemName: String
    let tooltip: String
    let tokens: ThemeTokens
    var disabled: Bool = false
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundStyle(
                    disabled
                        ? tokens.paneIconFaint().swiftUIColor.opacity(0.4)
                        : (hovered ? tokens.paneIconStrong().swiftUIColor : tokens.paneIconFaint().swiftUIColor)
                )
                .frame(width: 24, height: 24)
                .background(
                    hovered && !disabled ? tokens.chipHover().swiftUIColor : .clear,
                    in: RoundedRectangle(cornerRadius: ThemeTokens.radiusControl)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(tooltip)
        .onHover { hovered = $0 }
    }
}

private struct PaneSearchBar: View {
    @Bindable var pane: TerminalPaneModel
    let tokens: ThemeTokens
    let strings: Strings

    @FocusState private var fieldFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(tokens.textFaint().swiftUIColor)

            TextField(strings.findPlaceholder, text: Binding(
                get: { pane.searchQuery },
                set: { pane.updateSearch($0) }
            ))
            .textFieldStyle(.plain)
            .font(.system(size: ThemeTokens.fontBody))
            .foregroundStyle(tokens.textStrong().swiftUIColor)
            .frame(width: 170)
            .focused($fieldFocused)
            .onSubmit { pane.nextSearchMatch() }
            .onKeyPress(.escape) {
                pane.closeSearch()
                return .handled
            }

            if !pane.searchQuery.isEmpty {
                let countText: String = {
                    if pane.searchTotalMatches == 0 { return "0/0" }
                    let cur = (pane.searchSelectedIndex ?? 0) + 1
                    return "\(cur)/\(pane.searchTotalMatches)"
                }()
                Text(countText)
                    .font(.system(size: ThemeTokens.fontSmall, design: .monospaced))
                    .foregroundStyle(tokens.textFaint().swiftUIColor)
                    .frame(minWidth: 34, alignment: .trailing)
            }

            PaneHeaderButton(systemName: "chevron.up", tooltip: "Previous", tokens: tokens) {
                pane.previousSearchMatch()
            }
            PaneHeaderButton(systemName: "chevron.down", tooltip: "Next", tokens: tokens) {
                pane.nextSearchMatch()
            }
            PaneHeaderButton(systemName: "xmark", tooltip: "Close", tokens: tokens) {
                pane.closeSearch()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .glassEffect(.regular, in: .capsule)
        .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
        .onAppear {
            fieldFocused = true
        }
    }
}

private struct DropZoneOverlay: View {
    let zone: DropZone
    let size: CGSize
    let tokens: ThemeTokens

    var body: some View {
        let rect: CGRect = {
            switch zone {
            case .left: return CGRect(x: 0, y: 0, width: size.width * 0.5, height: size.height)
            case .right: return CGRect(x: size.width * 0.5, y: 0, width: size.width * 0.5, height: size.height)
            case .top: return CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.5)
            case .bottom: return CGRect(x: 0, y: size.height * 0.5, width: size.width, height: size.height * 0.5)
            }
        }()
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: ThemeTokens.radiusCard)
                .fill(tokens.accentSoft().swiftUIColor.opacity(1.6))
                .overlay(
                    RoundedRectangle(cornerRadius: ThemeTokens.radiusCard)
                        .stroke(tokens.accent().swiftUIColor, lineWidth: 2)
                )
                .frame(width: max(0, rect.width - 8), height: max(0, rect.height - 8))
                .offset(x: rect.minX + 4, y: rect.minY + 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@MainActor
private struct PaneSplitDropDelegate: DropDelegate {
    let store: WorkspaceStore
    let tab: TabModel
    let targetPaneId: UUID
    let paneSize: CGSize

    func dropEntered(info: DropInfo) {
        updateZone(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        updateZone(info: info)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if tab.dropTargetPaneId == targetPaneId {
            tab.dropTargetPaneId = nil
            tab.dropZone = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        guard let sourceId = tab.draggingPaneId, sourceId != targetPaneId else {
            tab.draggingPaneId = nil
            tab.dropTargetPaneId = nil
            tab.dropZone = nil
            return false
        }
        let zone = DropZone.from(point: info.location, in: paneSize)
        store.movePane(sourceId, onto: targetPaneId, zone: zone, in: tab)
        return true
    }

    private func updateZone(info: DropInfo) {
        guard tab.draggingPaneId != nil, tab.draggingPaneId != targetPaneId else { return }
        tab.dropTargetPaneId = targetPaneId
        tab.dropZone = DropZone.from(point: info.location, in: paneSize)
    }
}

import AppKit
import SwiftUI

public struct SplitContainerView: View {
    @Bindable public var store: WorkspaceStore
    public let tab: TabModel
    public let node: SplitNode
    public let layoutRevision: UInt64

    public var body: some View {
        if let paneId = node.paneId, let pane = tab.panes[paneId] {
            TerminalPaneView(
                store: store,
                tab: tab,
                pane: pane
            )
        } else if let first = node.first, let second = node.second {
            SplitPairView(
                store: store,
                tab: tab,
                node: node,
                first: first,
                second: second,
                layoutRevision: layoutRevision
            )
        }
    }
}

private struct SplitPairView: View {
    @Bindable var store: WorkspaceStore
    let tab: TabModel
    let node: SplitNode
    let first: SplitNode
    let second: SplitNode
    let layoutRevision: UInt64

    @State private var ratio: Double = 0.5
    @State private var dragStartRatio: Double? = nil
    @State private var dividerHovered = false

    var body: some View {
        let compact = store.effectiveCompact
        let gap: CGFloat = compact ? 1 : 6
        let tokens = store.tokens

        GeometryReader { geo in
            let total = node.vertical ? geo.size.height : geo.size.width
            let usable = max(1, total - gap)
            let minSide: CGFloat = 40
            let rawFirst = usable * CGFloat(ratio)
            let clampedFirst = min(max(minSide, rawFirst), max(minSide, usable - minSide))
            let secondSize = max(1, usable - clampedFirst)

            if node.vertical {
                VStack(spacing: 0) {
                    SplitContainerView(store: store, tab: tab, node: first, layoutRevision: layoutRevision)
                        .frame(height: clampedFirst)

                    dividerStrip(
                        vertical: true,
                        gap: gap,
                        compact: compact,
                        usable: usable,
                        tokens: tokens
                    )

                    SplitContainerView(store: store, tab: tab, node: second, layoutRevision: layoutRevision)
                        .frame(height: secondSize)
                }
            } else {
                HStack(spacing: 0) {
                    SplitContainerView(store: store, tab: tab, node: first, layoutRevision: layoutRevision)
                        .frame(width: clampedFirst)

                    dividerStrip(
                        vertical: false,
                        gap: gap,
                        compact: compact,
                        usable: usable,
                        tokens: tokens
                    )

                    SplitContainerView(store: store, tab: tab, node: second, layoutRevision: layoutRevision)
                        .frame(width: secondSize)
                }
            }
        }
        .onAppear {
            ratio = node.ratio
        }
        .onChange(of: layoutRevision) { _, _ in
            ratio = node.ratio
        }
    }

    private func dividerStrip(
        vertical: Bool,
        gap: CGFloat,
        compact: Bool,
        usable: CGFloat,
        tokens: ThemeTokens
    ) -> some View {
        ZStack {
            if compact {
                Rectangle()
                    .fill(dividerHovered ? tokens.accent().swiftUIColor : tokens.paneStroke().swiftUIColor)
            } else if dividerHovered {
                RoundedRectangle(cornerRadius: 2)
                    .fill(tokens.accent().swiftUIColor.opacity(0.65))
                    .frame(width: vertical ? 44 : 2, height: vertical ? 2 : 44)
            }
        }
        .frame(width: vertical ? nil : gap, height: vertical ? gap : nil)
        .frame(maxWidth: vertical ? .infinity : gap, maxHeight: vertical ? gap : .infinity)
        .contentShape(Rectangle().inset(by: -3))
        .onHover { inside in
            dividerHovered = inside
            if inside {
                (vertical ? NSCursor.resizeUpDown : NSCursor.resizeLeftRight).push()
            } else {
                NSCursor.pop()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { value in
                    if dragStartRatio == nil {
                        dragStartRatio = ratio
                    }
                    let base = dragStartRatio ?? ratio
                    let delta = vertical ? value.translation.height : value.translation.width
                    let next = min(0.95, max(0.05, base + Double(delta / max(1, usable))))
                    ratio = next
                    node.ratio = next
                }
                .onEnded { _ in
                    dragStartRatio = nil
                }
        )
    }
}

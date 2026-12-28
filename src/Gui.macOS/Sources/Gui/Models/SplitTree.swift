import CoreGraphics
import Foundation

public enum SplitDirection: Sendable {
    case right
    case down
    case left
    case up

    public var isVertical: Bool {
        self == .down || self == .up
    }

    public var newPaneFirst: Bool {
        self == .left || self == .up
    }
}

public enum DropZone: Equatable, Sendable {
    case left
    case right
    case top
    case bottom

    public var splitDirection: SplitDirection {
        switch self {
        case .left: return .left
        case .right: return .right
        case .top: return .up
        case .bottom: return .down
        }
    }

    public static func from(point: CGPoint, in size: CGSize) -> DropZone {
        let nx = (point.x / max(1, size.width)) - 0.5
        let ny = (point.y / max(1, size.height)) - 0.5
        if abs(nx) >= abs(ny) {
            return nx < 0 ? .left : .right
        } else {
            return ny < 0 ? .top : .bottom
        }
    }
}

public final class SplitNode: Identifiable {
    public let id: UUID
    public var paneId: UUID?
    public var vertical: Bool // true: stacked top/bottom; false: side-by-side left/right
    public var ratio: Double
    public var first: SplitNode?
    public var second: SplitNode?

    public init(paneId: UUID) {
        self.id = UUID()
        self.paneId = paneId
        self.vertical = false
        self.ratio = 0.5
    }

    public init(vertical: Bool, ratio: Double = 0.5, first: SplitNode, second: SplitNode) {
        self.id = UUID()
        self.paneId = nil
        self.vertical = vertical
        self.ratio = min(0.95, max(0.05, ratio))
        self.first = first
        self.second = second
    }

    public var isLeaf: Bool { paneId != nil }

    public func allPaneIds() -> [UUID] {
        if let paneId { return [paneId] }
        return (first?.allPaneIds() ?? []) + (second?.allPaneIds() ?? [])
    }

    public func contains(paneId target: UUID) -> Bool {
        if paneId == target { return true }
        return (first?.contains(paneId: target) ?? false) || (second?.contains(paneId: target) ?? false)
    }

    public func split(targetPaneId: UUID, newPaneId: UUID, direction: SplitDirection) -> Bool {
        if paneId == targetPaneId {
            let existing = SplitNode(paneId: targetPaneId)
            let created = SplitNode(paneId: newPaneId)
            self.paneId = nil
            self.vertical = direction.isVertical
            self.ratio = 0.5
            if direction.newPaneFirst {
                self.first = created
                self.second = existing
            } else {
                self.first = existing
                self.second = created
            }
            return true
        }
        return (first?.split(targetPaneId: targetPaneId, newPaneId: newPaneId, direction: direction) ?? false)
            || (second?.split(targetPaneId: targetPaneId, newPaneId: newPaneId, direction: direction) ?? false)
    }

    /// Removes targetPaneId and returns the replacement node (or nil if the whole tree becomes empty).
    public func removing(paneId target: UUID) -> SplitNode? {
        if paneId == target { return nil }
        guard !isLeaf else { return self }

        if let f = first, f.paneId == target {
            return second
        }
        if let s = second, s.paneId == target {
            return first
        }
        if let f = first, f.contains(paneId: target) {
            first = f.removing(paneId: target)
            return first == nil ? second : self
        }
        if let s = second, s.contains(paneId: target) {
            second = s.removing(paneId: target)
            return second == nil ? first : self
        }
        return self
    }

    public func equalize() {
        guard !isLeaf else { return }
        ratio = 0.5
        first?.equalize()
        second?.equalize()
    }

    public func resizeDivider(for paneId: UUID, dx: Int, dy: Int, step: Double = 0.05) -> Bool {
        let sideBySide = dx != 0
        let delta = sideBySide ? dx : dy
        guard delta != 0 else { return false }
        guard let (divider, isFirst) = findDivider(for: paneId, sideBySide: sideBySide) else { return false }
        let growFirst = isFirst == (delta > 0)
        divider.ratio = min(0.95, max(0.05, divider.ratio + (growFirst ? step : -step)))
        return true
    }

    private func findDivider(for target: UUID, sideBySide: Bool) -> (SplitNode, Bool)? {
        guard !isLeaf else { return nil }
        if vertical != sideBySide, let f = first, let s = second {
            if f.contains(paneId: target) { return (self, true) }
            if s.contains(paneId: target) { return (self, false) }
        }
        if let hit = first?.findDivider(for: target, sideBySide: sideBySide) { return hit }
        if let hit = second?.findDivider(for: target, sideBySide: sideBySide) { return hit }
        return nil
    }

    public func layoutRects(in bounds: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> [UUID: CGRect] {
        if let paneId {
            return [paneId: bounds]
        }
        var result: [UUID: CGRect] = [:]
        if vertical {
            let h1 = bounds.height * ratio
            let r1 = CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: h1)
            let r2 = CGRect(x: bounds.minX, y: bounds.minY + h1, width: bounds.width, height: bounds.height - h1)
            if let f = first { result.merge(f.layoutRects(in: r1)) { _, new in new } }
            if let s = second { result.merge(s.layoutRects(in: r2)) { _, new in new } }
        } else {
            let w1 = bounds.width * ratio
            let r1 = CGRect(x: bounds.minX, y: bounds.minY, width: w1, height: bounds.height)
            let r2 = CGRect(x: bounds.minX + w1, y: bounds.minY, width: bounds.width - w1, height: bounds.height)
            if let f = first { result.merge(f.layoutRects(in: r1)) { _, new in new } }
            if let s = second { result.merge(s.layoutRects(in: r2)) { _, new in new } }
        }
        return result
    }

    public func nearestPane(from source: UUID, dx: Int, dy: Int) -> UUID? {
        let rects = layoutRects()
        guard let srcRect = rects[source] else { return nil }
        let srcCenter = CGPoint(x: srcRect.midX, y: srcRect.midY)

        var bestId: UUID?
        var bestScore = Double.greatestFiniteMagnitude

        // Iterate in deterministic layout order so equal-distance ties pick top/left consistently.
        for id in allPaneIds() where id != source {
            guard let rect = rects[id] else { continue }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let vx = center.x - srcCenter.x
            let vy = center.y - srcCenter.y
            let primary = Double(dx) * vx + Double(dy) * vy
            guard primary > 0.001 else { continue }
            let secondary = dx != 0 ? abs(vy) : abs(vx)
            let score = primary + secondary * 2.5
            if score < bestScore - 1e-9 {
                bestScore = score
                bestId = id
            }
        }
        return bestId
    }
}

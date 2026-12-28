import Foundation

/// Port of Ghostty's `font.Glyph.RenderOptions.Constraint`. All coordinates
/// are cell-relative with the origin at the bottom-left of the cell and +Y up.
struct NerdFontConstraint: Equatable, Hashable, Sendable {
    enum Size: UInt8, Sendable {
        case none
        case fit
        case cover
        case fitCover1
        case stretch
    }

    enum Align: UInt8, Sendable {
        case none
        case start
        case end
        case center
        case center1
    }

    enum Height: UInt8, Sendable {
        case cell
        case icon
    }

    struct GlyphBox: Equatable, Sendable {
        var width: Double
        var height: Double
        var x: Double
        var y: Double
    }

    struct Metrics: Equatable, Sendable {
        var cellWidth: Double
        var cellHeight: Double
        var iconHeight: Double
        var iconHeightSingle: Double
        var faceWidth: Double
        var faceHeight: Double
        var faceY: Double
    }

    var size: Size = .none
    var alignVertical: Align = .none
    var alignHorizontal: Align = .none
    var padTop: Double = 0
    var padLeft: Double = 0
    var padRight: Double = 0
    var padBottom: Double = 0
    var relativeWidth: Double = 1
    var relativeHeight: Double = 1
    var relativeX: Double = 0
    var relativeY: Double = 0
    var maxXYRatio: Double?
    var maxConstraintWidth: UInt8 = 2
    var height: Height = .cell

    var doesAnything: Bool {
        size != .none || alignHorizontal != .none || alignVertical != .none
    }

    func constrain(_ glyph: GlyphBox, metrics: Metrics, constraintWidth: Int) -> GlyphBox {
        if !doesAnything { return glyph }
        switch size {
        case .stretch:
            var m = metrics
            m.faceWidth = m.cellWidth
            m.faceHeight = m.cellHeight
            m.faceY = 0
            var c = self
            c.padBottom = max(0, c.padBottom)
            c.padTop = max(0, c.padTop)
            c.padLeft = max(0, c.padLeft)
            c.padRight = max(0, c.padRight)
            return c.constrainInner(glyph, metrics: m, constraintWidth: constraintWidth)
        default:
            return constrainInner(glyph, metrics: metrics, constraintWidth: constraintWidth)
        }
    }

    private func constrainInner(_ glyph: GlyphBox, metrics: Metrics, constraintWidth: Int) -> GlyphBox {
        let minConstraintWidth: Int
        if size == .stretch && metrics.faceWidth > 0.9 * metrics.faceHeight {
            minConstraintWidth = 1
        } else {
            minConstraintWidth = max(1, min(Int(maxConstraintWidth), max(1, min(2, constraintWidth))))
        }

        let groupWidth = glyph.width / relativeWidth
        let groupHeight = glyph.height / relativeHeight
        var group = GlyphBox(
            width: groupWidth,
            height: groupHeight,
            x: glyph.x - groupWidth * relativeX,
            y: glyph.y - groupHeight * relativeY
        )

        let factors = scaleFactors(
            group: group,
            metrics: metrics,
            minConstraintWidth: minConstraintWidth
        )
        let widthFactor = factors.0
        let heightFactor = factors.1
        let centerX = group.x + group.width / 2
        let centerY = group.y + group.height / 2
        group.width *= widthFactor
        group.height *= heightFactor
        group.x = centerX - group.width / 2
        group.y = centerY - group.height / 2

        group.y = alignedY(group: group, metrics: metrics)
        group.x = alignedX(group: group, metrics: metrics, minConstraintWidth: minConstraintWidth)

        return GlyphBox(
            width: widthFactor * glyph.width,
            height: heightFactor * glyph.height,
            x: group.x + group.width * relativeX,
            y: group.y + group.height * relativeY
        )
    }

    private func scaleFactors(
        group: GlyphBox,
        metrics: Metrics,
        minConstraintWidth: Int
    ) -> (Double, Double) {
        if size == .none { return (1.0, 1.0) }

        let multiCell = minConstraintWidth > 1
        let padWidthFactor = Double(minConstraintWidth) - (padLeft + padRight)
        let padHeightFactor = 1.0 - (padBottom + padTop)
        let targetWidth = padWidthFactor * metrics.faceWidth
        let targetHeight = padHeightFactor * {
            switch height {
            case .cell:
                return metrics.faceHeight
            case .icon:
                return multiCell ? metrics.iconHeight : metrics.iconHeightSingle
            }
        }()

        var widthFactor = targetWidth / group.width
        var heightFactor = targetHeight / group.height

        switch size {
        case .none:
            break
        case .fit:
            heightFactor = min(1.0, widthFactor, heightFactor)
            widthFactor = heightFactor
        case .cover:
            heightFactor = min(widthFactor, heightFactor)
            widthFactor = heightFactor
        case .fitCover1:
            heightFactor = min(widthFactor, heightFactor)
            if multiCell && heightFactor > 1 {
                let single = scaleFactors(group: group, metrics: metrics, minConstraintWidth: 1)
                heightFactor = max(1.0, single.1)
            }
            widthFactor = heightFactor
        case .stretch:
            break
        }

        if let ratio = maxXYRatio {
            if group.width * widthFactor > group.height * heightFactor * ratio {
                widthFactor = group.height * heightFactor * ratio / group.width
            }
        }
        return (widthFactor, heightFactor)
    }

    private func alignedY(group: GlyphBox, metrics: Metrics) -> Double {
        if size == .none && alignVertical == .none { return group.y }
        let padBottomDy = padBottom * metrics.faceHeight
        let padTopDy = padTop * metrics.faceHeight
        let startY = metrics.faceY + padBottomDy
        let endY = metrics.faceY + (metrics.faceHeight - group.height - padTopDy)
        let centerY = (startY + endY) / 2
        switch alignVertical {
        case .none:
            return endY < startY ? centerY : max(startY, min(group.y, endY))
        case .start:
            return startY
        case .end:
            return endY
        case .center, .center1:
            return centerY
        }
    }

    private func alignedX(group: GlyphBox, metrics: Metrics, minConstraintWidth: Int) -> Double {
        if size == .none && alignHorizontal == .none { return group.x }
        let fullFaceSpan = metrics.faceWidth + Double(minConstraintWidth - 1) * metrics.cellWidth
        let padLeftDx = padLeft * metrics.faceWidth
        let padRightDx = padRight * metrics.faceWidth
        let startX = padLeftDx
        let endX = fullFaceSpan - group.width - padRightDx
        switch alignHorizontal {
        case .none:
            return max(startX, min(group.x, endX))
        case .start:
            return startX
        case .end:
            return max(startX, endX)
        case .center:
            return max(startX, (startX + endX) / 2)
        case .center1:
            let end1X = metrics.faceWidth - group.width - padRightDx
            return max(startX, (startX + end1X) / 2)
        }
    }

    static func lookup(codepoint: UInt32) -> NerdFontConstraint? {
        guard codepoint <= 0x10FFFF else { return nil }
        let page = Int(codepoint >> 8)
        guard page < NerdFontConstraintTable.stage1.count else { return nil }
        let block = Int(NerdFontConstraintTable.stage1[page])
        if block == 0 { return nil }
        let stage2Index = block + Int(codepoint & 0xFF)
        guard stage2Index < NerdFontConstraintTable.stage2.count else { return nil }
        let index = Int(NerdFontConstraintTable.stage2[stage2Index])
        guard index > 0, index < NerdFontConstraintTable.stage3.count else { return nil }
        return NerdFontConstraintTable.stage3[index]
    }

    static func forCell(codepoint: UInt32) -> NerdFontConstraint? {
        if let constraint = lookup(codepoint: codepoint) { return constraint }
        if TerminalSymbolClassifier.isSymbol(codepoint) {
            return NerdFontConstraint(size: .fit)
        }
        return nil
    }
}

/// Ghostty's symbol-like and graphics-element codepoint classification.
enum TerminalSymbolClassifier {
    static func isSymbol(_ cp: UInt32) -> Bool {
        if isPrivateUse(cp) { return true }
        guard let scalar = UnicodeScalar(cp) else { return false }
        switch scalar.properties.generalCategory {
        case .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol:
            return true
        default:
            return false
        }
    }

    static func isGraphicsElement(_ cp: UInt32) -> Bool {
        if (0x2500...0x257F).contains(cp) { return true }
        if (0x2580...0x259F).contains(cp) { return true }
        if (0x1FB00...0x1FBFF).contains(cp) { return true }
        if (0x1CC00...0x1CEBF).contains(cp) { return true }
        if (0xE0B0...0xE0D7).contains(cp) { return true }
        return false
    }

    static func isPrivateUse(_ cp: UInt32) -> Bool {
        if (0xE000...0xF8FF).contains(cp) { return true }
        if (0xF0000...0xFFFFD).contains(cp) { return true }
        if (0x100000...0x10FFFD).contains(cp) { return true }
        return false
    }
}

import AppKit
import CoreText
import Foundation

struct TerminalShapeCell {
    var col: Int
    var text: String
    var width: Int
}

struct ShapedGlyph {
    var col: Int
    var xOffset: Int
    var yOffset: Int
    var glyphID: CGGlyph
    var fontID: Int
    var isColor: Bool
    var isIcon: Bool = false
    var sprite: UInt32? = nil
    var spriteCells: Int = 1
    var codepoint: UInt32 = 0
    var constraintWidth: Int = 1
}

struct RasterGlyph {
    var atlas: UInt8 // 0 = grayscale, 1 = color
    var x: Int
    var y: Int
    var width: Int
    var height: Int
    /// Horizontal offset from the pen position to the glyph bitmap's left edge.
    var left: Int
    /// Vertical offset from the baseline to the bitmap's top edge (negative is up).
    var top: Int
    var empty: Bool
}

/// CoreText run shaper and glyph rasterizer backed by shelf-packed atlases.
/// Resolves each cell against the font collection and the built-in sprite
/// face, shapes normal text with CoreText, and rasterizes glyphs or sprites.
final class TerminalTextShaper {
    private(set) var fonts: TerminalFontSet
    let grayAtlas: GlyphAtlas
    let colorAtlas: GlyphAtlas

    private struct GlyphKey: Hashable {
        var fontID: Int
        var glyphID: UInt16
        var icon: Bool
        var constraintWidth: Int
        var codepoint: UInt32
        var constraint: NerdFontConstraint
    }

    private struct SpriteKey: Hashable {
        var codepoint: UInt32
        var widthCells: Int
    }

    private struct ShapeKey: Hashable {
        var variant: Int
        var texts: [String]
        var cols: [Int]
        var widths: [Int]
    }

    private var ctFonts: [CTFont] = []
    private var fontIDs: [String: Int] = [:]
    private var rasterCache: [GlyphKey: RasterGlyph] = [:]
    private var spriteCache: [SpriteKey: RasterGlyph] = [:]
    private var shapeCache: [ShapeKey: [ShapedGlyph]] = [:]
    private let maxShapeCacheEntries = 4096

    private(set) var atlasOverflow = false

    init(fonts: TerminalFontSet) {
        self.fonts = fonts
        self.grayAtlas = GlyphAtlas(format: .grayscale)
        self.colorAtlas = GlyphAtlas(format: .color)
        registerBaseFonts()
    }

    func reset(fonts: TerminalFontSet) {
        self.fonts = fonts
        shapeCache.removeAll(keepingCapacity: true)
        grayAtlas.reset()
        colorAtlas.reset()
        resetRasterCache()
        ctFonts.removeAll(keepingCapacity: true)
        fontIDs.removeAll(keepingCapacity: true)
        registerBaseFonts()
    }

    /// Called after the atlas was cleared; rasterized rects are no longer
    /// valid but shaping results (font/glyph ids) still are.
    func resetRasterCache() {
        rasterCache.removeAll(keepingCapacity: true)
        spriteCache.removeAll(keepingCapacity: true)
        atlasOverflow = false
    }

    func clearOverflow() {
        atlasOverflow = false
    }

    private func registerBaseFonts() {
        for variant in TerminalFontVariant.allCases {
            _ = fontID(for: fonts.font(for: variant))
        }
    }

    private func fontID(for font: CTFont) -> Int {
        let ps = CTFontCopyPostScriptName(font) as String
        let size = CTFontGetSize(font)
        let traits = CTFontGetSymbolicTraits(font).rawValue
        let key = "\(ps)|\(String(format: "%.3f", size))|\(traits)"
        if let existing = fontIDs[key] { return existing }
        let id = ctFonts.count
        ctFonts.append(font)
        fontIDs[key] = id
        return id
    }

    // MARK: - Shaping

    func shape(cells: [TerminalShapeCell], variant: TerminalFontVariant) -> [ShapedGlyph] {
        guard !cells.isEmpty else { return [] }
        let key = ShapeKey(
            variant: variant.rawValue,
            texts: cells.map(\.text),
            cols: cells.map(\.col),
            widths: cells.map(\.width)
        )
        if let cached = shapeCache[key] { return cached }

        var output: [ShapedGlyph] = []
        output.reserveCapacity(cells.count)

        var runCells: [TerminalShapeCell] = []
        var runFont: CTFont?
        var runKey: String?
        var runIsNerd = false

        func flushRun() {
            guard !runCells.isEmpty else { return }
            shapeSegment(
                runCells,
                font: runFont ?? fonts.font(for: variant),
                isNerd: runIsNerd,
                into: &output
            )
            runCells.removeAll(keepingCapacity: true)
            runFont = nil
            runKey = nil
            runIsNerd = false
        }

        func appendRunCell(_ cell: TerminalShapeCell, selection: TerminalFontSelection?) {
            let resolvedFont = selection?.font ?? fonts.font(for: variant)
            let resolvedKey = selection?.key ?? "primary-\(variant.rawValue)"
            let resolvedNerd = selection?.isNerd ?? false

            if runKey == nil {
                runKey = resolvedKey
                runFont = resolvedFont
                runIsNerd = resolvedNerd
            } else if runKey != resolvedKey {
                flushRun()
                runKey = resolvedKey
                runFont = resolvedFont
                runIsNerd = resolvedNerd
            }
            runCells.append(cell)
        }

        for cell in cells {
            if let override = fonts.collection.resolveCodepointOverride(text: cell.text) {
                appendRunCell(cell, selection: override)
                continue
            }
            if let sprite = fonts.spriteFace.spriteID(for: cell.text) {
                flushRun()
                output.append(ShapedGlyph(
                    col: cell.col,
                    xOffset: 0,
                    yOffset: 0,
                    glyphID: 0,
                    fontID: -1,
                    isColor: false,
                    isIcon: false,
                    sprite: sprite,
                    spriteCells: max(1, cell.width),
                    codepoint: cell.text.unicodeScalars.first?.value ?? 0,
                    constraintWidth: max(1, min(2, cell.width))
                ))
                continue
            }

            appendRunCell(cell, selection: fonts.collection.resolve(text: cell.text, variant: variant))
        }
        flushRun()

        if shapeCache.count >= maxShapeCacheEntries {
            shapeCache.removeAll(keepingCapacity: true)
        }
        shapeCache[key] = output
        return output
    }

    private func shapeSegment(
        _ cells: [TerminalShapeCell],
        font: CTFont,
        isNerd: Bool,
        into output: inout [ShapedGlyph]
    ) {
        var unichars: [UniChar] = []
        var clusters: [Int] = []
        var iconCols: Set<Int> = []
        var codepoints: [Int: UInt32] = [:]
        var cellWidths: [Int: Int] = [:]
        var totalUnits = 0
        for cell in cells {
            totalUnits += cell.text.utf16.count
            if isNerd || TerminalFontSet.containsPrivateUse(cell.text) {
                iconCols.insert(cell.col)
            }
            codepoints[cell.col] = cell.text.unicodeScalars.first?.value ?? 0
            cellWidths[cell.col] = max(1, min(2, cell.width))
        }
        unichars.reserveCapacity(totalUnits)
        clusters.reserveCapacity(totalUnits)
        for cell in cells {
            for unit in cell.text.utf16 {
                unichars.append(unit)
                clusters.append(cell.col)
            }
        }
        guard !unichars.isEmpty else { return }

        let string = String(utf16CodeUnits: unichars, count: unichars.count)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font
        ]
        let attrString = NSAttributedString(string: string, attributes: attributes)
        let options: [CFString: Any] = [kCTTypesetterOptionForcedEmbeddingLevel: 0]
        guard let typesetter = CTTypesetterCreateWithAttributedStringAndOptions(attrString, options as CFDictionary) else {
            return
        }
        let line = CTTypesetterCreateLine(typesetter, CFRange(location: 0, length: 0))
        guard let runs = CTLineGetGlyphRuns(line) as? [CTRun], !runs.isEmpty else { return }

        var cellCluster = -1
        var cellStartAdvance: CGFloat = 0
        var runAdvance: CGFloat = 0
        var runCluster = -1

        for run in runs {
            let runAttributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = runAttributes[kCTFontAttributeName].map { $0 as! CTFont } ?? font
            let runFontID = fontID(for: runFont)
            let isColor = CTFontGetSymbolicTraits(runFont).contains(.traitColorGlyphs)

            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            var advances = [CGSize](repeating: .zero, count: count)
            var indices = [CFIndex](repeating: 0, count: count)
            let range = CFRange(location: 0, length: count)
            CTRunGetGlyphs(run, range, &glyphs)
            CTRunGetPositions(run, range, &positions)
            CTRunGetAdvances(run, range, &advances)
            CTRunGetStringIndices(run, range, &indices)

            for i in 0..<count {
                let unitIndex = indices[i]
                guard unitIndex >= 0, unitIndex < clusters.count else { continue }
                let cluster = clusters[unitIndex]

                if cellCluster != cluster {
                    let isFirstInCluster = unitIndex == 0 || clusters[unitIndex - 1] != cluster
                    let isAfterCurrent = cluster <= runCluster
                    if isFirstInCluster && !isAfterCurrent {
                        cellCluster = cluster
                        cellStartAdvance = runAdvance
                    }
                }

                let xOffset = Int((positions[i].x - cellStartAdvance).rounded())
                let yOffset = Int(positions[i].y.rounded())
                output.append(ShapedGlyph(
                    col: cellCluster,
                    xOffset: xOffset,
                    yOffset: yOffset,
                    glyphID: glyphs[i],
                    fontID: runFontID,
                    isColor: isColor,
                    isIcon: iconCols.contains(cellCluster),
                    codepoint: codepoints[cellCluster] ?? 0,
                    constraintWidth: cellWidths[cellCluster] ?? 1
                ))

                runAdvance += advances[i].width
                if cluster > runCluster { runCluster = cluster }
            }
        }
    }

    func measureAdvance(text: String, variant: TerminalFontVariant) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        let font = fonts.font(for: variant)
        let attr = NSAttributedString(
            string: text,
            attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
        )
        let line = CTLineCreateWithAttributedString(attr)
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    func ctFont(forID id: Int) -> CTFont? {
        guard id >= 0, id < ctFonts.count else { return nil }
        return ctFonts[id]
    }

    // MARK: - Rasterization

    func rasterGlyph(
        fontID: Int,
        glyphID: CGGlyph,
        icon: Bool = false,
        codepoint: UInt32? = nil,
        widthCells: Int = 1,
        constraint override: NerdFontConstraint? = nil
    ) -> RasterGlyph? {
        guard fontID >= 0, fontID < ctFonts.count else { return nil }
        let span = max(1, min(2, widthCells))
        let cp = codepoint ?? 0
        let effectiveConstraint = override ?? Self.constraint(
            codepoint: codepoint,
            icon: icon,
            constraintWidth: span
        )
        let key = GlyphKey(
            fontID: fontID,
            glyphID: glyphID,
            icon: icon,
            constraintWidth: span,
            codepoint: cp,
            constraint: effectiveConstraint
        )
        if let cached = rasterCache[key] { return cached }

        let font = ctFonts[fontID]
        var glyph = glyphID
        let bounds = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)
        if bounds.width < 0.25 || bounds.height < 0.25 {
            let empty = RasterGlyph(atlas: 0, x: 0, y: 0, width: 0, height: 0, left: 0, top: 0, empty: true)
            rasterCache[key] = empty
            return empty
        }

        let isColor = CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs)
        if isColor {
            return rasterConstrainedColorGlyph(
                key: key,
                font: font,
                glyph: glyph,
                bounds: bounds,
                constraint: Self.emojiConstraint,
                constraintWidth: span
            )
        }
        if effectiveConstraint.doesAnything {
            return rasterConstrainedGlyph(
                key: key,
                font: font,
                glyph: glyph,
                bounds: bounds,
                constraint: effectiveConstraint,
                constraintWidth: span
            )
        }

        let pad = isColor ? 1 : (fonts.fontThicken ? 2 : 1)
        let baseX = Int(floor(bounds.origin.x))
        let baseY = Int(floor(bounds.origin.y))
        let pxX = baseX - pad
        let pxY = baseY - pad
        let pxW = max(1, Int(ceil(bounds.origin.x + bounds.width)) - baseX + pad * 2)
        let pxH = max(1, Int(ceil(bounds.origin.y + bounds.height)) - baseY + pad * 2)

        let atlas = isColor ? colorAtlas : grayAtlas
        var region = atlas.reserve(width: pxW, height: pxH)
        if region == nil, atlas.grow() {
            region = atlas.reserve(width: pxW, height: pxH)
        }
        guard let region else {
            atlasOverflow = true
            return nil
        }

        if isColor {
            let bytesPerRow = pxW * 4
            var pixels = [UInt8](repeating: 0, count: pxH * bytesPerRow)
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
            let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
            guard let ctx = CGContext(
                data: &pixels,
                width: pxW,
                height: pxH,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) else { return nil }
            configureTextContext(ctx)
            ctx.translateBy(x: CGFloat(-pxX), y: CGFloat(-pxY))
            var position = CGPoint.zero
            CTFontDrawGlyphs(font, &glyph, &position, 1, ctx)
            atlas.write(region: region, bytes: pixels, bytesPerRow: bytesPerRow)
        } else {
            var pixels = [UInt8](repeating: 0, count: pxH * pxW)
            guard let ctx = CGContext(
                data: &pixels,
                width: pxW,
                height: pxH,
                bitsPerComponent: 8,
                bytesPerRow: pxW,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return nil }
            configureTextContext(ctx)
            ctx.setFillColor(gray: glyphFillGray, alpha: 1)
            ctx.translateBy(x: CGFloat(-pxX), y: CGFloat(-pxY))
            var position = CGPoint.zero
            CTFontDrawGlyphs(font, &glyph, &position, 1, ctx)
            atlas.write(region: region, bytes: pixels, bytesPerRow: pxW)
        }

        let raster = RasterGlyph(
            atlas: isColor ? 1 : 0,
            x: region.x,
            y: region.y,
            width: pxW,
            height: pxH,
            left: pxX,
            top: -(pxY + pxH),
            empty: false
        )
        rasterCache[key] = raster
        return raster
    }

    static func constraint(
        codepoint: UInt32?,
        icon: Bool,
        constraintWidth: Int = 1
    ) -> NerdFontConstraint {
        if let codepoint {
            if let constraint = NerdFontConstraint.forCell(codepoint: codepoint) {
                return constraint
            }
            return NerdFontConstraint()
        }
        if icon {
            return NerdFontConstraint(
                size: .fitCover1,
                alignVertical: .center1,
                alignHorizontal: constraintWidth > 1 ? .center : .center1,
                height: .icon
            )
        }
        return NerdFontConstraint()
    }

    /// Ghostty's emoji rendering options (`SharedGrid.renderGlyph`): cover the
    /// cell(s), centered, with a small side padding so the emoji does not touch
    /// the cell edges.
    static let emojiConstraint = NerdFontConstraint(
        size: .cover,
        alignVertical: .center,
        alignHorizontal: .center,
        padLeft: 0.025,
        padRight: 0.025
    )

    private func constraintMetrics() -> NerdFontConstraint.Metrics {
        let faceBaseline = fonts.descent + fonts.leading / 2
        return NerdFontConstraint.Metrics(
            cellWidth: Double(fonts.cellWidth),
            cellHeight: Double(fonts.cellHeight),
            iconHeight: Double(fonts.iconHeight),
            iconHeightSingle: Double(fonts.iconHeightSingle),
            faceWidth: Double(fonts.faceWidth),
            faceHeight: Double(fonts.faceHeight),
            faceY: Double(fonts.cellBaseline - faceBaseline)
        )
    }

    private func rasterConstrainedGlyph(
        key: GlyphKey,
        font: CTFont,
        glyph: CGGlyph,
        bounds: CGRect,
        constraint: NerdFontConstraint,
        constraintWidth: Int
    ) -> RasterGlyph? {
        let metrics = constraintMetrics()
        let input = NerdFontConstraint.GlyphBox(
            width: Double(bounds.width),
            height: Double(bounds.height),
            x: Double(bounds.origin.x),
            y: Double(bounds.origin.y) + Double(fonts.cellBaseline)
        )
        let constrained = constraint.constrain(
            input,
            metrics: metrics,
            constraintWidth: constraintWidth
        )
        var x = constrained.x
        if constraint.size != .stretch {
            let dx = (metrics.cellWidth - metrics.faceWidth) / 2
            x += dx
            if dx < 0 {
                x -= dx.rounded(.towardZero)
            }
        }
        let pad = fonts.fontThicken ? 1 : 0
        let floorX = floor(x)
        let floorY = floor(constrained.y)
        let fracX = x - floorX
        let fracY = constrained.y - floorY
        let pxX = Int(floorX) - pad
        let pxY = Int(floorY) - pad
        let pxW = max(1, Int(ceil(constrained.width + fracX)) + pad * 2)
        let pxH = max(1, Int(ceil(constrained.height + fracY)) + pad * 2)

        var region = grayAtlas.reserve(width: pxW, height: pxH)
        if region == nil, grayAtlas.grow() {
            region = grayAtlas.reserve(width: pxW, height: pxH)
        }
        guard let region else {
            atlasOverflow = true
            return nil
        }

        var pixels = [UInt8](repeating: 0, count: pxH * pxW)
        guard let ctx = CGContext(
            data: &pixels,
            width: pxW,
            height: pxH,
            bitsPerComponent: 8,
            bytesPerRow: pxW,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        configureTextContext(ctx)
        ctx.setFillColor(gray: glyphFillGray, alpha: 1)
        ctx.translateBy(x: CGFloat(fracX + Double(pad)), y: CGFloat(fracY + Double(pad)))
        if constrained.width > 0, constrained.height > 0 {
            ctx.scaleBy(
                x: CGFloat(constrained.width / Double(bounds.width)),
                y: CGFloat(constrained.height / Double(bounds.height))
            )
        }
        var glyphCopy = glyph
        var position = CGPoint(x: -bounds.origin.x, y: -bounds.origin.y)
        CTFontDrawGlyphs(font, &glyphCopy, &position, 1, ctx)
        grayAtlas.write(region: region, bytes: pixels, bytesPerRow: pxW)

        let top = Int(round(Double(fonts.cellBaseline) - Double(pxY + pxH)))
        let raster = RasterGlyph(
            atlas: 0,
            x: region.x,
            y: region.y,
            width: pxW,
            height: pxH,
            left: pxX,
            top: top,
            empty: false
        )
        rasterCache[key] = raster
        return raster
    }

    private func rasterConstrainedColorGlyph(
        key: GlyphKey,
        font: CTFont,
        glyph: CGGlyph,
        bounds: CGRect,
        constraint: NerdFontConstraint,
        constraintWidth: Int
    ) -> RasterGlyph? {
        let metrics = constraintMetrics()
        let input = NerdFontConstraint.GlyphBox(
            width: Double(bounds.width),
            height: Double(bounds.height),
            x: Double(bounds.origin.x),
            y: Double(bounds.origin.y) + Double(fonts.cellBaseline)
        )
        let constrained = constraint.constrain(
            input,
            metrics: metrics,
            constraintWidth: constraintWidth
        )
        var x = constrained.x
        if constraint.size != .stretch {
            let dx = (metrics.cellWidth - metrics.faceWidth) / 2
            x += dx
            if dx < 0 {
                x -= dx.rounded(.towardZero)
            }
        }
        let pad = 1
        let floorX = floor(x)
        let floorY = floor(constrained.y)
        let fracX = x - floorX
        let fracY = constrained.y - floorY
        let pxX = Int(floorX) - pad
        let pxY = Int(floorY) - pad
        let pxW = max(1, Int(ceil(constrained.width + fracX)) + pad * 2)
        let pxH = max(1, Int(ceil(constrained.height + fracY)) + pad * 2)

        var region = colorAtlas.reserve(width: pxW, height: pxH)
        if region == nil, colorAtlas.grow() {
            region = colorAtlas.reserve(width: pxW, height: pxH)
        }
        guard let region else {
            atlasOverflow = true
            return nil
        }

        let bytesPerRow = pxW * 4
        var pixels = [UInt8](repeating: 0, count: pxH * bytesPerRow)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(
            data: &pixels,
            width: pxW,
            height: pxH,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }
        configureTextContext(ctx)
        ctx.translateBy(x: CGFloat(fracX + Double(pad)), y: CGFloat(fracY + Double(pad)))
        if constrained.width > 0, constrained.height > 0, bounds.width > 0, bounds.height > 0 {
            ctx.scaleBy(
                x: CGFloat(constrained.width / Double(bounds.width)),
                y: CGFloat(constrained.height / Double(bounds.height))
            )
        }
        var glyphCopy = glyph
        var position = CGPoint(x: -bounds.origin.x, y: -bounds.origin.y)
        CTFontDrawGlyphs(font, &glyphCopy, &position, 1, ctx)
        colorAtlas.write(region: region, bytes: pixels, bytesPerRow: bytesPerRow)

        let top = Int(round(Double(fonts.cellBaseline) - Double(pxY + pxH)))
        let raster = RasterGlyph(
            atlas: 1,
            x: region.x,
            y: region.y,
            width: pxW,
            height: pxH,
            left: pxX,
            top: top,
            empty: false
        )
        rasterCache[key] = raster
        return raster
    }

    static func constraintWidth(cells: [TerminalCell], col: Int, cols: Int, fallbackWidth: Int = 1) -> Int {
        let cell = cells.first(where: { $0.col == col })
        let gridWidth = max(1, min(2, cell?.width ?? fallbackWidth))
        if gridWidth > 1 { return gridWidth }
        let cp = cell?.text.unicodeScalars.first?.value ?? 0
        if !TerminalSymbolClassifier.isSymbol(cp) { return gridWidth }
        if col >= cols - 1 { return 1 }
        if col > 0, let prev = cells.first(where: { $0.col == col - 1 }),
           let prevCP = prev.text.unicodeScalars.first?.value,
           TerminalSymbolClassifier.isSymbol(prevCP),
           !TerminalSymbolClassifier.isGraphicsElement(prevCP)
        {
            return 1
        }
        if let next = cells.first(where: { $0.col == col + 1 }) {
            let nextCP = next.text.unicodeScalars.first?.value ?? 0
            if nextCP == 0 || nextCP == 0x20 || nextCP == 0x2002 { return 2 }
            return 1
        }
        return 2
    }

    func rasterSprite(codepoint: UInt32, widthCells: Int) -> RasterGlyph? {
        let key = SpriteKey(codepoint: codepoint, widthCells: max(1, widthCells))
        if let cached = spriteCache[key] { return cached }
        guard let bitmap = fonts.spriteFace.render(codepoint: codepoint, widthCells: key.widthCells) else {
            return nil
        }
        if bitmap.pixels.allSatisfy({ $0 == 0 }) {
            let empty = RasterGlyph(atlas: 0, x: 0, y: 0, width: 0, height: 0, left: 0, top: 0, empty: true)
            spriteCache[key] = empty
            return empty
        }

        var region = grayAtlas.reserve(width: bitmap.width, height: bitmap.height)
        if region == nil, grayAtlas.grow() {
            region = grayAtlas.reserve(width: bitmap.width, height: bitmap.height)
        }
        guard let region else {
            atlasOverflow = true
            return nil
        }
        grayAtlas.write(region: region, bytes: bitmap.pixels, bytesPerRow: bitmap.width)

        let baseline = Int(fonts.baselineFromTop.rounded())
        let centerOffset = (Int(fonts.cellHeight.rounded()) - bitmap.contentHeight) / 2
        let raster = RasterGlyph(
            atlas: 0,
            x: region.x,
            y: region.y,
            width: bitmap.width,
            height: bitmap.height,
            left: -bitmap.paddingX,
            top: -(baseline + bitmap.paddingY) + centerOffset,
            empty: false
        )
        spriteCache[key] = raster
        return raster
    }

    private var glyphFillGray: CGFloat {
        guard fonts.fontThicken else { return 1.0 }
        return CGFloat(fonts.fontThickenStrength) / 255.0
    }

    private func configureTextContext(_ ctx: CGContext) {
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.setAllowsFontSmoothing(true)
        ctx.setShouldSmoothFonts(fonts.fontThicken)
        ctx.setAllowsFontSubpixelPositioning(false)
        ctx.setShouldSubpixelPositionFonts(false)
        ctx.setAllowsFontSubpixelQuantization(false)
        ctx.setShouldSubpixelQuantizeFonts(false)
    }
}

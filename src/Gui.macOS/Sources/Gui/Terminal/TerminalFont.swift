import AppKit
import CoreText
import Foundation

enum TerminalFontVariant: Int, CaseIterable {
    case regular = 0
    case bold = 1
    case italic = 2
    case boldItalic = 3

    init(bold: Bool, italic: Bool) {
        self = TerminalFontVariant(rawValue: (bold ? 1 : 0) | (italic ? 2 : 0)) ?? .regular
    }
}

/// Font faces, OpenType features, pixel metrics, collection and sprite face
/// for one terminal view.
final class TerminalFontSet {
    let scale: CGFloat
    let sizePx: CGFloat
    let regular: CTFont
    let bold: CTFont
    let italic: CTFont
    let boldItalic: CTFont

    /// Grid cell size in backing pixels.
    let cellWidth: CGFloat
    let cellHeight: CGFloat
    /// Distance from the top of the cell to the text baseline, in pixels.
    let baselineFromTop: CGFloat
    /// Distance from the bottom of the cell to the text baseline, in pixels.
    let cellBaseline: CGFloat
    /// Unrounded face advance width and line height, used by constraints.
    let faceWidth: CGFloat
    let faceHeight: CGFloat
    let ascent: CGFloat
    let descent: CGFloat
    let leading: CGFloat
    let capHeight: CGFloat
    let boxThickness: Int
    let fontThicken: Bool
    let fontThickenStrength: Int
    /// Nerd Font constraint heights (Ghostty's `Metrics.icon_height` and
    /// `icon_height_single`).
    let iconHeight: CGFloat
    let iconHeightSingle: CGFloat
    let key: String
    let spriteFace: TerminalSpriteFace
    let collection: TerminalFontCollection

    static let registeredNerdFont: (url: URL, descriptor: CTFontDescriptor)? = {
        guard let url = locateBundledNerdFont() else { return nil }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        guard let descriptor = descriptors?.first else { return nil }
        return (url, descriptor)
    }()

    init(config: GuiConfig, fontSize: Double, scale: CGFloat) {
        let size = max(4.0, CGFloat(fontSize) * scale)
        self.scale = scale
        self.sizePx = size
        self.key = Self.signature(config: config, fontSize: fontSize, scale: scale)
        self.fontThicken = config.fontThicken
        self.fontThickenStrength = config.fontThickenStrength

        let regularFamily = config.effectiveFontFamily
        let boldFamily = config.fontFamilyBold.trimmingCharacters(in: .whitespacesAndNewlines)
        let italicFamily = config.fontFamilyItalic.trimmingCharacters(in: .whitespacesAndNewlines)
        let boldItalicFamily = config.fontFamilyBoldItalic.trimmingCharacters(in: .whitespacesAndNewlines)
        let features = Self.featurePairs(from: config.fontFeatures)
        let featureAttr = Self.featureAttributes(features)

        var base = Self.resolveFont(family: regularFamily, size: size, bold: false, italic: false)
        if let styleName = config.fontStyle.styleName,
           !config.fontFamily.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let named = Self.namedStyleFont(family: regularFamily, styleName: styleName, size: size)
        {
            base = named
        }
        let boldBase = Self.resolveVariantFont(
            variant: .bold,
            regularBase: base,
            regularFamily: regularFamily,
            configuredFamily: boldFamily,
            style: config.fontStyleBold,
            size: size,
            synthetic: config.fontSyntheticStyle,
            variations: config.fontVariationsBold
        )
        let italicBase = Self.resolveVariantFont(
            variant: .italic,
            regularBase: base,
            regularFamily: regularFamily,
            configuredFamily: italicFamily,
            style: config.fontStyleItalic,
            size: size,
            synthetic: config.fontSyntheticStyle,
            variations: config.fontVariationsItalic
        )
        let boldItalicBase = Self.resolveVariantFont(
            variant: .boldItalic,
            regularBase: base,
            regularFamily: regularFamily,
            configuredFamily: boldItalicFamily,
            style: config.fontStyleBoldItalic,
            size: size,
            synthetic: config.fontSyntheticStyle,
            variations: config.fontVariationsBoldItalic
        )

        let regularCT = Self.applyVariations(
            Self.applyFeatures(base as CTFont, attributes: featureAttr),
            variations: config.fontVariations
        )
        let boldCT = Self.applyVariations(
            Self.applyFeatures(boldBase as CTFont, attributes: featureAttr),
            variations: config.fontVariationsBold
        )
        let italicCT = Self.applyVariations(
            Self.applyFeatures(italicBase as CTFont, attributes: featureAttr),
            variations: config.fontVariationsItalic
        )
        let boldItalicCT = Self.applyVariations(
            Self.applyFeatures(boldItalicBase as CTFont, attributes: featureAttr),
            variations: config.fontVariationsBoldItalic
        )
        self.regular = regularCT
        self.bold = boldCT
        self.italic = italicCT
        self.boldItalic = boldItalicCT

        let ct = regularCT
        let ascent = CTFontGetAscent(ct)
        let descent = CTFontGetDescent(ct)
        let leading = CTFontGetLeading(ct)
        self.ascent = ascent
        self.descent = descent
        self.leading = leading
        self.capHeight = CTFontGetCapHeight(ct)

        let rawUnderline = CTFontGetUnderlineThickness(ct)
        let xHeight = CTFontGetXHeight(ct)
        let exHeight = xHeight > 0 ? xHeight : 0.75 * self.capHeight
        let faceUnderlineThickness = max(1.0, ceil(rawUnderline > 0 ? rawUnderline : 0.15 * exHeight))
        let boxThickness = max(1, Int(round(config.adjustBoxThickness.apply(CGFloat(max(1, Int(faceUnderlineThickness)))))))
        self.boxThickness = boxThickness

        let measuredWidth = Self.maxPrintableASCIIAdvance(ct)
        let faceWidth = measuredWidth > 0 ? measuredWidth : ceil(size * 0.6)
        let faceHeight = max(1.0, ascent + descent + leading)
        self.faceWidth = faceWidth
        self.faceHeight = faceHeight
        self.iconHeight = max(1.0, config.adjustIconHeight.apply(faceHeight))
        self.iconHeightSingle = max(
            1.0,
            config.adjustIconHeight.apply(max(1.0, (2.0 * self.capHeight + faceHeight) / 3.0))
        )

        let cellWidth = max(1.0, round(config.adjustCellWidth.apply(faceWidth)))
        let cellHeight = max(1.0, round(config.adjustCellHeight.apply(faceHeight)))
        self.cellWidth = cellWidth
        self.cellHeight = cellHeight

        let baseBaseline = cellHeight / 2.0 + (ascent - descent) / 2.0
        let baseline = round(baseBaseline) - config.adjustFontBaseline.delta(basis: cellHeight)
        self.baselineFromTop = baseline
        self.cellBaseline = cellHeight - baseline

        let baseThickness = max(1.0, scale.rounded())
        let decorationUnderlineThickness = max(Int(baseThickness), Int(round(config.adjustUnderlineThickness.apply(baseThickness))))
        let strikethroughThickness = max(Int(baseThickness), Int(round(config.adjustStrikethroughThickness.apply(baseThickness))))
        let overlineThickness = max(Int(baseThickness), Int(round(config.adjustOverlineThickness.apply(baseThickness))))
        let underlinePosition = max(0, Int(round(baseline + 2.0 * scale + config.adjustUnderlinePosition.delta(basis: cellHeight))))
        let strikethroughPosition = max(0, Int(round(cellHeight * 0.52 + config.adjustStrikethroughPosition.delta(basis: cellHeight))))
        let overlinePosition = Int(round(0.5 * scale + config.adjustOverlinePosition.delta(basis: cellHeight)))
        let cursorThickness = max(1, Int(round(config.adjustCursorThickness.apply(2.0 * scale))))
        let cursorHeight = max(1, Int(round(config.adjustCursorHeight.apply(cellHeight))))

        self.spriteFace = TerminalSpriteFace(
            cellWidth: Int(round(cellWidth)),
            cellHeight: Int(round(cellHeight)),
            boxThickness: boxThickness,
            underlinePosition: underlinePosition,
            underlineThickness: decorationUnderlineThickness,
            strikethroughPosition: strikethroughPosition,
            strikethroughThickness: strikethroughThickness,
            overlinePosition: overlinePosition,
            overlineThickness: overlineThickness,
            cursorThickness: cursorThickness,
            cursorHeight: cursorHeight
        )
        let primaryFonts: [TerminalFontVariant: CTFont] = [
            .regular: regularCT,
            .bold: boldCT,
            .italic: italicCT,
            .boldItalic: boldItalicCT,
        ]
        self.collection = TerminalFontCollection(
            config: config,
            sizePx: size,
            featureAttributes: featureAttr,
            primaryFonts: primaryFonts,
            primaryRegular: regularCT
        )
    }

    static func signature(config: GuiConfig, fontSize: Double, scale: CGFloat) -> String {
        [
            config.effectiveFontFamily,
            config.fontFamilyBold,
            config.fontFamilyItalic,
            config.fontFamilyBoldItalic,
            styleKey(config.fontStyle),
            styleKey(config.fontStyleBold),
            styleKey(config.fontStyleItalic),
            styleKey(config.fontStyleBoldItalic),
            "synthetic:\(config.fontSyntheticStyle.bold ? 1 : 0)/\(config.fontSyntheticStyle.italic ? 1 : 0)/\(config.fontSyntheticStyle.boldItalic ? 1 : 0)",
            config.fontFallbackFamilies.joined(separator: "|"),
            config.fontFeatures.joined(separator: ","),
            variationKey(config.fontVariations),
            variationKey(config.fontVariationsBold),
            variationKey(config.fontVariationsItalic),
            variationKey(config.fontVariationsBoldItalic),
            config.fontThicken ? "thicken:1" : "thicken:0",
            "thicken-strength:\(config.fontThickenStrength)",
            config.fontCodepointMap
                .map { "\($0.lower)-\($0.upper)=\($0.family)" }
                .joined(separator: ";"),
            String(format: "%.3f", fontSize),
            String(format: "%.3f", scale),
            metricKey(config.adjustCellWidth),
            metricKey(config.adjustCellHeight),
            metricKey(config.adjustFontBaseline),
            metricKey(config.adjustUnderlinePosition),
            metricKey(config.adjustUnderlineThickness),
            metricKey(config.adjustStrikethroughPosition),
            metricKey(config.adjustStrikethroughThickness),
            metricKey(config.adjustOverlinePosition),
            metricKey(config.adjustOverlineThickness),
            metricKey(config.adjustCursorThickness),
            metricKey(config.adjustCursorHeight),
            metricKey(config.adjustIconHeight),
            metricKey(config.adjustBoxThickness),
        ].joined(separator: "|")
    }

    private static func metricKey(_ adjust: MetricAdjust) -> String {
        "\(adjust.isPercent ? "%" : "px"):\(adjust.amount)"
    }

    private static func variationKey(_ variations: [FontVariation]) -> String {
        variations
            .map { "\($0.id)=\(String(format: "%.4f", $0.value))" }
            .joined(separator: ",")
    }

    private static func styleKey(_ style: FontStyleOption) -> String {
        switch style {
        case .default: return "default"
        case .disabled: return "false"
        case .name(let value): return "name:\(value)"
        }
    }

    func font(for variant: TerminalFontVariant) -> CTFont {
        switch variant {
        case .regular: return regular
        case .bold: return bold
        case .italic: return italic
        case .boldItalic: return boldItalic
        }
    }

    static func containsPrivateUse(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if (0xE000...0xF8FF).contains(v) || (0xF0000...0xFFFFD).contains(v) || (0x100000...0x10FFFD).contains(v) {
                return true
            }
        }
        return false
    }

    private static func featurePairs(from features: [String]) -> [(tag: String, value: Int)] {
        // Ghostty enables ligatures by default; explicit user entries override.
        var result: [(tag: String, value: Int)] = [("liga", 1)]
        for raw in features {
            var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty { continue }
            var parameter = 1
            if value.hasPrefix("+") {
                value.removeFirst()
                value = value.trimmingCharacters(in: .whitespaces)
            } else if value.hasPrefix("-") {
                value.removeFirst()
                value = value.trimmingCharacters(in: .whitespaces)
                parameter = 0
            }
            if let separator = value.firstIndex(where: { $0 == "=" || $0 == ":" }) {
                let paramText = value[value.index(after: separator)...].trimmingCharacters(in: .whitespaces)
                if let parsed = Int(paramText) { parameter = parsed }
                value = value[..<separator].trimmingCharacters(in: .whitespaces)
            }
            let tag = value.lowercased()
            guard tag.count == 4,
                  tag.unicodeScalars.allSatisfy({ $0.value >= 0x20 && $0.value <= 0x7E })
            else { continue }
            result.removeAll { $0.tag == tag }
            result.append((tag, parameter))
        }
        return result
    }

    static func featureAttributes(_ pairs: [(tag: String, value: Int)]) -> CFDictionary? {
        guard !pairs.isEmpty else { return nil }
        let entries: [[String: Any]] = pairs.map { pair in
            [
                kCTFontOpenTypeFeatureTag as String: pair.tag,
                kCTFontOpenTypeFeatureValue as String: NSNumber(value: pair.value),
            ]
        }
        return [kCTFontFeatureSettingsAttribute as String: entries] as CFDictionary
    }

    static func applyFeatures(_ ctFont: CTFont, attributes: CFDictionary?) -> CTFont {
        guard let attributes else { return ctFont }
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes)
        return CTFontCreateCopyWithAttributes(ctFont, 0, nil, descriptor)
    }

    static func variationIdentifier(_ id: String) -> Int32? {
        let scalars = Array(id.unicodeScalars)
        guard scalars.count == 4 else { return nil }
        var value: UInt32 = 0
        for scalar in scalars {
            value = (value << 8) | (scalar.value & 0xFF)
        }
        return Int32(bitPattern: value)
    }

    /// Applies `font-variation` axes to a face via CoreText's variation
    /// attribute. Unknown axes are ignored by CoreText, matching Ghostty.
    static func applyVariations(_ ctFont: CTFont, variations: [FontVariation]) -> CTFont {
        guard !variations.isEmpty else { return ctFont }
        var descriptor = CTFontCopyFontDescriptor(ctFont)
        for variation in variations {
            guard let identifier = variationIdentifier(variation.id) else { continue }
            let key = NSNumber(value: identifier)
            descriptor = CTFontDescriptorCreateCopyWithVariation(
                descriptor,
                key,
                CGFloat(variation.value)
            )
        }
        return CTFontCreateCopyWithAttributes(ctFont, 0, nil, descriptor)
    }

    static func findFamilyFont(family: String, size: CGFloat, bold: Bool, italic: Bool) -> NSFont? {
        let fam = family.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !fam.isEmpty, fam.lowercased() != "sf mono" else { return nil }
        var traits: NSFontTraitMask = []
        if bold { traits.insert(.boldFontMask) }
        if italic { traits.insert(.italicFontMask) }
        if let matched = NSFontManager.shared.font(withFamily: fam, traits: traits, weight: bold ? 9 : 5, size: size) {
            return matched
        }
        if let named = NSFont(name: fam, size: size) {
            var font = named
            let existing = NSFontManager.shared.traits(of: font)
            if bold && !existing.contains(.boldFontMask) {
                font = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
            }
            if italic && !existing.contains(.italicFontMask) {
                font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
            }
            return font
        }
        return nil
    }

    static func hasFamily(_ family: String) -> Bool {
        let fam = family.trimmingCharacters(in: .whitespacesAndNewlines)
        if fam.isEmpty || fam.lowercased() == "sf mono" { return true }
        if NSFontManager.shared.availableMembers(ofFontFamily: fam) != nil { return true }
        return NSFont(name: fam, size: 12) != nil
    }

    /// Native (non-synthesized) face lookup for a family and style traits.
    static func nativeFamilyFont(family: String, size: CGFloat, bold: Bool, italic: Bool) -> NSFont? {
        let fam = family.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !fam.isEmpty, fam.lowercased() != "sf mono" else { return nil }
        var traits: NSFontTraitMask = []
        if bold { traits.insert(.boldFontMask) }
        if italic { traits.insert(.italicFontMask) }
        guard let matched = NSFontManager.shared.font(
            withFamily: fam,
            traits: traits,
            weight: bold ? 9 : 5,
            size: size
        ) else { return nil }
        let actual = NSFontManager.shared.traits(of: matched)
        if bold && !actual.contains(.boldFontMask) { return nil }
        if italic && !actual.contains(.italicFontMask) { return nil }
        return matched
    }

    /// Looks up a face by the font's own style name (e.g. "Heavy"), matching
    /// the member's face name first and its PostScript name second.
    static func namedStyleFont(family: String, styleName: String, size: CGFloat) -> NSFont? {
        let fam = family.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = styleName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !fam.isEmpty, fam.lowercased() != "sf mono", !target.isEmpty else { return nil }
        guard let members = NSFontManager.shared.availableMembers(ofFontFamily: fam) else { return nil }
        let lower = target.lowercased()
        let member = members.first { ($0.count > 1 && ($0[1] as? String)?.lowercased() == lower) }
            ?? members.first { ($0[0] as? String)?.lowercased() == lower }
        guard let member, let postScript = member[0] as? String else { return nil }
        return NSFont(name: postScript, size: size)
    }

    static func resolveVariantFont(
        variant: TerminalFontVariant,
        regularBase: NSFont,
        regularFamily: String,
        configuredFamily: String,
        style: FontStyleOption,
        size: CGFloat,
        synthetic: FontSyntheticStyle,
        variations: [FontVariation] = []
    ) -> NSFont {
        guard variant != .regular else { return regularBase }
        if style.isDisabled { return regularBase }
        let bold = variant == .bold || variant == .boldItalic
        let italic = variant == .italic || variant == .boldItalic
        let syntheticAllowed: Bool
        switch variant {
        case .regular: syntheticAllowed = true
        case .bold: syntheticAllowed = synthetic.bold
        case .italic: syntheticAllowed = synthetic.italic
        case .boldItalic: syntheticAllowed = synthetic.boldItalic
        }

        let requested = configuredFamily.trimmingCharacters(in: .whitespacesAndNewlines)
        let family = requested.isEmpty ? regularFamily : requested
        let effectiveFamily = hasFamily(family) ? family : regularFamily
        let systemFamily = effectiveFamily.trimmingCharacters(in: .whitespaces).isEmpty
            || effectiveFamily.lowercased() == "sf mono"

        if let styleName = style.styleName,
           let named = namedStyleFont(family: effectiveFamily, styleName: styleName, size: size)
        {
            return named
        }

        if systemFamily {
            if bold {
                let boldFont = NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
                if italic {
                    guard syntheticAllowed else { return regularBase }
                    return NSFontManager.shared.convert(boldFont, toHaveTrait: .italicFontMask)
                }
                return boldFont
            }
            if italic {
                guard syntheticAllowed else { return regularBase }
                let regularFont = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
                return NSFontManager.shared.convert(regularFont, toHaveTrait: .italicFontMask)
            }
            return regularBase
        }

        if let native = nativeFamilyFont(family: effectiveFamily, size: size, bold: bold, italic: italic) {
            return native
        }
        if !variations.isEmpty {
            // Ghostty retries style discovery without stylistic bits so a
            // variable font can supply the style through its axes.
            if let familyRegular = nativeFamilyFont(family: effectiveFamily, size: size, bold: false, italic: false) {
                return familyRegular
            }
        }
        guard syntheticAllowed else { return regularBase }
        let familyRegular = nativeFamilyFont(family: effectiveFamily, size: size, bold: false, italic: false) ?? regularBase
        if bold && italic {
            if let nativeBold = nativeFamilyFont(family: effectiveFamily, size: size, bold: true, italic: false) {
                return NSFontManager.shared.convert(nativeBold, toHaveTrait: .italicFontMask)
            }
            if let nativeItalic = nativeFamilyFont(family: effectiveFamily, size: size, bold: false, italic: true) {
                return NSFontManager.shared.convert(nativeItalic, toHaveTrait: .boldFontMask)
            }
            let both = NSFontManager.shared.convert(familyRegular, toHaveTrait: .boldFontMask)
            return NSFontManager.shared.convert(both, toHaveTrait: .italicFontMask)
        }
        if bold {
            return NSFontManager.shared.convert(familyRegular, toHaveTrait: .boldFontMask)
        }
        if italic {
            return NSFontManager.shared.convert(familyRegular, toHaveTrait: .italicFontMask)
        }
        return regularBase
    }

    private static func resolveFont(family: String, size: CGFloat, bold: Bool, italic: Bool) -> NSFont {
        let fam = family.trimmingCharacters(in: .whitespacesAndNewlines)
        if fam.isEmpty || fam.lowercased() == "sf mono" {
            let base = NSFont.monospacedSystemFont(ofSize: size, weight: bold ? .bold : .regular)
            if italic {
                return NSFontManager.shared.convert(base, toHaveTrait: .italicFontMask)
            }
            return base
        }
        if let found = findFamilyFont(family: fam, size: size, bold: bold, italic: italic) {
            return found
        }
        let fallback = NSFont.monospacedSystemFont(ofSize: size, weight: bold ? .bold : .regular)
        if italic {
            return NSFontManager.shared.convert(fallback, toHaveTrait: .italicFontMask)
        }
        return fallback
    }

    private static func maxPrintableASCIIAdvance(_ font: CTFont) -> CGFloat {
        var chars = [UniChar](0x21...0x7E)
        var glyphs = [CGGlyph](repeating: 0, count: chars.count)
        guard CTFontGetGlyphsForCharacters(font, &chars, &glyphs, chars.count) else { return 0 }
        var advances = [CGSize](repeating: .zero, count: chars.count)
        CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphs, &advances, chars.count)
        var maxWidth: CGFloat = 0
        for advance in advances where advance.width > maxWidth {
            maxWidth = advance.width
        }
        return maxWidth
    }

    private static func locateBundledNerdFont() -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("Fonts/SymbolsNerdFont-Regular.ttf"))
        }
        var cur = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        for _ in 0..<6 {
            candidates.append(cur.appendingPathComponent("src/Gui/Assets/Fonts/SymbolsNerdFont-Regular.ttf"))
            let parent = cur.deletingLastPathComponent()
            if parent.path == cur.path { break }
            cur = parent
        }
        if let execURL = Bundle.main.executableURL {
            var walk = execURL.deletingLastPathComponent()
            for _ in 0..<6 {
                candidates.append(walk.appendingPathComponent("src/Gui/Assets/Fonts/SymbolsNerdFont-Regular.ttf"))
                let parent = walk.deletingLastPathComponent()
                if parent.path == walk.path { break }
                walk = parent
            }
        }
        for url in candidates where fm.fileExists(atPath: url.path) {
            return url
        }
        return nil
    }
}

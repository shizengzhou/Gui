import AppKit
import CoreText
import Foundation

struct TerminalFontSelection {
    let font: CTFont
    let key: String
    let isNerd: Bool
}

/// Ordered font faces per style with codepoint coverage resolution.
/// Mirrors Ghostty's font collection: primary faces, configured fallback
/// families, bundled Nerd Font icons, and CoreText system fallback lookup.
final class TerminalFontCollection {
    final class Face {
        let key: String
        let family: String
        let font: CTFont
        let isNerd: Bool
        private var coverage: [UInt32: Bool] = [:]

        init(font: CTFont, family: String, isNerd: Bool) {
            self.font = font
            self.family = family
            self.isNerd = isNerd
            let ps = CTFontCopyPostScriptName(font) as String
            let size = CTFontGetSize(font)
            let traits = CTFontGetSymbolicTraits(font).rawValue
            self.key = "\(ps)|\(String(format: "%.3f", size))|\(traits)"
        }

        func covers(_ scalar: UnicodeScalar) -> Bool {
            let cp = scalar.value
            if let cached = coverage[cp] { return cached }
            let result = Self.fontCovers(font, scalar: scalar)
            coverage[cp] = result
            return result
        }

        private static func fontCovers(_ font: CTFont, scalar: UnicodeScalar) -> Bool {
            let units = Array(String(scalar).utf16)
            guard !units.isEmpty else { return true }
            var glyphs = [CGGlyph](repeating: 0, count: units.count)
            let ok = units.withUnsafeBufferPointer { unitBuf in
                glyphs.withUnsafeMutableBufferPointer { glyphBuf in
                    CTFontGetGlyphsForCharacters(font, unitBuf.baseAddress!, glyphBuf.baseAddress!, unitBuf.count)
                }
            }
            guard ok else { return false }
            if units.count == 2 {
                return glyphs[0] != 0 && glyphs[1] == 0
            }
            return glyphs[0] != 0
        }
    }

    private let primary: [TerminalFontVariant: Face]
    private let fallbacks: [TerminalFontVariant: [Face]]
    private let nerdFace: Face?
    private let primaryRegularFont: CTFont
    private let codepointMap: [FontCodepointMapEntry]
    private let sizePx: CGFloat
    private let featureAttributes: CFDictionary?
    private let regularVariations: [FontVariation]
    private let syntheticStyle: FontSyntheticStyle
    private var dynamicFaces: [String: Face?] = [:]
    private var mappedFaces: [String: Face?] = [:]

    init(
        config: GuiConfig,
        sizePx: CGFloat,
        featureAttributes: CFDictionary?,
        primaryFonts: [TerminalFontVariant: CTFont],
        primaryRegular: CTFont
    ) {
        var primaryMap: [TerminalFontVariant: Face] = [:]
        for variant in TerminalFontVariant.allCases {
            if let font = primaryFonts[variant] {
                primaryMap[variant] = Face(
                    font: font,
                    family: config.effectiveFontFamily,
                    isNerd: false
                )
            }
        }
        self.primary = primaryMap
        self.primaryRegularFont = primaryRegular
        self.codepointMap = config.fontCodepointMap
        self.sizePx = sizePx
        self.featureAttributes = featureAttributes
        self.regularVariations = config.fontVariations
        self.syntheticStyle = config.fontSyntheticStyle

        var fallbackMap: [TerminalFontVariant: [Face]] = [:]
        let fallbackFamilies = config.fontFallbackFamilies
        if !fallbackFamilies.isEmpty {
            for variant in TerminalFontVariant.allCases {
                var faces: [Face] = []
                var seen: Set<String> = []
                for family in fallbackFamilies {
                    guard let font = Self.makeFallbackFont(
                        family: family,
                        variant: variant,
                        sizePx: sizePx,
                        featureAttributes: featureAttributes,
                        variations: config.fontVariations,
                        primaryRegular: primaryRegular,
                        synthetic: syntheticStyle
                    ) else { continue }
                    let face = Face(font: font, family: family, isNerd: false)
                    if seen.insert(face.key).inserted {
                        faces.append(face)
                    }
                }
                fallbackMap[variant] = faces
            }
        }
        self.fallbacks = fallbackMap

        if let nerd = TerminalFontSet.registeredNerdFont {
            let raw = CTFontCreateWithFontDescriptor(nerd.descriptor, sizePx, nil)
            let featured = TerminalFontSet.applyFeatures(raw, attributes: featureAttributes)
            self.nerdFace = Face(font: featured, family: "Symbols Nerd Font", isNerd: true)
        } else {
            self.nerdFace = nil
        }
    }

    /// Resolve a `font-codepoint-map` override. Ghostty applies codepoint
    /// overrides before sprites and normal face lookup, using a regular face
    /// from the configured family with the standard fallback size adjustment.
    func resolveCodepointOverride(text: String) -> TerminalFontSelection? {
        guard !codepointMap.isEmpty else { return nil }
        for scalar in text.unicodeScalars where !Self.isIgnoredScalar(scalar) {
            guard let family = FontCodepointMapParser.family(for: scalar.value, in: codepointMap) else {
                continue
            }
            guard let face = mappedFace(family: family), faceCoversAll(face, text: text) else { continue }
            return selection(face)
        }
        return nil
    }

    private func mappedFace(family: String) -> Face? {
        let trimmed = family.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let cached = mappedFaces[trimmed] { return cached }
        var face: Face?
        if let font = Self.makeFallbackFont(
            family: trimmed,
            variant: .regular,
            sizePx: sizePx,
            featureAttributes: featureAttributes,
            variations: regularVariations,
            primaryRegular: primaryRegularFont,
            synthetic: syntheticStyle
        ) {
            face = Face(font: font, family: trimmed, isNerd: false)
        }
        if mappedFaces.count >= 64 {
            mappedFaces.removeAll(keepingCapacity: true)
        }
        mappedFaces[trimmed] = face
        return face
    }

    /// Resolve the face to use for a cell's text in the requested style.
    /// Returns nil when only CoreText's own fallback can supply the glyphs.
    func resolve(text: String, variant: TerminalFontVariant) -> TerminalFontSelection? {
        guard !text.isEmpty else { return nil }

        if let face = primary[variant], faceCoversAll(face, text: text) {
            return selection(face)
        }
        if let list = fallbacks[variant] {
            for face in list where faceCoversAll(face, text: text) {
                return selection(face)
            }
        }
        if variant != .regular {
            if let face = primary[.regular], faceCoversAll(face, text: text) {
                return selection(face)
            }
            if let list = fallbacks[.regular] {
                for face in list where faceCoversAll(face, text: text) {
                    return selection(face)
                }
            }
        }
        if let nerd = nerdFace, faceCoversAll(nerd, text: text) {
            return selection(nerd)
        }

        // System fallback discovery: CoreText picks a font for this text,
        // which we cache as a dynamic face so glyphs use a concrete face.
        if let system = systemFallbackFace(for: text), faceCoversAll(system, text: text) {
            return selection(system)
        }
        return nil
    }

    private func selection(_ face: Face) -> TerminalFontSelection {
        TerminalFontSelection(font: face.font, key: face.key, isNerd: face.isNerd)
    }

    private func faceCoversAll(_ face: Face, text: String) -> Bool {
        var sawScalar = false
        for scalar in text.unicodeScalars {
            if Self.isIgnoredScalar(scalar) { continue }
            sawScalar = true
            if !face.covers(scalar) { return false }
        }
        return sawScalar || !text.isEmpty
    }

    private static func isIgnoredScalar(_ scalar: UnicodeScalar) -> Bool {
        let v = scalar.value
        if v == 0x200D { return true } // ZWJ
        if (0xFE00...0xFE0F).contains(v) { return true }
        if (0xE0100...0xE01EF).contains(v) { return true }
        return false
    }

    private func systemFallbackFace(for text: String) -> Face? {
        let cfString = text as CFString
        let cacheKey = "\(cfString)"
        if let cached = dynamicFaces[cacheKey] {
            return cached
        }
        let range = CFRange(location: 0, length: CFStringGetLength(cfString))
        let candidate = CTFontCreateForString(primaryRegularFont, cfString, range)
        let psName = CTFontCopyPostScriptName(candidate) as String
        if psName.hasPrefix("LastResort") {
            dynamicFaces[cacheKey] = Face?.none
            return nil
        }
        if dynamicFaces.count > 512 {
            dynamicFaces.removeAll(keepingCapacity: true)
        }
        let face = Face(font: candidate, family: CTFontCopyFamilyName(candidate) as String, isNerd: false)
        dynamicFaces[cacheKey] = face
        return face
    }

    private static func makeFallbackFont(
        family: String,
        variant: TerminalFontVariant,
        sizePx: CGFloat,
        featureAttributes: CFDictionary?,
        variations: [FontVariation],
        primaryRegular: CTFont,
        synthetic: FontSyntheticStyle
    ) -> CTFont? {
        let bold = variant == .bold || variant == .boldItalic
        let italic = variant == .italic || variant == .boldItalic
        let base = TerminalFontSet.nativeFamilyFont(family: family, size: sizePx, bold: false, italic: false)
            ?? TerminalFontSet.findFamilyFont(family: family, size: sizePx, bold: false, italic: false)
            ?? TerminalFontSet.findFamilyFont(family: family, size: sizePx, bold: bold, italic: italic)
        guard let base else { return nil }

        var nsFont = base
        if variant != .regular {
            if let exact = TerminalFontSet.nativeFamilyFont(family: family, size: sizePx, bold: bold, italic: italic) {
                nsFont = exact
            } else {
                let allowed: Bool
                switch variant {
                case .regular: allowed = true
                case .bold: allowed = synthetic.bold
                case .italic: allowed = synthetic.italic
                case .boldItalic: allowed = synthetic.boldItalic
                }
                if allowed {
                    var converted = base
                    let existing = NSFontManager.shared.traits(of: converted)
                    if bold && !existing.contains(.boldFontMask) {
                        converted = NSFontManager.shared.convert(converted, toHaveTrait: .boldFontMask)
                    }
                    if italic && !existing.contains(.italicFontMask) {
                        converted = NSFontManager.shared.convert(converted, toHaveTrait: .italicFontMask)
                    }
                    nsFont = converted
                }
            }
        }

        var ctFont = nsFont as CTFont
        let scale = fallbackScale(primary: primaryRegular, face: ctFont)
        if abs(scale - 1.0) > 0.005 {
            ctFont = CTFontCreateCopyWithAttributes(ctFont, sizePx * scale, nil, nil)
        }
        return TerminalFontSet.applyVariations(
            TerminalFontSet.applyFeatures(ctFont, attributes: featureAttributes),
            variations: variations
        )
    }

    private static func fallbackScale(primary: CTFont, face: CTFont) -> CGFloat {
        if let target = advanceWidth(of: "水", font: primary),
           let candidate = advanceWidth(of: "水", font: face), candidate > 0
        {
            return clampScale(target / candidate)
        }
        let primaryCap = CTFontGetCapHeight(primary)
        let faceCap = CTFontGetCapHeight(face)
        if primaryCap > 0, faceCap > 0 {
            return clampScale(primaryCap / faceCap)
        }
        let primaryX = CTFontGetXHeight(primary)
        let faceX = CTFontGetXHeight(face)
        if primaryX > 0, faceX > 0 {
            return clampScale(primaryX / faceX)
        }
        return 1.0
    }

    private static func clampScale(_ value: CGFloat) -> CGFloat {
        max(0.5, min(2.0, value))
    }

    private static func advanceWidth(of text: String, font: CTFont) -> CGFloat? {
        let units = Array(text.utf16)
        guard !units.isEmpty else { return nil }
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        let ok = units.withUnsafeBufferPointer { unitBuf in
            glyphs.withUnsafeMutableBufferPointer { glyphBuf in
                CTFontGetGlyphsForCharacters(font, unitBuf.baseAddress!, glyphBuf.baseAddress!, unitBuf.count)
            }
        }
        guard ok, glyphs[0] != 0 else { return nil }
        var advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphs, &advance, 1)
        return advance.width > 0 ? advance.width : nil
    }
}

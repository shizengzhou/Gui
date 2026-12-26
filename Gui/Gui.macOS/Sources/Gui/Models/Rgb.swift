import AppKit
import GhosttyVt
import SwiftUI

public struct Rgb: Equatable, Hashable, Sendable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8

    public init(_ r: UInt8, _ g: UInt8, _ b: UInt8) {
        self.r = r
        self.g = g
        self.b = b
    }

    public var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(r) / 255.0, green: CGFloat(g) / 255.0, blue: CGFloat(b) / 255.0, alpha: 1.0)
    }

    public var swiftUIColor: Color {
        Color(.sRGB, red: Double(r) / 255.0, green: Double(g) / 255.0, blue: Double(b) / 255.0, opacity: 1.0)
    }

    public var hexString: String {
        String(format: "#%02x%02x%02x", r, g, b)
    }

    public static func parse(_ text: String) -> Rgb? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var out = GhosttyColorRgb()
        let parsed = trimmed.withCString { ptr in
            ghostty_color_parse(ptr, trimmed.utf8.count, &out) == GHOSTTY_SUCCESS
        }
        if parsed {
            return Rgb(out.r, out.g, out.b)
        }

        // Keep the legacy #RGB/#RRGGBB/#RRGGBBAA shapes the theme files already use.
        var hex = trimmed
        if hex.first == "#" { hex.removeFirst() }
        switch hex.count {
        case 3:
            guard let v = UInt16(hex, radix: 16) else { return nil }
            return Rgb(
                UInt8((v >> 8) & 0xF) * 17,
                UInt8((v >> 4) & 0xF) * 17,
                UInt8(v & 0xF) * 17
            )
        case 6:
            guard let v = UInt32(hex, radix: 16) else { return nil }
            return Rgb(UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF))
        case 8:
            guard let v = UInt32(hex, radix: 16) else { return nil }
            return Rgb(UInt8((v >> 24) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF))
        default:
            return nil
        }
    }
}


/// Ghostty's `TerminalColor`: a fixed RGB color, or the cell's own foreground
/// / background. Used by the search highlight colors.
public enum TerminalColorChoice: Equatable, Hashable, Sendable {
    case color(Rgb)
    case cellForeground
    case cellBackground

    public static func parse(_ text: String) -> TerminalColorChoice? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        switch trimmed.lowercased() {
        case "cell-foreground": return .cellForeground
        case "cell-background": return .cellBackground
        default:
            guard let rgb = Rgb.parse(trimmed) else { return nil }
            return .color(rgb)
        }
    }

    public func resolve(cellForeground: Rgb, cellBackground: Rgb) -> Rgb {
        switch self {
        case .color(let rgb): return rgb
        case .cellForeground: return cellForeground
        case .cellBackground: return cellBackground
        }
    }
}

public struct Rgba: Equatable, Hashable, Sendable {
    public var a: UInt8
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8

    public init(_ a: UInt8, _ r: UInt8, _ g: UInt8, _ b: UInt8) {
        self.a = a
        self.r = r
        self.g = g
        self.b = b
    }

    public var nsColor: NSColor {
        NSColor(
            srgbRed: CGFloat(r) / 255.0,
            green: CGFloat(g) / 255.0,
            blue: CGFloat(b) / 255.0,
            alpha: CGFloat(a) / 255.0
        )
    }

    public var swiftUIColor: Color {
        Color(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }

    public func withAlpha(_ opacity: Double) -> Color {
        Color(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: max(0, min(1, opacity))
        )
    }
}

public enum Contrast {
    public static func relativeLuminance(_ c: Rgb) -> Double {
        func linear(_ channel: UInt8) -> Double {
            let s = Double(channel) / 255.0
            return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    public static func ratio(_ a: Rgb, _ b: Rgb) -> Double {
        let la = relativeLuminance(a)
        let lb = relativeLuminance(b)
        let hi = max(la, lb)
        let lo = min(la, lb)
        return (hi + 0.05) / (lo + 0.05)
    }

    public static func enforce(fg: Rgb, bg: Rgb, minimum: Double) -> Rgb {
        guard minimum > 1.0, ratio(fg, bg) < minimum else { return fg }
        let bgLum = relativeLuminance(bg)
        let pole: Rgb = bgLum > 0.5 ? Rgb(0, 0, 0) : Rgb(255, 255, 255)
        if ratio(pole, bg) < minimum { return pole }

        var lo = 0.0
        var hi = 1.0
        for _ in 0..<8 {
            let mid = (lo + hi) * 0.5
            let candidate = ThemeTokens.mixRgb(from: fg, to: pole, amount: mid)
            if ratio(candidate, bg) >= minimum {
                hi = mid
            } else {
                lo = mid
            }
        }
        return ThemeTokens.mixRgb(from: fg, to: pole, amount: hi)
    }
}

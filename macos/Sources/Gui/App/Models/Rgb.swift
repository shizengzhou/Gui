import AppKit
import GuiCoreFFI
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
        return GuiCoreBridge.parseColor(trimmed)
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
        let linear = GuiCoreBridge.contrastLuminance(c)
        return linear
    }

    public static func ratio(_ a: Rgb, _ b: Rgb) -> Double {
        GuiCoreBridge.contrastRatio(a, b)
    }

    public static func enforce(fg: Rgb, bg: Rgb, minimum: Double) -> Rgb {
        GuiCoreBridge.contrastEnforce(fg: fg, bg: bg, minimum: minimum)
    }
}

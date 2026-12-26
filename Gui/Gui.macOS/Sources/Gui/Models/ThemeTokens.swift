import SwiftUI

/// Exact port of Gui.Core/Theme/ThemeTokens.cs.
public struct ThemeTokens: Equatable, Sendable {
    public static let radiusPill: CGFloat = 2
    public static let radiusChip: CGFloat = 4
    public static let radiusControl: CGFloat = 4
    public static let radiusCard: CGFloat = 6
    public static let radiusSurface: CGFloat = 8

    public static let fontCaption: CGFloat = 10
    public static let fontSmall: CGFloat = 11
    public static let fontBody: CGFloat = 12
    public static let fontTitle: CGFloat = 13

    public var light: Bool
    public var windowLight: Bool
    public var terminal: TerminalTheme

    public init(light: Bool, windowLight: Bool, terminal: TerminalTheme) {
        self.light = light
        self.windowLight = windowLight
        self.terminal = terminal
    }

    public var windowChromeDiffers: Bool { windowLight != light }
    public var customTheme: Bool { terminal.custom }

    public static func perceivedLuminance(_ color: Rgb) -> Double {
        0.299 * (Double(color.r) / 255.0)
            + 0.587 * (Double(color.g) / 255.0)
            + 0.114 * (Double(color.b) / 255.0)
    }

    public static func mixRgb(from: Rgb, to: Rgb, amount: Double) -> Rgb {
        func blend(_ a: UInt8, _ b: UInt8, _ t: Double) -> UInt8 {
            let value = Double(a) + (Double(b) - Double(a)) * t
            return UInt8(max(0, min(255, Int(value + 0.5))))
        }
        return Rgb(blend(from.r, to.r, amount), blend(from.g, to.g, amount), blend(from.b, to.b, amount))
    }

    public func tone(_ amount: Double) -> Rgb {
        let pole = light ? Rgb(0, 0, 0) : Rgb(255, 255, 255)
        return Self.mixRgb(from: terminal.background, to: pole, amount: amount)
    }

    public static func tint(_ alpha: UInt8, _ color: Rgb) -> Rgba {
        Rgba(alpha, color.r, color.g, color.b)
    }

    public static func over(_ top: Rgba, _ bottom: Rgba) -> Rgba {
        let alpha = Double(top.a) / 255.0
        func blend(_ over: UInt8, _ under: UInt8, _ a: Double) -> UInt8 {
            let v = Double(under) + (Double(over) - Double(under)) * a
            return UInt8(max(0, min(255, Int(v + 0.5))))
        }
        return Rgba(
            255,
            blend(top.r, bottom.r, alpha),
            blend(top.g, bottom.g, alpha),
            blend(top.b, bottom.b, alpha)
        )
    }

    private func wash(_ bottom: Rgba, amount: Double) -> Rgba {
        let pole = light ? Rgb(0, 0, 0) : Rgb(255, 255, 255)
        let alpha = UInt8(max(0, min(255, Int(amount * 255.0 + 0.5))))
        return Self.over(Self.tint(alpha, pole), bottom)
    }

    // --- window backdrop ---
    public func windowMica() -> Rgba {
        if customTheme {
            return Self.tint(255, tone(light ? 0.06 : 0.18))
        }
        return light ? Rgba(255, 241, 244, 250) : Rgba(255, 45, 50, 67)
    }

    public func scrim() -> Rgba {
        if customTheme {
            let washColor = light ? Self.mixRgb(from: terminal.background, to: Rgb(255, 255, 255), amount: 0.04) : tone(0.06)
            return Self.tint(light ? 0x8C : 0x4D, washColor)
        }
        return light ? Rgba(0x8C, 249, 250, 253) : Rgba(0x4D, 20, 23, 31)
    }

    // --- content island & pane surface ---
    public func contentBg() -> Rgba {
        if customTheme {
            return Self.over(scrim(), windowMica())
        }
        return light ? Rgba(255, 245, 247, 252) : Rgba(255, 37, 42, 56)
    }

    public func termSurfaceRgb() -> Rgb {
        if terminal.custom || terminal.design {
            return terminal.background
        }
        return light ? Rgb(255, 255, 255) : Rgb(7, 9, 14)
    }

    public func termSurfaceBg() -> Rgba {
        let rgb = termSurfaceRgb()
        return Rgba(255, rgb.r, rgb.g, rgb.b)
    }

    // --- outlines ---
    public func stroke() -> Rgba {
        if customTheme {
            return Self.tint(light ? 0x17 : 0x1A, terminal.foreground)
        }
        return light ? Rgba(0x17, 0, 0, 0) : Rgba(0x1A, 255, 255, 255)
    }

    public func strokeStrong() -> Rgba {
        if customTheme {
            return Self.tint(light ? 0x29 : 0x2C, terminal.foreground)
        }
        return light ? Rgba(0x29, 0, 0, 0) : Rgba(0x2C, 255, 255, 255)
    }

    public func paneStroke() -> Rgba {
        if customTheme {
            return Self.tint(light ? 0x17 : 0x12, terminal.foreground)
        }
        return light ? Rgba(0x17, 0, 0, 0) : Rgba(0x12, 255, 255, 255)
    }

    public func paneStrokeHover() -> Rgba {
        if customTheme {
            return Self.tint(light ? 0x29 : 0x2C, terminal.foreground)
        }
        return light ? Rgba(0x29, 0, 0, 0) : Rgba(0x2C, 255, 255, 255)
    }

    public func panelStroke() -> Rgba {
        if customTheme {
            return Self.tint(light ? 0x17 : 0x1A, terminal.foreground)
        }
        return Self.tint(light ? 0x17 : 0x1A, light ? Rgb(0, 0, 0) : Rgb(255, 255, 255))
    }

    // --- text ---
    public func textStrongFor(_ lightTheme: Bool) -> Rgba {
        if customTheme { return Self.tint(255, terminal.foreground) }
        return lightTheme ? Rgba(255, 27, 28, 32) : Rgba(255, 245, 245, 247)
    }

    public func textBodyFor(_ lightTheme: Bool) -> Rgba {
        if customTheme { return Self.tint(lightTheme ? 0xA8 : 0xAD, terminal.foreground) }
        return lightTheme ? Rgba(0xA8, 0, 0, 0) : Rgba(0xAD, 255, 255, 255)
    }

    public func textFaintFor(_ lightTheme: Bool) -> Rgba {
        if customTheme { return Self.tint(lightTheme ? 0x94 : 0x80, terminal.foreground) }
        return lightTheme ? Rgba(0x94, 0, 0, 0) : Rgba(0x80, 255, 255, 255)
    }

    public func chipHoverFor(_ lightTheme: Bool) -> Rgba {
        if customTheme { return Self.tint(lightTheme ? 0x14 : 0x1A, terminal.foreground) }
        return lightTheme ? Rgba(0x14, 0, 0, 0) : Rgba(0x1A, 255, 255, 255)
    }

    public func textStrong() -> Rgba { textStrongFor(light) }
    public func textBody() -> Rgba { textBodyFor(light) }
    public func textFaint() -> Rgba { textFaintFor(light) }
    public func chipHover() -> Rgba { chipHoverFor(light) }

    // --- chrome ---
    public func chromeTextStrong() -> Rgba { textStrongFor(windowLight) }
    public func chromeTextBody() -> Rgba { textBodyFor(windowLight) }
    public func chromeChipHover() -> Rgba { chipHoverFor(windowLight) }

    public func chromeCloseButtonHover() -> Rgba {
        if customTheme { return Self.tint(windowLight ? 0x1A : 0x24, terminal.foreground) }
        return windowLight ? Rgba(0x1A, 0, 0, 0) : Rgba(0x24, 255, 255, 255)
    }

    public func chromeStroke() -> Rgba {
        if customTheme { return Self.tint(windowLight ? 0x17 : 0x1A, terminal.foreground) }
        return windowLight ? Rgba(0x17, 0, 0, 0) : Rgba(0x1A, 255, 255, 255)
    }

    public func chromeIconStrong() -> Rgba { neutralStrong(windowLight) }
    public func chromeIconBody() -> Rgba { neutralBody(windowLight) }
    public func chromeIconFaint() -> Rgba { neutralFaint(windowLight) }
    public func paneIconStrong() -> Rgba { neutralStrong(light) }
    public func paneIconFaint() -> Rgba { neutralFaint(light) }

    private func neutralStrong(_ l: Bool) -> Rgba { l ? Rgba(255, 27, 28, 32) : Rgba(255, 245, 245, 247) }
    private func neutralBody(_ l: Bool) -> Rgba { l ? Rgba(0xA8, 0, 0, 0) : Rgba(0xAD, 255, 255, 255) }
    private func neutralFaint(_ l: Bool) -> Rgba { l ? Rgba(0x94, 0, 0, 0) : Rgba(0x80, 255, 255, 255) }

    public func chromeHeaderFill() -> Rgba {
        if !windowChromeDiffers { return Rgba(0, 0, 0, 0) }
        return windowLight ? Rgba(255, 245, 247, 252) : Rgba(255, 37, 41, 52)
    }

    // --- accent & status ---
    public func accentRgb() -> Rgb {
        let normal = terminal.palette[4]
        let bright = terminal.palette[12]
        let bg = Self.perceivedLuminance(terminal.background)
        let normalDist = abs(Self.perceivedLuminance(normal) - bg)
        let brightDist = abs(Self.perceivedLuminance(bright) - bg)
        return normalDist >= brightDist ? normal : bright
    }

    public func accent() -> Rgba {
        if customTheme { return Self.tint(255, accentRgb()) }
        return light ? Rgba(255, 0, 95, 184) : Rgba(255, 96, 205, 255)
    }

    public func accentSoft() -> Rgba {
        if customTheme { return Self.tint(light ? 0x1A : 0x21, accentRgb()) }
        return light ? Rgba(0x1A, 0, 95, 184) : Rgba(0x21, 96, 205, 255)
    }

    public func accentStroke() -> Rgba {
        if customTheme { return Self.tint(light ? 0x3D : 0x4D, accentRgb()) }
        return light ? Rgba(0x3D, 0, 95, 184) : Rgba(0x4D, 96, 205, 255)
    }

    public func warning() -> Rgba { Rgba(255, 0x9D, 0x5D, 0x00) }
    public func danger() -> Rgba { Rgba(255, 0xC4, 0x2B, 0x1C) }

    public func programStatusColor(_ state: ProgramState) -> Rgba {
        switch state {
        case .working: return accent()
        case .blocked: return Rgba(255, 0xC2, 0x7C, 0x0E)
        case .error: return Rgba(255, 0xC4, 0x2B, 0x1C)
        case .done: return Rgba(255, 0x0F, 0x7B, 0x0F)
        case .idle: return textFaint()
        }
    }

    // --- settings surface ramp ---
    public func settingsCardFill() -> Rgba { wash(termSurfaceBg(), amount: light ? 0.03 : 0.05) }
    public func settingsFieldFill() -> Rgba { wash(settingsCardFill(), amount: light ? 0.04 : 0.06) }
    public func settingsFieldHover() -> Rgba { wash(settingsFieldFill(), amount: light ? 0.04 : 0.06) }
    public func settingsRailFieldFill() -> Rgba { wash(contentBg(), amount: light ? 0.05 : 0.08) }
    public func settingsRailFieldHover() -> Rgba { wash(settingsRailFieldFill(), amount: light ? 0.05 : 0.06) }
    public func cardHover() -> Rgba { Self.over(chipHover(), settingsCardFill()) }

    // --- command palette ---
    public func paletteBg() -> Rgba {
        if customTheme {
            return Self.tint(light ? 247 : 245, tone(light ? 0.02 : 0.11))
        }
        return light ? Rgba(247, 252, 252, 254) : Rgba(245, 32, 33, 38)
    }
}

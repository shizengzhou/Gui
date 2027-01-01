import GuiCoreFFI
import SwiftUI

/// Design tokens evaluated by Gui.Core/Theme/ThemeTokens.cs through the C ABI bridge.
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

    private var coreState: GuiThemeState {
        GuiCoreBridge.themeState(light: light, windowLight: windowLight, terminal: terminal)
    }

    private func token(_ id: Int32, argInt: Int32 = 0, argDouble: Double = 0) -> Rgba {
        GuiCoreBridge.tokenRgba(id, state: coreState, argInt: argInt, argDouble: argDouble)
    }

    private func tokenRgb(_ id: Int32, argInt: Int32 = 0, argDouble: Double = 0) -> Rgb {
        GuiCoreBridge.tokenRgb(id, state: coreState, argInt: argInt, argDouble: argDouble)
    }

    public static func perceivedLuminance(_ color: Rgb) -> Double {
        GuiCoreBridge.perceivedLuminance(color)
    }

    public static func mixRgb(from: Rgb, to: Rgb, amount: Double) -> Rgb {
        GuiCoreBridge.mixRgb(from: from, to: to, amount: amount)
    }

    public func tone(_ amount: Double) -> Rgb {
        tokenRgb(47, argDouble: amount)
    }

    public static func tint(_ alpha: UInt8, _ color: Rgb) -> Rgba {
        GuiCoreBridge.tint(alpha, color)
    }

    public static func over(_ top: Rgba, _ bottom: Rgba) -> Rgba {
        GuiCoreBridge.over(top, bottom)
    }

    // --- window backdrop ---
    public func windowMica() -> Rgba { token(0) }
    public func scrim() -> Rgba { token(1) }

    // --- content island & pane surface ---
    public func contentBg() -> Rgba { token(2) }
    public func termSurfaceRgb() -> Rgb { tokenRgb(3) }
    public func termSurfaceBg() -> Rgba { token(4) }

    // --- outlines ---
    public func stroke() -> Rgba { token(5) }
    public func strokeStrong() -> Rgba { token(6) }
    public func paneStroke() -> Rgba { token(7) }
    public func paneStrokeHover() -> Rgba { token(8) }
    public func panelStroke() -> Rgba { token(9) }

    // --- text ---
    public func textStrongFor(_ lightTheme: Bool) -> Rgba { token(10, argInt: lightTheme ? 1 : 0) }
    public func textBodyFor(_ lightTheme: Bool) -> Rgba { token(11, argInt: lightTheme ? 1 : 0) }
    public func textFaintFor(_ lightTheme: Bool) -> Rgba { token(12, argInt: lightTheme ? 1 : 0) }
    public func chipHoverFor(_ lightTheme: Bool) -> Rgba { token(13, argInt: lightTheme ? 1 : 0) }

    public func textStrong() -> Rgba { token(14) }
    public func textBody() -> Rgba { token(15) }
    public func textFaint() -> Rgba { token(16) }
    public func chipHover() -> Rgba { token(17) }

    // --- chrome ---
    public func chromeTextStrong() -> Rgba { token(18) }
    public func chromeTextBody() -> Rgba { token(19) }
    public func chromeChipHover() -> Rgba { token(20) }
    public func chromeCloseButtonHover() -> Rgba { token(21) }
    public func chromeStroke() -> Rgba { token(22) }
    public func chromeIconStrong() -> Rgba { token(23) }
    public func chromeIconBody() -> Rgba { token(24) }
    public func chromeIconFaint() -> Rgba { token(25) }
    public func paneIconStrong() -> Rgba { token(26) }
    public func paneIconFaint() -> Rgba { token(27) }
    public func chromeHeaderFill() -> Rgba { token(28) }

    // --- accent & status ---
    public func accentRgb() -> Rgb { tokenRgb(29) }
    public func accent() -> Rgba { token(30) }
    public func accentSoft() -> Rgba { token(31) }
    public func accentStroke() -> Rgba { token(32) }
    public func warning() -> Rgba { token(33) }
    public func danger() -> Rgba { token(44) }

    public func programStatusColor(_ state: ProgramState) -> Rgba {
        token(34, argInt: Int32(state.rawValue))
    }

    // --- settings surface ramp ---
    public func settingsCardFill() -> Rgba { token(35) }
    public func settingsFieldFill() -> Rgba { token(36) }
    public func settingsFieldHover() -> Rgba { token(37) }
    public func settingsRailFieldFill() -> Rgba { token(38) }
    public func settingsRailFieldHover() -> Rgba { token(39) }
    public func cardHover() -> Rgba { token(40) }

    // --- command palette ---
    public func paletteBg() -> Rgba { token(41) }
}

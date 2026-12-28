import AppKit
import Foundation
import GhosttyVt

public struct MetricAdjust: Equatable, Sendable {
    public var isPercent: Bool
    public var amount: Double

    public static let zero = MetricAdjust(isPercent: false, amount: 0)

    public init(isPercent: Bool = false, amount: Double = 0) {
        self.isPercent = isPercent
        self.amount = amount
    }

    public var isZero: Bool { amount == 0 }

    public func delta(basis: CGFloat) -> CGFloat {
        if isPercent {
            return basis * CGFloat(amount) / 100.0
        }
        return CGFloat(amount)
    }

    public func apply(_ value: CGFloat) -> CGFloat {
        value + delta(basis: value)
    }

    public static func parse(_ text: String) -> MetricAdjust? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var body = trimmed
        let percent = body.hasSuffix("%")
        if percent { body.removeLast() }
        guard let amount = Double(body.trimmingCharacters(in: .whitespaces)) else { return nil }
        return MetricAdjust(isPercent: percent, amount: amount)
    }
}

public enum TabPlacement: String, CaseIterable, Sendable {
    case top
    case left
    case right

    public var isVertical: Bool { self != .top }
}

public enum TabBarVisibility: String, Sendable {
    case auto
    case always
    case never

    public func isVisible(tabCount: Int, placement: TabPlacement) -> Bool {
        switch self {
        case .auto: return placement.isVertical || tabCount > 1
        case .always: return true
        case .never: return false
        }
    }
}

public enum PaneHeaderMode: String, CaseIterable, Sendable {
    case show
    case hidden
}

public enum WindowThemeMode: String, CaseIterable, Sendable {
    case system
    case light
    case dark
}

public enum GuiLanguage: String, CaseIterable, Sendable {
    case auto
    case en
    case zhCN = "zh-CN"

    public var isChinese: Bool {
        switch self {
        case .zhCN: return true
        case .en: return false
        case .auto:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.lowercased().hasPrefix("zh")
        }
    }
}

public enum CursorStyleOption: String, CaseIterable, Sendable {
    case auto = ""
    case block
    case bar
    case underline
    case blockHollow = "block_hollow"
}

public enum AlphaBlending: String, CaseIterable, Sendable {
    case native
    case linear
    case linearCorrected = "linear-corrected"

    public var isLinear: Bool { self != .native }

    public var isCorrected: Bool { self == .linearCorrected }
}

public enum WindowColorspace: String, CaseIterable, Sendable {
    case srgb
    case displayP3 = "display-p3"
}

public enum CustomShaderAnimation: String, CaseIterable, Sendable {
    case off = "false"
    case focused = "true"
    case always

    public func isActive(isFocused: Bool) -> Bool {
        switch self {
        case .off: return false
        case .focused: return isFocused
        case .always: return true
        }
    }
}

public enum WindowPaddingBalance: String, CaseIterable, Sendable {
    case disabled = "false"
    case enabled = "true"
    case equal
}

public enum GraphemeWidthMethod: String, CaseIterable, Sendable {
    case legacy
    case unicode
}

public enum ClipboardReadPolicy: String, CaseIterable, Sendable {
    case ask
    case allow
    case deny
}

/// Ghostty's `macos-shortcuts` value. In Ghostty 1.4 this governs whether
/// macOS Shortcuts.app automations may control the app (the default is
/// `ask`); it does not hide menu shortcuts.
public enum MacShortcutsOption: String, CaseIterable, Sendable {
    case allow
    case deny
    case ask
}

public enum FontStyleOption: Equatable, Sendable {
    case `default`
    case disabled
    case name(String)

    public static func parse(_ value: String) -> FontStyleOption {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .default }
        switch trimmed.lowercased() {
        case "default": return .default
        case "false": return .disabled
        default: return .name(trimmed)
        }
    }

    public var styleName: String? {
        if case .name(let value) = self { return value }
        return nil
    }

    public var isDisabled: Bool { self == .disabled }
}

public struct FontVariation: Equatable, Sendable {
    public var id: String
    public var value: Double

    public init(id: String, value: Double) {
        self.id = id
        self.value = value
    }

    public static func parse(_ text: String) -> FontVariation? {
        guard let eq = text.firstIndex(of: "=") else { return nil }
        let key = text[..<eq].trimmingCharacters(in: .whitespaces)
        let rawValue = text[text.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        guard key.unicodeScalars.count == 4,
              key.unicodeScalars.allSatisfy({ $0.value >= 0x20 && $0.value <= 0x7E }),
              let value = Double(rawValue), value.isFinite
        else { return nil }
        return FontVariation(id: key, value: value)
    }
}

public struct FontSyntheticStyle: Equatable, Sendable {
    public var bold: Bool
    public var italic: Bool
    public var boldItalic: Bool

    public init(bold: Bool = true, italic: Bool = true, boldItalic: Bool = true) {
        self.bold = bold
        self.italic = italic
        self.boldItalic = boldItalic
    }

    public static func parse(_ value: String) -> FontSyntheticStyle {
        var style = FontSyntheticStyle()
        let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower == "true" { return style }
        if lower == "false" { return FontSyntheticStyle(bold: false, italic: false, boldItalic: false) }
        for raw in lower.split(separator: ",") {
            var token = raw.trimmingCharacters(in: .whitespaces)
            var enabled = true
            if token.hasPrefix("no-") {
                enabled = false
                token.removeFirst(3)
            }
            switch token {
            case "bold": style.bold = enabled
            case "italic": style.italic = enabled
            case "bold-italic": style.boldItalic = enabled
            default: break
            }
        }
        return style
    }
}

public enum QuickTerminalPosition: String, CaseIterable, Sendable {
    case top
    case bottom
    case left
    case right
    case center
}

public struct ScrollToBottomOption: Equatable, Sendable {
    public var keystroke: Bool
    public var output: Bool

    public init(keystroke: Bool = true, output: Bool = false) {
        self.keystroke = keystroke
        self.output = output
    }

    public static func parse(_ value: String) -> ScrollToBottomOption {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch trimmed {
        case "true", "yes", "1", "on":
            return ScrollToBottomOption(keystroke: true, output: true)
        case "false", "no", "0", "off":
            return ScrollToBottomOption(keystroke: false, output: false)
        default:
            break
        }
        var option = ScrollToBottomOption()
        for raw in trimmed.split(separator: ",") {
            let token = raw.trimmingCharacters(in: .whitespaces)
            switch token {
            case "keystroke": option.keystroke = true
            case "no-keystroke": option.keystroke = false
            case "output": option.output = true
            case "no-output": option.output = false
            default: break
            }
        }
        return option
    }
}

public enum BackgroundBlurOption: Equatable, Sendable {
    case disabled
    case enabled(radius: Int)
    case macosGlassRegular
    case macosGlassClear

    public static func parse(_ value: String) -> BackgroundBlurOption? {
        let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch lower {
        case "false", "no", "0", "off": return .disabled
        case "true", "yes", "on": return .enabled(radius: 20)
        case "macos-glass-regular": return .macosGlassRegular
        case "macos-glass-clear": return .macosGlassClear
        default:
            guard let radius = Int(lower), radius >= 0, radius <= 255 else { return nil }
            return radius == 0 ? .disabled : .enabled(radius: radius)
        }
    }

    public var isEnabled: Bool {
        switch self {
        case .disabled: return false
        case .enabled(let radius): return radius > 0
        case .macosGlassRegular, .macosGlassClear: return true
        }
    }

    public var isGlassStyle: Bool {
        self == .macosGlassRegular || self == .macosGlassClear
    }

    public var radius: Int {
        switch self {
        case .disabled: return 0
        case .enabled(let radius): return radius
        case .macosGlassRegular, .macosGlassClear: return 20
        }
    }
}

public struct TerminalProfile: Identifiable, Equatable, Codable, Sendable {
    public var id: String
    public var name: String
    public var command: String
    public var workingDirectory: String

    public init(id: String = UUID().uuidString, name: String, command: String, workingDirectory: String = "") {
        self.id = id
        self.name = name
        self.command = command
        self.workingDirectory = workingDirectory
    }

    public static func defaultMacProfiles() -> [TerminalProfile] {
        var profiles: [TerminalProfile] = []
        let envShell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let shellName = URL(fileURLWithPath: envShell).lastPathComponent
        profiles.append(TerminalProfile(id: "default-shell", name: "Default (\(shellName))", command: envShell))
        if envShell != "/bin/zsh" && FileManager.default.isExecutableFile(atPath: "/bin/zsh") {
            profiles.append(TerminalProfile(id: "zsh", name: "Zsh", command: "/bin/zsh"))
        }
        if envShell != "/bin/bash" && FileManager.default.isExecutableFile(atPath: "/bin/bash") {
            profiles.append(TerminalProfile(id: "bash", name: "Bash", command: "/bin/bash"))
        }
        for fish in ["/opt/homebrew/bin/fish", "/usr/local/bin/fish"] {
            if FileManager.default.isExecutableFile(atPath: fish) {
                profiles.append(TerminalProfile(id: "fish", name: "Fish", command: fish))
                break
            }
        }
        return profiles
    }
}

public struct GuiConfig: Equatable, Sendable {
    // General
    public var command: String = ""
    public var workingDirectory: String = ""
    public var windowTitle: String = ""
    public var windowSaveState: String = "always"
    public var windowStepResize: Bool = false
    public var confirmCloseSurface: String = "true" // true | always | false
    public var autoUpdate: String = "check"

    // Appearance
    public var language: GuiLanguage = .auto
    public var windowThemeMode: WindowThemeMode = .system
    public var tabPlacement: TabPlacement = .top
    public var paneHeader: PaneHeaderMode = .show
    public var compact: Bool = false
    public var tabBarVisibility: TabBarVisibility = .always
    public var sidebarWidthLeft: Double = 240
    public var sidebarWidthRight: Double = 240
    public var themeLightName: String = TerminalTheme.lightThemeName
    public var themeDarkName: String = TerminalTheme.darkThemeName
    public var windowBackgroundOpacity: Double = 1.0
    public var backgroundOpacity: Double = 1.0
    public var backgroundBlur: BackgroundBlurOption = .disabled
    public var backgroundImage: String = ""
    public var backgroundImageOpacity: Double = 1.0
    public var backgroundImageFit: String = "contain"
    public var backgroundImagePosition: String = "center"
    public var backgroundImageRepeat: Bool = false
    public var unfocusedSplitOpacity: Double = 0.7

    // Terminal
    public var fontFamily: String = ""
    public var fontFallbackFamilies: [String] = []
    public var fontFamilyBold: String = ""
    public var fontFamilyItalic: String = ""
    public var fontFamilyBoldItalic: String = ""
    public var fontStyle: FontStyleOption = .default
    public var fontStyleBold: FontStyleOption = .default
    public var fontStyleItalic: FontStyleOption = .default
    public var fontStyleBoldItalic: FontStyleOption = .default
    public var fontSyntheticStyle: FontSyntheticStyle = FontSyntheticStyle()
    public var fontShapingBreakCursor: Bool = true
    public var fontFeatures: [String] = []
    public var fontVariations: [FontVariation] = []
    public var fontVariationsBold: [FontVariation] = []
    public var fontVariationsItalic: [FontVariation] = []
    public var fontVariationsBoldItalic: [FontVariation] = []
    public var fontThicken: Bool = false
    public var fontThickenStrength: Int = 255
    public var fontCodepointMap: [FontCodepointMapEntry] = []
    public var fontSize: Double = 13.0
    public var adjustCellWidth: MetricAdjust = .zero
    public var adjustCellHeight: MetricAdjust = .zero
    public var adjustFontBaseline: MetricAdjust = .zero
    public var adjustUnderlinePosition: MetricAdjust = .zero
    public var adjustUnderlineThickness: MetricAdjust = .zero
    public var adjustStrikethroughPosition: MetricAdjust = .zero
    public var adjustStrikethroughThickness: MetricAdjust = .zero
    public var adjustOverlinePosition: MetricAdjust = .zero
    public var adjustOverlineThickness: MetricAdjust = .zero
    public var adjustCursorThickness: MetricAdjust = .zero
    public var adjustCursorHeight: MetricAdjust = .zero
    public var adjustIconHeight: MetricAdjust = .zero
    public var adjustBoxThickness: MetricAdjust = .zero
    public var boldColor: Rgb?
    public var backgroundOverride: Rgb?
    public var foregroundOverride: Rgb?
    public var cursorColorOverride: Rgb?
    public var cursorOpacity: Double = 1.0
    public var cursorTextColor: Rgb?
    public var selectionForegroundOverride: Rgb?
    public var selectionBackgroundOverride: Rgb?
    public var searchForeground: TerminalColorChoice = .color(Rgb(0, 0, 0))
    public var searchBackground: TerminalColorChoice = .color(Rgb(0xFF, 0xE0, 0x82))
    public var searchSelectedForeground: TerminalColorChoice = .color(Rgb(0, 0, 0))
    public var searchSelectedBackground: TerminalColorChoice = .color(Rgb(0xF2, 0xA5, 0x7E))
    public var backgroundOpacityCells: Bool = false
    public var paletteOverrides: [Int: Rgb] = [:]
    public var paletteGenerate: Bool = false
    public var paletteHarmonious: Bool = false
    public var cursorStyle: CursorStyleOption = .auto
    public var cursorBlink: Bool = false
    /// Ghostty `cursor-click-to-move` (default true). Gui only applies the
    /// line-based `cl=line` approximation for Gui's own shell integration.
    public var cursorClickToMove: Bool = true
    public var alphaBlending: AlphaBlending = .native
    public var windowColorspace: WindowColorspace = .srgb
    public var customShaders: [String] = []
    public var customShaderAnimation: CustomShaderAnimation = .focused
    public var faintOpacity: Double = 0.5
    public var minimumContrast: Double = 1.0
    public var scrollbackLimit: UInt64 = 50_000_000
    public var scrollbackLimitLines: UInt64? = nil
    public var scrollbackCompression: Bool = true
    /// Ghostty `image-storage-limit` (u32): bytes per screen for Kitty image
    /// data. 0 disables the Kitty graphics protocol.
    public static let defaultImageStorageLimit: UInt32 = 320_000_000
    public var imageStorageLimit: UInt32 = 320_000_000
    public var graphemeWidthMethod: GraphemeWidthMethod = .unicode
    public var clipboardRead: ClipboardReadPolicy = .ask
    public var clipboardWrite: ClipboardReadPolicy = .allow
    public static let defaultClipboardWriteLimitBytes: UInt64 = 64 * 1024 * 1024
    /// nil means `unlimited`; 0 rejects every non-empty Kitty clipboard write.
    public var clipboardWriteLimitBytes: UInt64? = GuiConfig.defaultClipboardWriteLimitBytes
    public var clipboardCodepointMap: ClipboardCodepointMap = ClipboardCodepointMap()
    public var term: String = "xterm-256color"
    public var enquiryResponse: String = ""
    public var env: [String: String] = [:]
    public var input: [TerminalInputSource] = []
    public var selectionWordChars: [UInt32] = GuiConfig.defaultSelectionWordChars
    public var selectionWordScalars: [UnicodeScalar] {
        selectionWordChars.compactMap { UnicodeScalar($0) }
    }
    public static let defaultSelectionWordChars: [UInt32] = [
        0x0000, 0x0020, 0x0009, 0x0027, 0x0022, 0x2502, 0x0060, 0x007C,
        0x003A, 0x003B, 0x002C, 0x0028, 0x0029, 0x005B, 0x005D, 0x007B,
        0x007D, 0x003C, 0x003E, 0x0024,
    ]
    public var shellIntegration: String = "detect"
    public var shellIntegrationFeatures: ShellIntegrationFeatures = .defaults
    public var paddingLeft: Int = 10
    public var paddingRight: Int = 10
    public var paddingTop: Int = 6
    public var paddingBottom: Int = 6
    public var windowPaddingBalance: WindowPaddingBalance = .disabled
    public var windowPaddingColor: WindowPaddingColorMode = .background
    public var newTabPosition: String = "current"
    public var tabInheritWorkingDirectory: Bool = true
    public var splitInheritWorkingDirectory: Bool = true
    public var windowInheritWorkingDirectory: Bool = true
    public var copyOnSelect: CopyOnSelect = .primary
    public var clipboardTrimTrailingSpaces: Bool = true
    public var pasteProtection: Bool = true
    public var pasteBracketedSafe: Bool = true
    public var selectionClearOnTyping: Bool = true
    public var selectionClearOnCopy: Bool = false
    public var rightClickAction: String = "context-menu"
    public var middleClickAction: String = "primary-paste"
    public var mouseReporting: Bool = true
    public var mouseShiftCapture: String = "false"
    public var mouseScrollMultiplier: MouseScrollMultiplier = MouseScrollMultiplier()
    public var mouseHideWhileTyping: Bool = false
    public var scrollToBottom: ScrollToBottomOption = ScrollToBottomOption()
    public var linkUrl: Bool = true
    public var linkOsc8: Bool = true
    public var linkPreviews: LinkPreviewsOption = .on
    public var linkRules: [LinkRule] = []
    public var dragHandle: String = "auto"
    public var focusFollowsMouse: Bool = false
    public var clickRepeatInterval: UInt32 = 0
    public var splitPreserveZoom: SplitPreserveZoom = SplitPreserveZoom()
    public var unfocusedSplitFill: Rgb? = nil
    public var splitDividerColor: Rgb? = nil
    public var scrollbar: ScrollbarVisibility = .system
    public var windowVsync: Bool = true
    public var windowDecoration: WindowDecoration = .auto
    public var windowWidth: UInt32 = 0
    public var windowHeight: UInt32 = 0
    public var windowPositionX: Int16? = nil
    public var windowPositionY: Int16? = nil
    public var maximize: Bool = false
    public var fullscreen: FullscreenMode = .off
    public var windowTitleFontFamily: String? = nil
    public var windowSubtitle: WindowSubtitleMode = .off
    public var windowInheritFontSize: Bool = true
    public var initialCommand: TerminalCommandSpec? = nil
    public var titleReport: Bool = false
    public var vtWindowResizeAllowed: Bool = false
    public var waitAfterCommand: Bool = false
    public var abnormalCommandExitRuntime: Int = 250

    // Notifications & Bell
    public var desktopNotifications: Bool = true
    public var notifyOnProgramBlock: Bool = true
    public var notifyOnProgramDone: Bool = false
    public var notifyOnProgramFail: Bool = true
    public var bellAudio: Bool = false
    public var bellTitle: Bool = true
    public var bellBorder: Bool = false
    public var bellAttention: Bool = true
    public var bellSystem: Bool = false
    public var bellAudioPath: String? = nil
    public var bellAudioVolume: Double = 0.5
    public var bellFeatures: BellFeatures {
        get {
            BellFeatures(
                system: bellSystem,
                audio: bellAudio,
                attention: bellAttention,
                title: bellTitle,
                border: bellBorder
            )
        }
        set {
            bellSystem = newValue.system
            bellAudio = newValue.audio
            bellAttention = newValue.attention
            bellTitle = newValue.title
            bellBorder = newValue.border
        }
    }
    public var notifyOnCommandFinish: NotifyOnCommandFinish = .never
    public var notifyOnCommandFinishAction: NotifyOnCommandFinishAction = NotifyOnCommandFinishAction()
    public var notifyOnCommandFinishAfter: GhosttyDuration = .defaultNotifyAfter
    public var progressStyle: Bool = true

    // Quick Terminal
    public var quickTerminalPosition: QuickTerminalPosition = .top
    public var quickTerminalSize: String = "45%"
    public var quickTerminalAutohide: Bool = true

    // Keybinds, key remapping and macOS Shortcuts permission
    public static let defaultKeybinds = KeybindSet.defaults()
    public var keybinds: KeybindSet = GuiConfig.defaultKeybinds
    public var keyRemaps: KeyRemapSet = KeyRemapSet()
    public var macosShortcuts: MacShortcutsOption = .ask

    // Profiles
    public var profiles: [TerminalProfile] = TerminalProfile.defaultMacProfiles()

    // Raw extra lines preserved on save
    public var rawValues: [String: String] = [:]

    public static var configFileURL: URL {
        let fm = FileManager.default
        let dir = fm.homeDirectoryForCurrentUser.appendingPathComponent(".config/gui", isDirectory: true)
        return dir.appendingPathComponent("config")
    }

    public static var profilesFileURL: URL {
        let fm = FileManager.default
        let dir = fm.homeDirectoryForCurrentUser.appendingPathComponent(".config/gui", isDirectory: true)
        return dir.appendingPathComponent("profiles.json")
    }

    public var effectiveShell: String {
        if !command.trimmingCharacters(in: .whitespaces).isEmpty {
            return command
        }
        return ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
    }

    public var effectiveWorkingDirectory: String {
        let trimmed = workingDirectory.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            let expanded = (trimmed as NSString).expandingTildeInPath
            if FileManager.default.fileExists(atPath: expanded) {
                return expanded
            }
        }
        return FileManager.default.homeDirectoryForCurrentUser.path
    }

    public var effectiveFontFamily: String {
        let trimmed = fontFamily.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "SF Mono" : trimmed
    }

    public func resolvedWindowLight(systemIsLight: Bool) -> Bool {
        switch windowThemeMode {
        case .light: return true
        case .dark: return false
        case .system: return systemIsLight
        }
    }

    public func activeThemeName(systemIsLight: Bool) -> String {
        let preferLight = resolvedWindowLight(systemIsLight: systemIsLight)
        return preferLight ? themeLightName : themeDarkName
    }

    public func resolvedTheme(systemIsLight: Bool) -> TerminalTheme {
        let preferLight = resolvedWindowLight(systemIsLight: systemIsLight)
        let name = activeThemeName(systemIsLight: systemIsLight)
        let base = ThemeCatalog.shared.load(named: name, fallbackLight: preferLight)
        return applyColorOverrides(to: base)
    }

    private func applyColorOverrides(to base: TerminalTheme) -> TerminalTheme {
        var background = base.background
        var foreground = base.foreground
        var cursor = base.cursor
        var selectionBackground = base.selectionBackground
        var selectionForeground = base.selectionForeground
        var changed = false

        if let override = backgroundOverride { background = override; changed = true }
        if let override = foregroundOverride { foreground = override; changed = true }
        if let override = cursorColorOverride { cursor = override; changed = true }
        if let override = selectionBackgroundOverride { selectionBackground = override; changed = true }
        if let override = selectionForegroundOverride { selectionForeground = override; changed = true }

        var palette = base.palette
        if !paletteOverrides.isEmpty {
            for (index, color) in paletteOverrides where index >= 0 && index < 256 {
                palette[index] = color
                changed = true
            }
        }
        if paletteGenerate {
            var baseColors = palette.map { GhosttyColorRgb(r: $0.r, g: $0.g, b: $0.b) }
            var mask = GhosttyColorPaletteMask()
            for index in paletteOverrides.keys where index >= 0 && index < 256 {
                let word = index >> 6
                let bit = UInt64(1) << UInt64(index & 63)
                withUnsafeMutableBytes(of: &mask) { raw in
                    let words = raw.bindMemory(to: UInt64.self)
                    words[word] = words[word] | bit
                }
            }
            var bg = GhosttyColorRgb(r: background.r, g: background.g, b: background.b)
            var fg = GhosttyColorRgb(r: foreground.r, g: foreground.g, b: foreground.b)
            var generated = [GhosttyColorRgb](repeating: GhosttyColorRgb(r: 0, g: 0, b: 0), count: 256)
            ghostty_color_palette_generate(&baseColors, &mask, &bg, &fg, paletteHarmonious, &generated)
            palette = generated.map { Rgb($0.r, $0.g, $0.b) }
            changed = true
        }

        guard changed else { return base }
        return TerminalTheme(
            name: base.name,
            custom: true,
            design: false,
            background: background,
            foreground: foreground,
            cursor: cursor,
            selectionBackground: selectionBackground,
            selectionForeground: selectionForeground,
            palette: palette
        )
    }

    public func resolvedTokens(systemIsLight: Bool, previewTheme: TerminalTheme? = nil) -> ThemeTokens {
        let theme = previewTheme ?? resolvedTheme(systemIsLight: systemIsLight)
        let windowLight = resolvedWindowLight(systemIsLight: systemIsLight)
        return ThemeTokens(light: theme.isLight, windowLight: windowLight, terminal: theme)
    }

    public mutating func setThemeSide(light: Bool, name: String) {
        if light {
            themeLightName = name
        } else {
            themeDarkName = name
        }
    }

    public var canonicalThemeValue: String {
        "light:\(themeLightName),dark:\(themeDarkName)"
    }

    public static func load(from url: URL = configFileURL) -> GuiConfig {
        parseWithDiagnostics(from: url).config
    }

    /// Parses the configuration file at `url`, including any `config-file`
    /// includes, and returns the resulting config together with diagnostics
    /// for unknown keys, unsupported Ghostty keys, malformed lines and
    /// invalid values.
    public static func parseWithDiagnostics(from url: URL = configFileURL) -> ConfigLoadResult {
        let directories = ThemeCatalog.shared.themeDirectories().map(\.path)
        guard let result = CoreConfigBridge.load(path: url.path, themeDirectories: directories) else {
            return ConfigLoadResult(config: GuiConfig(), diagnostics: [])
        }
        var config = GuiConfig(core: result.config, base: GuiConfig())
        var diagnostics = result.diagnostics.map(\.diagnostic)
        diagnostics.append(contentsOf: applyRawEntries(to: &config, result: result))

        if let data = try? Data(contentsOf: profilesFileURL),
           let decoded = try? JSONDecoder().decode([TerminalProfile].self, from: data),
           !decoded.isEmpty
        {
            config.profiles = decoded
        }
        return ConfigLoadResult(config: config, diagnostics: diagnostics)
    }

    /// Parses configuration text (used by tests and config editors). Includes
    /// are resolved relative to `baseDirectory`.
    public static func parseWithDiagnostics(
        text: String,
        baseDirectory: URL? = nil,
        file: String? = nil
    ) -> ConfigLoadResult {
        let directory = baseDirectory ?? Self.configFileURL.deletingLastPathComponent()
        let directories = ThemeCatalog.shared.themeDirectories().map(\.path)
        guard let result = CoreConfigBridge.parse(
            text: text,
            baseDirectory: directory.path,
            file: file,
            themeDirectories: directories,
            baseConfig: nil
        ) else {
            return ConfigLoadResult(config: GuiConfig(), diagnostics: [])
        }
        var config = GuiConfig(core: result.config, base: GuiConfig())
        var diagnostics = result.diagnostics.map(\.diagnostic)
        diagnostics.append(contentsOf: applyRawEntries(to: &config, result: result))
        return ConfigLoadResult(config: config, diagnostics: diagnostics)
    }

    public mutating func applyText(_ text: String, baseDirectory: URL? = nil) {
        _ = applyTextWithDiagnostics(text, baseDirectory: baseDirectory)
    }

    @discardableResult
    public mutating func applyTextWithDiagnostics(
        _ text: String,
        baseDirectory: URL? = nil,
        file: String? = nil
    ) -> [ConfigDiagnostic] {
        let directory = baseDirectory ?? Self.configFileURL.deletingLastPathComponent()
        let directories = ThemeCatalog.shared.themeDirectories().map(\.path)
        guard let result = CoreConfigBridge.parse(
            text: text,
            baseDirectory: directory.path,
            file: file,
            themeDirectories: directories,
            baseConfig: coreDTO()
        ) else {
            return []
        }
        let base = self
        self = GuiConfig(core: result.config, base: base)
        var diagnostics = result.diagnostics.map(\.diagnostic)
        diagnostics.append(contentsOf: Self.applyRawEntries(to: &self, result: result))
        return diagnostics
    }

    /// Applies the line-oriented entries Gui.Core leaves to the front end (link rules,
    /// keybinds and key remaps) and returns the diagnostics they produce.
    private static func applyRawEntries(
        to config: inout GuiConfig,
        result: CoreConfigParseResultDTO
    ) -> [ConfigDiagnostic] {
        var diagnostics: [ConfigDiagnostic] = []

        for entry in result.linkEntries {
            let trimmed = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                config.linkRules.removeAll()
                continue
            }
            switch LinkRule.parse(trimmed) {
            case .success(let rule):
                config.linkRules.append(rule)
            case .failure(let error):
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: entry.file,
                    line: entry.line,
                    key: "link",
                    message: "invalid link rule \"\(entry.value)\": \(error.message)"
                ))
            }
        }

        for entry in result.keybindEntries {
            for issue in config.keybinds.applyConfigValue(entry.value) {
                diagnostics.append(ConfigDiagnostic(
                    severity: issue.severity,
                    file: entry.file,
                    line: entry.line,
                    key: "keybind",
                    message: issue.message
                ))
            }
        }

        for entry in result.keyRemapEntries {
            if let problem = config.keyRemaps.applyConfigValueOrDiagnostic(entry.value) {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: entry.file,
                    line: entry.line,
                    key: "key-remap",
                    message: "invalid value \"\(entry.value)\" for \"key-remap\": \(problem)"
                ))
            }
        }

        return diagnostics
    }

    public static func saveValue(_ key: String, _ value: String, to url: URL = configFileURL) {
        let fm = FileManager.default
        let dir = url.deletingLastPathComponent()
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)

        var lines: [String] = []
        if let existing = try? String(contentsOf: url, encoding: .utf8) {
            lines = existing.components(separatedBy: .newlines)
            if lines.last == "" { lines.removeLast() }
        }

        var replaced = false
        for i in lines.indices {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("#") || trimmed.isEmpty { continue }
            if let eq = trimmed.firstIndex(of: "=") {
                let existingKey = trimmed[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
                if existingKey == key.lowercased() {
                    if value.isEmpty {
                        lines[i] = ""
                    } else {
                        lines[i] = "\(key) = \(value)"
                    }
                    replaced = true
                    break
                }
            }
        }

        if !replaced && !value.isEmpty {
            lines.append("\(key) = \(value)")
        }

        let output = lines.filter { !$0.isEmpty || lines.count > 1 }.joined(separator: "\n") + "\n"
        try? output.write(to: url, atomically: true, encoding: .utf8)
    }

    public func saveProfiles() {
        let fm = FileManager.default
        try? fm.createDirectory(at: Self.profilesFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(profiles) {
            try? data.write(to: Self.profilesFileURL, options: .atomic)
        }
    }
}

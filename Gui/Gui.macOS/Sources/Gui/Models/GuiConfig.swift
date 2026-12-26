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
        var config = GuiConfig()
        var diagnostics: [ConfigDiagnostic] = []
        let fm = FileManager.default

        var fileData: Data?
        if fm.fileExists(atPath: url.path) {
            var info = stat()
            if stat(url.path, &info) == 0, (info.st_mode & S_IFMT) != S_IFREG {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: url.path,
                    message: "configuration file is not a regular file"
                ))
            } else {
                do {
                    fileData = try Data(contentsOf: url)
                } catch {
                    diagnostics.append(ConfigDiagnostic(
                        severity: .error,
                        file: url.path,
                        message: "error reading configuration file: \(error.localizedDescription)"
                    ))
                }
            }
        }

        if let fileData {
            if let text = String(data: fileData, encoding: .utf8) {
                var state = IncludeParseState()
                let canonical = Self.canonicalPath(url.path)
                state.loaded.insert(canonical)
                config.parseFileContents(
                    text,
                    file: url.path,
                    baseDirectory: url.deletingLastPathComponent(),
                    diagnostics: &diagnostics,
                    state: &state
                )
                config.processIncludes(diagnostics: &diagnostics, state: &state)
            } else {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: url.path,
                    message: "configuration file is not valid UTF-8"
                ))
            }
        }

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
        var config = GuiConfig()
        var diagnostics: [ConfigDiagnostic] = []
        var state = IncludeParseState()
        let directory = baseDirectory ?? Self.configFileURL.deletingLastPathComponent()
        config.parseFileContents(
            text,
            file: file,
            baseDirectory: directory,
            diagnostics: &diagnostics,
            state: &state
        )
        config.processIncludes(diagnostics: &diagnostics, state: &state)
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
        var diagnostics: [ConfigDiagnostic] = []
        var state = IncludeParseState()
        let directory = baseDirectory ?? Self.configFileURL.deletingLastPathComponent()
        parseFileContents(
            text,
            file: file,
            baseDirectory: directory,
            diagnostics: &diagnostics,
            state: &state
        )
        processIncludes(diagnostics: &diagnostics, state: &state)
        return diagnostics
    }

    private struct IncludeParseState {
        struct Pending {
            var path: String
            var optional: Bool
            var baseDirectory: URL
            var file: String?
            var line: Int
        }

        var queue: [Pending] = []
        var loaded: Set<String> = []
        var includeCount = 0
        let maxIncludes = 128
    }

    private static func canonicalPath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath().path
    }

    private mutating func parseFileContents(
        _ text: String,
        file: String?,
        baseDirectory: URL,
        diagnostics: inout [ConfigDiagnostic],
        state: inout IncludeParseState
    ) {
        var content = text
        if content.hasPrefix("\u{FEFF}") {
            content.removeFirst()
        }
        // Normalize CRLF while keeping line numbers stable.
        content = content.replacingOccurrences(of: "\r\n", with: "\n")
        content = content.replacingOccurrences(of: "\r", with: "\n")
        let lines = content.split(separator: "\n", omittingEmptySubsequences: false)

        for (offset, rawLine) in lines.enumerated() {
            let lineNumber = offset + 1
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

            guard let eq = trimmed.firstIndex(of: "=") else {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: file,
                    line: lineNumber,
                    message: "invalid configuration line: expected \"key = value\""
                ))
                continue
            }
            let rawKey = trimmed[..<eq].trimmingCharacters(in: .whitespaces)
            let key = rawKey.lowercased()
            let value = trimmed[trimmed.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty else {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: file,
                    line: lineNumber,
                    message: "missing configuration key before \"=\""
                ))
                continue
            }

            rawValues[key] = value

            if key == "config-file" {
                Self.applyConfigFileEntry(
                    value: value,
                    baseDirectory: baseDirectory,
                    file: file,
                    line: lineNumber,
                    state: &state
                )
                continue
            }

            if key == "link" {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    linkRules.removeAll()
                    continue
                }
                switch LinkRule.parse(trimmed) {
                case .success(let rule):
                    linkRules.append(rule)
                case .failure(let error):
                    diagnostics.append(ConfigDiagnostic(
                        severity: .error,
                        file: file,
                        line: lineNumber,
                        key: key,
                        message: "invalid link rule \"\(value)\": \(error.message)"
                    ))
                }
                continue
            }

            if key == "keybind" {
                for issue in keybinds.applyConfigValue(value) {
                    diagnostics.append(ConfigDiagnostic(
                        severity: issue.severity,
                        file: file,
                        line: lineNumber,
                        key: key,
                        message: issue.message
                    ))
                }
                continue
            }

            if key == "key-remap" {
                if let problem = keyRemaps.applyConfigValueOrDiagnostic(value) {
                    diagnostics.append(ConfigDiagnostic(
                        severity: .error,
                        file: file,
                        line: lineNumber,
                        key: key,
                        message: "invalid value \"\(value)\" for \"key-remap\": \(problem)"
                    ))
                }
                continue
            }

            if key == "macos-shortcuts" {
                let trimmed = Self.stripOuterQuotes(value).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if trimmed.isEmpty {
                    macosShortcuts = .ask
                } else if let mode = MacShortcutsOption(rawValue: trimmed) {
                    macosShortcuts = mode
                } else {
                    diagnostics.append(ConfigDiagnostic(
                        severity: .error,
                        file: file,
                        line: lineNumber,
                        key: key,
                        message: "invalid value \"\(value)\" for \"macos-shortcuts\": expected allow, deny, or ask"
                    ))
                }
                continue
            }

            if !Self.supportedKeys.contains(key) {
                if Self.ghosttyKnownKeys.contains(key) {
                    diagnostics.append(ConfigDiagnostic(
                        severity: .warning,
                        file: file,
                        line: lineNumber,
                        key: key,
                        message: "unsupported configuration key \"\(key)\": recognized by Ghostty but not implemented by Gui"
                    ))
                } else {
                    diagnostics.append(ConfigDiagnostic(
                        severity: .warning,
                        file: file,
                        line: lineNumber,
                        key: key,
                        message: "unknown configuration key \"\(key)\""
                    ))
                }
                continue
            }

            if let problem = applyKeyValue(
                key: key,
                value: value,
                baseDirectory: baseDirectory
            ) {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: file,
                    line: lineNumber,
                    key: key,
                    message: problem
                ))
            }
        }
    }

    private static func applyConfigFileEntry(
        value: String,
        baseDirectory: URL,
        file: String?,
        line: Int,
        state: inout IncludeParseState
    ) {
        if value.isEmpty {
            state.queue.removeAll()
            return
        }
        guard let parsed = parsePathValue(value) else {
            // Zero-length after removing `?` / quotes: ignored like Ghostty.
            return
        }
        var path = parsed.path
        if path.hasPrefix("~/") || path == "~" {
            path = expandTilde(path)
        } else if !path.hasPrefix("/") {
            path = baseDirectory.appendingPathComponent(path).standardizedFileURL.path
        }
        state.queue.append(.init(
            path: path,
            optional: parsed.optional,
            baseDirectory: baseDirectory,
            file: file,
            line: line
        ))
    }

    private mutating func processIncludes(
        diagnostics: inout [ConfigDiagnostic],
        state: inout IncludeParseState
    ) {
        var index = 0
        while index < state.queue.count {
            let pending = state.queue[index]
            index += 1

            guard !pending.path.isEmpty else { continue }
            let canonical = Self.canonicalPath(pending.path)
            if state.loaded.contains(canonical) {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: pending.file,
                    line: pending.line,
                    key: "config-file",
                    message: "config-file \"\(pending.path)\": cycle detected"
                ))
                continue
            }
            if state.includeCount >= state.maxIncludes {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: pending.file,
                    line: pending.line,
                    key: "config-file",
                    message: "config-file limit reached (\(state.maxIncludes)); not reading \"\(pending.path)\""
                ))
                break
            }

            var info = stat()
            let statResult = stat(pending.path, &info)
            if statResult != 0 {
                if errno == ENOENT, pending.optional { continue }
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: pending.file,
                    line: pending.line,
                    key: "config-file",
                    message: "error opening config-file \"\(pending.path)\": \(String(cString: strerror(errno)))"
                ))
                continue
            }
            guard (info.st_mode & S_IFMT) == S_IFREG else {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: pending.file,
                    line: pending.line,
                    key: "config-file",
                    message: "config-file \"\(pending.path)\": not reading because it is not a regular file"
                ))
                continue
            }
            state.includeCount += 1
            state.loaded.insert(canonical)

            let data: Data
            do {
                data = try Data(contentsOf: URL(fileURLWithPath: pending.path))
            } catch {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: pending.file,
                    line: pending.line,
                    key: "config-file",
                    message: "error opening config-file \"\(pending.path)\": \(error.localizedDescription)"
                ))
                continue
            }
            guard let text = String(data: data, encoding: .utf8) else {
                diagnostics.append(ConfigDiagnostic(
                    severity: .error,
                    file: pending.file,
                    line: pending.line,
                    key: "config-file",
                    message: "config-file \"\(pending.path)\": file is not valid UTF-8"
                ))
                continue
            }
            let directory = URL(fileURLWithPath: pending.path).deletingLastPathComponent()
            parseFileContents(
                text,
                file: pending.path,
                baseDirectory: directory,
                diagnostics: &diagnostics,
                state: &state
            )
        }
    }

    private static func stripOuterQuotes(_ value: String) -> String {
        if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
            return String(value.dropFirst().dropLast())
        }
        return value
    }

    /// Ghostty's `Path.parse`: an optional leading `?`, then surrounding
    /// double quotes stripped. Returns nil for an empty value (reset).
    private static func parsePathValue(_ raw: String) -> (path: String, optional: Bool)? {
        guard !raw.isEmpty else { return nil }
        var value = raw
        var optional = false
        if value.hasPrefix("?") {
            optional = true
            value.removeFirst()
        }
        if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
            value = String(value.dropFirst().dropLast())
        }
        return (value, optional)
    }

    private static func expandTilde(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == "~" { return home }
        if path.hasPrefix("~/") { return home + String(path.dropFirst()) }
        return path
    }

    private static func normalizedBool(_ raw: String) -> Bool? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "true", "yes", "1", "on", "t": return true
        case "false", "no", "0", "off", "f": return false
        default: return nil
        }
    }

    private static func parseUnsigned<T: FixedWidthInteger>(_ raw: String, as type: T.Type) -> T? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return T(trimmed)
    }

    private mutating func applyKeyValue(key: String, value: String, baseDirectory: URL) -> String? {
        var problems: [String] = []
        func fail(_ detail: String? = nil) {
            problems.append(detail ?? "invalid value \"\(value)\" for \"\(key)\"")
        }
        func invalidBool() {
            if Self.normalizedBool(value) == nil { fail() }
        }

        switch key {
        case "command": command = value
        case "working-directory": workingDirectory = value
        case "title": windowTitle = Self.stripOuterQuotes(value)
        case "window-save-state":
            let lower = value.lowercased()
            if ["default", "never", "always"].contains(lower) { windowSaveState = lower } else { fail() }
        case "confirm-close-surface":
            let lower = value.lowercased()
            if ["true", "always", "false"].contains(lower) { confirmCloseSurface = lower } else { fail() }
        case "auto-update":
            let lower = value.lowercased()
            if ["off", "check", "download"].contains(lower) { autoUpdate = lower } else { fail() }
        case "language":
            let lower = value.lowercased()
            if lower.hasPrefix("zh") { language = .zhCN }
            else if lower.hasPrefix("en") { language = .en }
            else { language = .auto }
        case "window-theme":
            if let mode = WindowThemeMode(rawValue: value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
                windowThemeMode = mode
            } else { fail(); windowThemeMode = .system }
        case "tab-position":
            if let mode = TabPlacement(rawValue: value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
                tabPlacement = mode
            } else { fail(); tabPlacement = .top }
        case "pane-header":
            if let mode = PaneHeaderMode(rawValue: value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
                paneHeader = mode
            } else { fail(); paneHeader = .show }
        case "compact":
            invalidBool(); compact = parseBool(value, default: false)
        case "window-show-tab-bar":
            if let mode = TabBarVisibility(rawValue: value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
                tabBarVisibility = mode
            } else { fail(); tabBarVisibility = .auto }
        case "sidebar-width-left":
            if let v = Double(value) { sidebarWidthLeft = min(480, max(160, v)) } else { fail() }
        case "sidebar-width-right":
            if let v = Double(value) { sidebarWidthRight = min(480, max(160, v)) } else { fail() }
        case "theme":
            if let problem = parseThemeOption(value) { fail(problem) }
        case "window-background-opacity":
            if let v = Double(value) { windowBackgroundOpacity = min(1.0, max(0.0, v)) } else { fail() }
        case "background-opacity":
            // Background opacity semantics are intentionally left unchanged.
            if let v = Double(value) { backgroundOpacity = min(1.0, max(0.1, v)) } else { fail() }
        case "background-image":
            backgroundImage = Self.stripOuterQuotes(value)
        case "background-image-opacity":
            if let v = Double(value) { backgroundImageOpacity = min(1.0, max(0.0, v)) } else { fail() }
        case "background-image-fit":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["contain", "cover", "stretch", "none", "fill"].contains(lower) {
                backgroundImageFit = lower
            } else { fail(); backgroundImageFit = "contain" }
        case "background-image-position":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let allowed: Set<String> = [
                "top-left", "top-center", "top-right",
                "center-left", "center", "center-right",
                "bottom-left", "bottom-center", "bottom-right"
            ]
            if allowed.contains(lower) {
                backgroundImagePosition = lower
            } else { fail(); backgroundImagePosition = "center" }
        case "background-image-repeat":
            invalidBool(); backgroundImageRepeat = parseBool(value, default: false)
        case "unfocused-split-opacity":
            if let v = Double(value) { unfocusedSplitOpacity = min(1.0, max(0.15, v)) } else { fail() }
        case "unfocused-split-fill":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                unfocusedSplitFill = nil
            } else if let color = Rgb.parse(trimmed) {
                unfocusedSplitFill = color
            } else { fail() }
        case "split-divider-color":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                splitDividerColor = nil
            } else if let color = Rgb.parse(trimmed) {
                splitDividerColor = color
            } else { fail() }
        case "split-preserve-zoom":
            switch SplitPreserveZoom.parse(Self.stripOuterQuotes(value)) {
            case .success(let zoom): splitPreserveZoom = zoom
            case .failure: fail()
            }
        case "font-family":
            var family = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if family.count >= 2, family.hasPrefix("\""), family.hasSuffix("\"") {
                family = String(family.dropFirst().dropLast())
            }
            if family.isEmpty {
                fontFamily = ""
                fontFallbackFamilies = []
            } else if fontFamily.isEmpty {
                fontFamily = family
            } else if family != fontFamily && !fontFallbackFamilies.contains(family) {
                fontFallbackFamilies.append(family)
            }
        case "font-family-bold":
            fontFamilyBold = value
        case "font-family-italic":
            fontFamilyItalic = value
        case "font-family-bold-italic":
            fontFamilyBoldItalic = value
        case "font-style":
            fontStyle = FontStyleOption.parse(value)
        case "font-style-bold":
            fontStyleBold = FontStyleOption.parse(value)
        case "font-style-italic":
            fontStyleItalic = FontStyleOption.parse(value)
        case "font-style-bold-italic":
            fontStyleBoldItalic = FontStyleOption.parse(value)
        case "font-synthetic-style":
            fontSyntheticStyle = FontSyntheticStyle.parse(value)
        case "font-shaping-break":
            for raw in value.lowercased().split(separator: ",") {
                let token = raw.trimmingCharacters(in: .whitespaces)
                switch token {
                case "cursor", "true": fontShapingBreakCursor = true
                case "no-cursor", "false": fontShapingBreakCursor = false
                default: fail()
                }
            }
        case "font-feature":
            if Self.stripOuterQuotes(value).isEmpty {
                fontFeatures.removeAll()
            } else {
                for part in Self.stripOuterQuotes(value).split(separator: ",") {
                    let feature = part.trimmingCharacters(in: .whitespaces)
                    if !feature.isEmpty { fontFeatures.append(feature) }
                }
            }
        case "font-variation":
            if let variation = FontVariation.parse(value) { fontVariations.append(variation) } else { fail() }
        case "font-variation-bold":
            if let variation = FontVariation.parse(value) { fontVariationsBold.append(variation) } else { fail() }
        case "font-variation-italic":
            if let variation = FontVariation.parse(value) { fontVariationsItalic.append(variation) } else { fail() }
        case "font-variation-bold-italic":
            if let variation = FontVariation.parse(value) { fontVariationsBoldItalic.append(variation) } else { fail() }
        case "font-thicken":
            invalidBool(); fontThicken = parseBool(value, default: false)
        case "font-thicken-strength":
            if let v = Int(value), (0...255).contains(v) { fontThickenStrength = v } else { fail() }
        case "font-codepoint-map":
            if Self.stripOuterQuotes(value).isEmpty {
                fontCodepointMap.removeAll()
            } else {
                let parsed = FontCodepointMapParser.parse(Self.stripOuterQuotes(value))
                if parsed.isEmpty { fail() } else { fontCodepointMap.append(contentsOf: parsed) }
            }
        case "font-size":
            if let v = Double(value), v.isFinite { fontSize = min(72.0, max(6.0, v)) } else { fail() }
        case "adjust-cell-width":
            if let v = MetricAdjust.parse(value) { adjustCellWidth = v } else { fail() }
        case "adjust-cell-height":
            if let v = MetricAdjust.parse(value) { adjustCellHeight = v } else { fail() }
        case "adjust-font-baseline":
            if let v = MetricAdjust.parse(value) { adjustFontBaseline = v } else { fail() }
        case "adjust-underline-position":
            if let v = MetricAdjust.parse(value) { adjustUnderlinePosition = v } else { fail() }
        case "adjust-underline-thickness":
            if let v = MetricAdjust.parse(value) { adjustUnderlineThickness = v } else { fail() }
        case "adjust-strikethrough-position":
            if let v = MetricAdjust.parse(value) { adjustStrikethroughPosition = v } else { fail() }
        case "adjust-strikethrough-thickness":
            if let v = MetricAdjust.parse(value) { adjustStrikethroughThickness = v } else { fail() }
        case "adjust-overline-position":
            if let v = MetricAdjust.parse(value) { adjustOverlinePosition = v } else { fail() }
        case "adjust-overline-thickness":
            if let v = MetricAdjust.parse(value) { adjustOverlineThickness = v } else { fail() }
        case "adjust-cursor-thickness":
            if let v = MetricAdjust.parse(value) { adjustCursorThickness = v } else { fail() }
        case "adjust-cursor-height":
            if let v = MetricAdjust.parse(value) { adjustCursorHeight = v } else { fail() }
        case "adjust-icon-height":
            if let v = MetricAdjust.parse(value) { adjustIconHeight = v } else { fail() }
        case "adjust-box-thickness":
            if let v = MetricAdjust.parse(value) { adjustBoxThickness = v } else { fail() }
        case "bold-color":
            if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                boldColor = nil
            } else if let color = Rgb.parse(value) {
                boldColor = color
            } else { fail() }
        case "background":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { backgroundOverride = nil }
            else if let color = Rgb.parse(trimmed) { backgroundOverride = color }
            else { fail() }
        case "foreground":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { foregroundOverride = nil }
            else if let color = Rgb.parse(trimmed) { foregroundOverride = color }
            else { fail() }
        case "cursor-color":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { cursorColorOverride = nil }
            else if let color = Rgb.parse(trimmed) { cursorColorOverride = color }
            else { fail() }
        case "cursor-opacity":
            if let v = Double(value) { cursorOpacity = min(1.0, max(0.0, v)) } else { fail() }
        case "cursor-text":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { cursorTextColor = nil }
            else if let color = Rgb.parse(trimmed) { cursorTextColor = color }
            else { fail() }
        case "selection-foreground":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { selectionForegroundOverride = nil }
            else if let color = Rgb.parse(trimmed) { selectionForegroundOverride = color }
            else { fail() }
        case "selection-background":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { selectionBackgroundOverride = nil }
            else if let color = Rgb.parse(trimmed) { selectionBackgroundOverride = color }
            else { fail() }
        case "search-foreground":
            if let v = TerminalColorChoice.parse(value) { searchForeground = v } else { fail() }
        case "search-background":
            if let v = TerminalColorChoice.parse(value) { searchBackground = v } else { fail() }
        case "search-selected-foreground":
            if let v = TerminalColorChoice.parse(value) { searchSelectedForeground = v } else { fail() }
        case "search-selected-background":
            if let v = TerminalColorChoice.parse(value) { searchSelectedBackground = v } else { fail() }
        case "background-opacity-cells":
            invalidBool(); backgroundOpacityCells = parseBool(value, default: false)
        case "background-blur":
            if let v = BackgroundBlurOption.parse(value) { backgroundBlur = v } else { fail() }
        case "palette":
            if let entry = Self.parsePaletteEntry(value) {
                paletteOverrides[entry.index] = entry.color
            } else { fail() }
        case "palette-generate":
            invalidBool(); paletteGenerate = parseBool(value, default: false)
        case "palette-harmonious":
            invalidBool(); paletteHarmonious = parseBool(value, default: false)
        case "cursor-style":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let style = CursorStyleOption(rawValue: lower) { cursorStyle = style } else { fail(); cursorStyle = .auto }
        case "cursor-style-blink":
            invalidBool(); cursorBlink = parseBool(value, default: false)
        case "cursor-click-to-move":
            if let v = Self.parseStrictBool(value) { cursorClickToMove = v } else { fail() }
        case "alpha-blending":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let mode = AlphaBlending(rawValue: lower) { alphaBlending = mode } else { fail() }
        case "window-colorspace":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let space = WindowColorspace(rawValue: lower) { windowColorspace = space } else { fail() }
        case "custom-shader":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                customShaders.removeAll()
            } else if let path = Self.parseCustomShaderPath(trimmed, baseDirectory: baseDirectory) {
                if path.isEmpty {
                    customShaders.removeAll()
                } else {
                    customShaders.append(path)
                }
            } else { fail() }
        case "custom-shader-animation":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            switch lower {
            case "false", "off", "never": customShaderAnimation = .off
            case "true", "on", "always":
                customShaderAnimation = lower == "always" ? .always : .focused
            default: fail()
            }
        case "faint-opacity":
            if let v = Double(value) { faintOpacity = min(1.0, max(0.1, v)) } else { fail() }
        case "minimum-contrast":
            if let v = Double(value) { minimumContrast = min(21.0, max(1.0, v)) } else { fail() }
        case "scrollback-limit", "scrollback-limit-bytes":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.isEmpty {
                scrollbackLimit = 50_000_000
            } else if trimmed == "unlimited" {
                scrollbackLimit = UInt64.max
            } else if let v = UInt64(trimmed) {
                scrollbackLimit = v
            } else { fail() }
        case "scrollback-limit-lines":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.isEmpty || trimmed == "unlimited" {
                scrollbackLimitLines = nil
            } else if let v = UInt64(trimmed) {
                scrollbackLimitLines = v
            } else { fail() }
        case "scrollback-compression":
            if let v = Self.parseStrictBool(value) { scrollbackCompression = v } else { fail() }
        case "image-storage-limit":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, trimmed.allSatisfy({ $0.isASCII && $0.isNumber }),
               let v = UInt64(trimmed), v <= UInt64(UInt32.max) {
                imageStorageLimit = UInt32(v)
            } else if !trimmed.isEmpty {
                fail()
            }
        case "grapheme-width-method":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let method = GraphemeWidthMethod(rawValue: lower) {
                graphemeWidthMethod = method
            } else { fail() }
        case "clipboard-read":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let policy = ClipboardReadPolicy(rawValue: trimmed) {
                clipboardRead = policy
            } else if trimmed.isEmpty {
                clipboardRead = .ask
            } else { fail() }
        case "clipboard-write":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let policy = ClipboardReadPolicy(rawValue: trimmed) {
                clipboardWrite = policy
            } else if trimmed.isEmpty {
                clipboardWrite = .allow
            } else { fail("invalid value \"\(value)\" for \"clipboard-write\": expected ask, allow, or deny") }
        case "clipboard-write-limit-bytes":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            if trimmed.isEmpty {
                clipboardWriteLimitBytes = GuiConfig.defaultClipboardWriteLimitBytes
            } else if lower == "unlimited" {
                clipboardWriteLimitBytes = nil
            } else if let v = Self.parseUnsigned(trimmed, as: UInt64.self) {
                clipboardWriteLimitBytes = v
            } else {
                fail("invalid value \"\(value)\" for \"clipboard-write-limit-bytes\": expected a non-negative integer or \"unlimited\"")
            }
        case "clipboard-codepoint-map":
            let raw = Self.stripOuterQuotes(value)
            if raw.isEmpty {
                clipboardCodepointMap = ClipboardCodepointMap()
            } else {
                switch ClipboardCodepointMap.parse(raw) {
                case .success(let entries): clipboardCodepointMap.add(entries: entries)
                case .failure: fail("invalid value \"\(value)\" for \"clipboard-codepoint-map\"")
                }
            }
        case "term":
            let parsed = Self.parseConfigString(value)
            let cleaned = parsed.trimmingCharacters(in: .whitespacesAndNewlines)
            term = cleaned.isEmpty ? "xterm-256color" : cleaned
        case "enquiry-response":
            enquiryResponse = Self.parseConfigString(value)
        case "env":
            applyEnvEntry(Self.stripOuterQuotes(value), fail: fail)
        case "input":
            let raw = Self.stripOuterQuotes(value)
            if raw.isEmpty {
                input.removeAll()
            } else {
                switch TerminalInputSource.parse(raw) {
                case .success(let source): input.append(source)
                case .failure(let error):
                    if error == .invalidEscape {
                        fail("invalid escape in \"input\" value")
                    } else {
                        fail("invalid value \"\(value)\" for \"input\"")
                    }
                }
            }
        case "selection-word-chars":
            let raw = Self.stripOuterQuotes(value)
            if raw.isEmpty {
                selectionWordChars = Self.defaultSelectionWordChars
            } else {
                switch GhosttyConfigString.parseCodepoints(raw) {
                case .success(let codepoints):
                    selectionWordChars = [0] + codepoints
                case .failure:
                    fail("invalid escape sequence in \"selection-word-chars\"")
                }
            }
        case "shell-integration":
            shellIntegration = ShellIntegration.normalizeMode(value)
        case "shell-integration-features":
            shellIntegrationFeatures = ShellIntegrationFeatures.parse(value)
        case "window-padding-x":
            let parts = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            let ints = parts.compactMap { Int($0) }
            if ints.count != parts.count || parts.isEmpty || parts.count > 2 {
                fail()
            } else if ints.count == 1 {
                paddingLeft = max(0, ints[0]); paddingRight = max(0, ints[0])
            } else if ints.count >= 2 {
                paddingLeft = max(0, ints[0]); paddingRight = max(0, ints[1])
            }
        case "window-padding-y":
            let parts = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            let ints = parts.compactMap { Int($0) }
            if ints.count != parts.count || parts.isEmpty || parts.count > 2 {
                fail()
            } else if ints.count == 1 {
                paddingTop = max(0, ints[0]); paddingBottom = max(0, ints[0])
            } else if ints.count >= 2 {
                paddingTop = max(0, ints[0]); paddingBottom = max(0, ints[1])
            }
        case "window-padding-balance":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            switch lower {
            case "true", "1", "t", "yes", "on": windowPaddingBalance = .enabled
            case "equal": windowPaddingBalance = .equal
            case "false", "0", "f", "no", "off": windowPaddingBalance = .disabled
            default: fail(); windowPaddingBalance = .disabled
            }
        case "window-padding-color":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let mode = WindowPaddingColorMode(rawValue: lower) {
                windowPaddingColor = mode
            } else { fail() }
        case "window-new-tab-position":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower == "end" || lower == "current" {
                newTabPosition = lower
            } else { fail(); newTabPosition = "current" }
        case "tab-inherit-working-directory":
            invalidBool(); tabInheritWorkingDirectory = parseBool(value, default: true)
        case "split-inherit-working-directory":
            invalidBool(); splitInheritWorkingDirectory = parseBool(value, default: true)
        case "window-inherit-working-directory":
            invalidBool(); windowInheritWorkingDirectory = parseBool(value, default: true)
        case "copy-on-select":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let mode = CopyOnSelect.parse(lower) {
                copyOnSelect = mode
            } else { fail() }
        case "clipboard-trim-trailing-spaces":
            invalidBool(); clipboardTrimTrailingSpaces = parseBool(value, default: true)
        case "clipboard-paste-protection":
            invalidBool(); pasteProtection = parseBool(value, default: true)
        case "clipboard-paste-bracketed-safe":
            invalidBool(); pasteBracketedSafe = parseBool(value, default: true)
        case "selection-clear-on-typing":
            invalidBool(); selectionClearOnTyping = parseBool(value, default: true)
        case "selection-clear-on-copy":
            invalidBool(); selectionClearOnCopy = parseBool(value, default: false)
        case "right-click-action":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["context-menu", "paste", "copy", "copy-or-paste", "ignore"].contains(lower) {
                rightClickAction = lower
            } else { fail(); rightClickAction = "context-menu" }
        case "middle-click-action":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["primary-paste", "clipboard-paste", "ignore"].contains(lower) {
                middleClickAction = lower
            } else { fail(); middleClickAction = "primary-paste" }
        case "mouse-reporting":
            invalidBool(); mouseReporting = parseBool(value, default: true)
        case "mouse-shift-capture":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["false", "true", "always", "never"].contains(lower) {
                mouseShiftCapture = lower
            } else { fail() }
        case "mouse-scroll-multiplier":
            switch MouseScrollMultiplier.parse(value) {
            case .success(let multiplier): mouseScrollMultiplier = multiplier
            case .failure: fail()
            }
        case "mouse-hide-while-typing":
            invalidBool(); mouseHideWhileTyping = parseBool(value, default: false)
        case "scroll-to-bottom":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let validTokens: Set<String> = [
                "true", "false", "yes", "no", "1", "0", "on", "off",
                "keystroke", "no-keystroke", "output", "no-output",
            ]
            if trimmed.isEmpty {
                scrollToBottom = ScrollToBottomOption()
            } else {
                let tokens = trimmed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                var option = ScrollToBottomOption()
                if ["true", "yes", "1", "on"].contains(trimmed) {
                    option = ScrollToBottomOption(keystroke: true, output: true)
                } else if ["false", "no", "0", "off"].contains(trimmed) {
                    option = ScrollToBottomOption(keystroke: false, output: false)
                } else {
                    for token in tokens {
                        switch token {
                        case "keystroke": option.keystroke = true
                        case "no-keystroke": option.keystroke = false
                        case "output": option.output = true
                        case "no-output": option.output = false
                        default: fail()
                        }
                    }
                }
                scrollToBottom = option
            }
        case "window-step-resize":
            invalidBool(); windowStepResize = parseBool(value, default: false)
        case "link-url":
            invalidBool(); linkUrl = parseBool(value, default: true)
        case "link-osc8":
            invalidBool(); linkOsc8 = parseBool(value, default: true)
        case "link-previews":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.isEmpty {
                linkPreviews = .on
            } else if let option = LinkPreviewsOption(rawValue: trimmed) {
                linkPreviews = option
            } else {
                fail("invalid value \"\(value)\" for \"link-previews\": expected false, true, or osc8")
            }
        case "drag-handle":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ["auto", "always", "never"].contains(lower) {
                dragHandle = lower
            } else { fail() }
        case "focus-follows-mouse":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                focusFollowsMouse = false
            } else if let flag = Self.normalizedBool(trimmed) {
                focusFollowsMouse = flag
            } else { fail() }
        case "click-repeat-interval":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                clickRepeatInterval = 0
            } else if let v = Self.parseUnsigned(trimmed, as: UInt32.self) {
                clickRepeatInterval = v
            } else { fail() }
        case "scrollbar":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.isEmpty {
                scrollbar = .system
            } else if let mode = ScrollbarVisibility(rawValue: trimmed) {
                scrollbar = mode
            } else { fail() }
        case "window-vsync":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                windowVsync = true
            } else if let flag = Self.normalizedBool(trimmed) {
                windowVsync = flag
            } else { fail() }
        case "window-decoration":
            switch WindowDecoration.parse(value) {
            case .success(let decoration): windowDecoration = decoration
            case .failure: fail()
            }
        case "window-width":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                windowWidth = 0
            } else if let v = Self.parseUnsigned(trimmed, as: UInt32.self) {
                windowWidth = v > 0 ? max(10, v) : 0
            } else { fail() }
        case "window-height":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                windowHeight = 0
            } else if let v = Self.parseUnsigned(trimmed, as: UInt32.self) {
                windowHeight = v > 0 ? max(4, v) : 0
            } else { fail() }
        case "window-position-x":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                windowPositionX = nil
            } else if let v = Int16(trimmed) {
                windowPositionX = v
            } else { fail() }
        case "window-position-y":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                windowPositionY = nil
            } else if let v = Int16(trimmed) {
                windowPositionY = v
            } else { fail() }
        case "maximize":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                maximize = false
            } else if let flag = Self.normalizedBool(trimmed) {
                maximize = flag
            } else { fail() }
        case "fullscreen":
            switch FullscreenMode.parse(value) {
            case .success(let mode): fullscreen = mode
            case .failure: fail()
            }
        case "window-title-font-family":
            let trimmed = Self.stripOuterQuotes(value)
            windowTitleFontFamily = trimmed.isEmpty ? nil : trimmed
        case "window-subtitle":
            switch WindowSubtitleMode.parse(value) {
            case .success(let mode): windowSubtitle = mode
            case .failure: fail()
            }
        case "window-inherit-font-size":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                windowInheritFontSize = true
            } else if let flag = Self.normalizedBool(trimmed) {
                windowInheritFontSize = flag
            } else { fail() }
        case "initial-command":
            let trimmed = Self.stripOuterQuotes(value)
            if trimmed.isEmpty {
                initialCommand = nil
            } else {
                switch TerminalCommandSpec.parse(trimmed) {
                case .success(let spec): initialCommand = spec
                case .failure: fail()
                }
            }
        case "title-report":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                titleReport = false
            } else if let flag = Self.normalizedBool(trimmed) {
                titleReport = flag
            } else { fail() }
        case "vt-window-resize-allowed":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                vtWindowResizeAllowed = false
            } else if let flag = Self.normalizedBool(trimmed) {
                vtWindowResizeAllowed = flag
            } else { fail() }
        case "wait-after-command":
            invalidBool(); waitAfterCommand = parseBool(value, default: false)
        case "abnormal-command-exit-runtime":
            if let v = Int(value) { abnormalCommandExitRuntime = max(0, min(600_000, v)) } else { fail() }
        case "desktop-notifications":
            invalidBool(); desktopNotifications = parseBool(value, default: true)
        case "progress-style":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                progressStyle = true
            } else if let flag = Self.normalizedBool(trimmed) {
                progressStyle = flag
            } else { fail() }
        case "bell-features":
            switch BellFeatures.parse(Self.stripOuterQuotes(value)) {
            case .success(let features): bellFeatures = features
            case .failure:
                fail("invalid value \"\(value)\" for \"bell-features\"")
            }
        case "bell-audio-path":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                bellAudioPath = nil
            } else if let parsed = Self.parsePathValue(trimmed) {
                if parsed.path.isEmpty {
                    bellAudioPath = nil
                } else {
                    var path = parsed.path
                    if path.hasPrefix("~/") || path == "~" {
                        path = Self.expandTilde(path)
                    } else if !path.hasPrefix("/") {
                        path = baseDirectory.appendingPathComponent(path).standardizedFileURL.path
                    }
                    bellAudioPath = path
                }
            } else { fail() }
        case "bell-audio-volume":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                bellAudioVolume = 0.5
            } else if let v = Double(trimmed), v.isFinite {
                bellAudioVolume = min(1.0, max(0.0, v))
            } else { fail() }
        case "notify-on-command-finish":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.isEmpty {
                notifyOnCommandFinish = .never
            } else if let mode = NotifyOnCommandFinish(rawValue: trimmed) {
                notifyOnCommandFinish = mode
            } else {
                fail("invalid value \"\(value)\" for \"notify-on-command-finish\": expected never, unfocused, or always")
            }
        case "notify-on-command-finish-action":
            switch NotifyOnCommandFinishAction.parse(Self.stripOuterQuotes(value)) {
            case .success(let action): notifyOnCommandFinishAction = action
            case .failure:
                fail("invalid value \"\(value)\" for \"notify-on-command-finish-action\": expected bell, notify or no- prefixed tokens")
            }
        case "notify-on-command-finish-after":
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                notifyOnCommandFinishAfter = .defaultNotifyAfter
            } else if let duration = GhosttyDuration.parse(trimmed) {
                notifyOnCommandFinishAfter = duration
            } else {
                fail("invalid duration \"\(value)\" for \"notify-on-command-finish-after\"")
            }
        case "quick-terminal-position":
            let lower = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let pos = QuickTerminalPosition(rawValue: lower) {
                quickTerminalPosition = pos
            } else { fail(); quickTerminalPosition = .top }
        case "quick-terminal-size":
            quickTerminalSize = value
        case "quick-terminal-autohide":
            invalidBool(); quickTerminalAutohide = parseBool(value, default: true)
        default:
            fail("unknown configuration key \"\(key)\"")
        }
        return problems.isEmpty ? nil : problems.joined(separator: "; ")
    }

    private mutating func applyEnvEntry(_ raw: String, fail: (String?) -> Void) {
        if raw.isEmpty {
            env.removeAll()
            return
        }
        guard let eq = raw.firstIndex(of: "=") else {
            fail("invalid value \"\(raw)\" for \"env\": expected KEY=VALUE")
            return
        }
        let key = raw[..<eq].trimmingCharacters(in: .whitespaces)
        let value = raw[raw.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else {
            fail("invalid value \"\(raw)\" for \"env\": empty variable name")
            return
        }
        if value.isEmpty {
            env.removeValue(forKey: key)
        } else {
            env[key] = value
        }
    }


    private static let supportedKeys: Set<String> = [
        "abnormal-command-exit-runtime",
        "adjust-box-thickness",
        "adjust-cell-height",
        "adjust-cell-width",
        "adjust-cursor-height",
        "adjust-cursor-thickness",
        "adjust-font-baseline",
        "adjust-icon-height",
        "adjust-overline-position",
        "adjust-overline-thickness",
        "adjust-strikethrough-position",
        "adjust-strikethrough-thickness",
        "adjust-underline-position",
        "adjust-underline-thickness",
        "alpha-blending",
        "auto-update",
        "background",
        "background-blur",
        "background-image",
        "background-image-fit",
        "background-image-opacity",
        "background-image-position",
        "background-image-repeat",
        "background-opacity",
        "background-opacity-cells",
        "bell-audio-path",
        "bell-audio-volume",
        "bell-features",
        "bold-color",
        "click-repeat-interval",
        "clipboard-codepoint-map",
        "clipboard-paste-bracketed-safe",
        "clipboard-paste-protection",
        "clipboard-read",
        "clipboard-trim-trailing-spaces",
        "clipboard-write",
        "clipboard-write-limit-bytes",
        "command",
        "compact",
        "config-file",
        "confirm-close-surface",
        "copy-on-select",
        "cursor-click-to-move",
        "cursor-color",
        "cursor-opacity",
        "cursor-style",
        "cursor-style-blink",
        "cursor-text",
        "custom-shader",
        "custom-shader-animation",
        "desktop-notifications",
        "drag-handle",
        "enquiry-response",
        "env",
        "faint-opacity",
        "focus-follows-mouse",
        "font-codepoint-map",
        "font-family",
        "font-family-bold",
        "font-family-bold-italic",
        "font-family-italic",
        "font-feature",
        "font-shaping-break",
        "font-size",
        "font-style",
        "font-style-bold",
        "font-style-bold-italic",
        "font-style-italic",
        "font-synthetic-style",
        "font-thicken",
        "font-thicken-strength",
        "font-variation",
        "font-variation-bold",
        "font-variation-bold-italic",
        "font-variation-italic",
        "foreground",
        "fullscreen",
        "grapheme-width-method",
        "image-storage-limit",
        "initial-command",
        "input",
        "key-remap",
        "keybind",
        "macos-shortcuts",
        "language",
        "link",
        "link-osc8",
        "link-previews",
        "link-url",
        "maximize",
        "middle-click-action",
        "minimum-contrast",
        "mouse-hide-while-typing",
        "mouse-reporting",
        "mouse-scroll-multiplier",
        "mouse-shift-capture",
        "notify-on-command-finish",
        "notify-on-command-finish-action",
        "notify-on-command-finish-after",
        "palette",
        "palette-generate",
        "palette-harmonious",
        "pane-header",
        "progress-style",
        "quick-terminal-autohide",
        "quick-terminal-position",
        "quick-terminal-size",
        "right-click-action",
        "scroll-to-bottom",
        "scrollback-compression",
        "scrollback-limit",
        "scrollback-limit-bytes",
        "scrollback-limit-lines",
        "scrollbar",
        "search-background",
        "search-foreground",
        "search-selected-background",
        "search-selected-foreground",
        "selection-background",
        "selection-clear-on-copy",
        "selection-clear-on-typing",
        "selection-foreground",
        "selection-word-chars",
        "shell-integration",
        "shell-integration-features",
        "sidebar-width-left",
        "sidebar-width-right",
        "split-divider-color",
        "split-inherit-working-directory",
        "split-preserve-zoom",
        "tab-inherit-working-directory",
        "tab-position",
        "term",
        "theme",
        "title",
        "title-report",
        "unfocused-split-fill",
        "unfocused-split-opacity",
        "vt-window-resize-allowed",
        "wait-after-command",
        "window-background-opacity",
        "window-colorspace",
        "window-decoration",
        "window-height",
        "window-inherit-font-size",
        "window-inherit-working-directory",
        "window-new-tab-position",
        "window-padding-balance",
        "window-padding-color",
        "window-padding-x",
        "window-padding-y",
        "window-position-x",
        "window-position-y",
        "window-save-state",
        "window-show-tab-bar",
        "window-step-resize",
        "window-subtitle",
        "window-theme",
        "window-title-font-family",
        "window-vsync",
        "window-width",
        "working-directory",
    ]

    private static let ghosttyKnownKeys: Set<String> = [
        "_xdg-terminal-exec",
        "abnormal-command-exit-runtime",
        "adjust-box-thickness",
        "adjust-cell-height",
        "adjust-cell-width",
        "adjust-cursor-height",
        "adjust-cursor-thickness",
        "adjust-font-baseline",
        "adjust-icon-height",
        "adjust-overline-position",
        "adjust-overline-thickness",
        "adjust-strikethrough-position",
        "adjust-strikethrough-thickness",
        "adjust-underline-position",
        "adjust-underline-thickness",
        "adw-toolbar-style",
        "alpha-blending",
        "app-notifications",
        "async-backend",
        "auto-update",
        "auto-update-channel",
        "background",
        "background-blur",
        "background-blur-radius",
        "background-image",
        "background-image-fit",
        "background-image-opacity",
        "background-image-position",
        "background-image-repeat",
        "background-opacity",
        "background-opacity-cells",
        "bell-audio-path",
        "bell-audio-volume",
        "bell-features",
        "bold-color",
        "bold-is-bright",
        "class",
        "click-repeat-interval",
        "clipboard-codepoint-map",
        "clipboard-paste-bracketed-safe",
        "clipboard-paste-protection",
        "clipboard-read",
        "clipboard-trim-trailing-spaces",
        "clipboard-write",
        "clipboard-write-limit-bytes",
        "command",
        "command-palette-entry",
        "config-default-files",
        "config-file",
        "confirm-close-surface",
        "copy-on-select",
        "cursor-click-to-move",
        "cursor-color",
        "cursor-invert-fg-bg",
        "cursor-opacity",
        "cursor-style",
        "cursor-style-blink",
        "cursor-text",
        "custom-shader",
        "custom-shader-animation",
        "desktop-notifications",
        "drag-handle",
        "enquiry-response",
        "env",
        "faint-opacity",
        "focus-follows-mouse",
        "font-codepoint-map",
        "font-family",
        "font-family-bold",
        "font-family-bold-italic",
        "font-family-italic",
        "font-feature",
        "font-shaping-break",
        "font-size",
        "font-style",
        "font-style-bold",
        "font-style-bold-italic",
        "font-style-italic",
        "font-synthetic-style",
        "font-thicken",
        "font-thicken-strength",
        "font-variation",
        "font-variation-bold",
        "font-variation-bold-italic",
        "font-variation-italic",
        "foreground",
        "freetype-load-flags",
        "fullscreen",
        "grapheme-width-method",
        "gtk-custom-css",
        "gtk-horizontal-tab-scroll",
        "gtk-opengl-debug",
        "gtk-quick-terminal-layer",
        "gtk-quick-terminal-namespace",
        "gtk-single-instance",
        "gtk-tabs-inverted",
        "gtk-tabs-location",
        "gtk-titlebar",
        "gtk-titlebar-hide-when-maximized",
        "gtk-titlebar-style",
        "gtk-toolbar-style",
        "gtk-wide-tabs",
        "image-storage-limit",
        "initial-command",
        "initial-window",
        "input",
        "key-remap",
        "keybind",
        "language",
        "link",
        "link-osc8",
        "link-previews",
        "link-url",
        "linux-cgroup",
        "linux-cgroup-hard-fail",
        "linux-cgroup-memory-limit",
        "linux-cgroup-processes-limit",
        "macos-applescript",
        "macos-auto-secure-input",
        "macos-custom-icon",
        "macos-dock-drop-behavior",
        "macos-hidden",
        "macos-icon",
        "macos-icon-frame",
        "macos-icon-ghost-color",
        "macos-icon-screen-color",
        "macos-non-native-fullscreen",
        "macos-option-as-alt",
        "macos-secure-input-indication",
        "macos-shortcuts",
        "macos-titlebar-proxy-icon",
        "macos-titlebar-style",
        "macos-window-buttons",
        "macos-window-shadow",
        "maximize",
        "middle-click-action",
        "minimum-contrast",
        "mouse-hide-while-typing",
        "mouse-reporting",
        "mouse-scroll-multiplier",
        "mouse-shift-capture",
        "notify-on-command-finish",
        "notify-on-command-finish-action",
        "notify-on-command-finish-after",
        "osc-color-report-format",
        "palette",
        "palette-generate",
        "palette-harmonious",
        "progress-style",
        "quick-terminal-animation-duration",
        "quick-terminal-autohide",
        "quick-terminal-keyboard-interactivity",
        "quick-terminal-position",
        "quick-terminal-screen",
        "quick-terminal-size",
        "quick-terminal-space-behavior",
        "quit-after-last-window-closed",
        "quit-after-last-window-closed-delay",
        "resize-overlay",
        "resize-overlay-duration",
        "resize-overlay-position",
        "right-click-action",
        "scroll-to-bottom",
        "scrollback-compression",
        "scrollback-limit",
        "scrollback-limit-bytes",
        "scrollback-limit-lines",
        "scrollbar",
        "search-background",
        "search-foreground",
        "search-selected-background",
        "search-selected-foreground",
        "selection-background",
        "selection-clear-on-copy",
        "selection-clear-on-typing",
        "selection-foreground",
        "selection-invert-fg-bg",
        "selection-word-chars",
        "shell-integration",
        "shell-integration-features",
        "split-divider-color",
        "split-inherit-working-directory",
        "split-preserve-zoom",
        "tab-inherit-working-directory",
        "term",
        "theme",
        "title",
        "title-report",
        "undo-timeout",
        "unfocused-split-fill",
        "unfocused-split-opacity",
        "vt-kam-allowed",
        "vt-window-resize-allowed",
        "vt-xt-checksum-extension",
        "vt-xt-checksum-report",
        "wait-after-command",
        "window-colorspace",
        "window-decoration",
        "window-height",
        "window-inherit-font-size",
        "window-inherit-working-directory",
        "window-new-tab-position",
        "window-padding-balance",
        "window-padding-color",
        "window-padding-x",
        "window-padding-y",
        "window-position-x",
        "window-position-y",
        "window-save-state",
        "window-show-tab-bar",
        "window-step-resize",
        "window-subtitle",
        "window-theme",
        "window-title-font-family",
        "window-titlebar-background",
        "window-titlebar-foreground",
        "window-vsync",
        "window-width",
        "working-directory",
        "x11-instance-name",
    ]

    private mutating func parseThemeOption(_ value: String) -> String? {
        let trimmedValue = Self.stripOuterQuotes(value).trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedValue.isEmpty { return nil }
        if trimmedValue.contains("light:") || trimmedValue.contains("dark:") {
            for part in trimmedValue.split(separator: ",") {
                let trimmed = part.trimmingCharacters(in: .whitespaces)
                let lower = trimmed.lowercased()
                if lower.hasPrefix("light:") {
                    let name = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                    if let problem = Self.validateAbsoluteThemePath(name) { return problem }
                    themeLightName = name
                } else if lower.hasPrefix("dark:") {
                    let name = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                    if let problem = Self.validateAbsoluteThemePath(name) { return problem }
                    themeDarkName = name
                }
            }
            return nil
        }
        if let problem = Self.validateAbsoluteThemePath(trimmedValue) { return problem }
        let loaded = ThemeCatalog.shared.load(named: trimmedValue, fallbackLight: false)
        if loaded.isLight {
            themeLightName = trimmedValue
        } else {
            themeDarkName = trimmedValue
        }
        return nil
    }

    /// Absolute theme paths are loaded as theme files. Non-absolute values
    /// must be plain names (no path separators), matching Ghostty.
    private static func validateAbsoluteThemePath(_ name: String) -> String? {
        guard !name.isEmpty else { return nil }
        if name.hasPrefix("/") || name.hasPrefix("~/") {
            let expanded = name.hasPrefix("~/") ? expandTilde(name) : name
            var info = stat()
            if stat(expanded, &info) != 0 {
                return "failed to load theme from the path \"\(name)\""
            }
            guard (info.st_mode & S_IFMT) == S_IFREG else {
                return "not reading theme from \"\(name)\": it is not a regular file"
            }
            return nil
        }
        if name.contains("/") {
            return "theme \"\(name)\" cannot include path separators unless it is an absolute path"
        }
        return nil
    }

    private static func parseCustomShaderPath(_ value: String, baseDirectory: URL) -> String? {
        var body = value
        let optional = body.hasPrefix("?")
        if optional { body.removeFirst() }
        if body.hasPrefix("\""), body.hasSuffix("\""), body.count >= 2 {
            body.removeFirst()
            body.removeLast()
        }
        body = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if body.isEmpty { return optional ? nil : "" }
        if body.hasPrefix("~/") {
            body = FileManager.default.homeDirectoryForCurrentUser.path + String(body.dropFirst())
        } else if !body.hasPrefix("/") {
            body = baseDirectory.appendingPathComponent(body).standardizedFileURL.path
        }
        return body
    }

    private func parseBool(_ value: String, default fallback: Bool) -> Bool {
        switch value.lowercased() {
        case "true", "yes", "1", "on": return true
        case "false", "no", "0", "off": return false
        default: return fallback
        }
    }

    private static func parseStrictBool(_ value: String) -> Bool? {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "true", "yes", "1", "on": return true
        case "false", "no", "0", "off": return false
        default: return nil
        }
    }

    /// Ghostty string values may be wrapped in matching double quotes. Decode
    /// the common Zig string escapes so quoted responses such as
    /// `enquiry-response = "hello\\r"` reach the terminal as intended.
    static func parseConfigString(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, trimmed.hasPrefix("\""), trimmed.hasSuffix("\"") else {
            return raw
        }
        let body = Array(trimmed.dropFirst().dropLast().utf8)
        var out: [UInt8] = []
        var i = 0
        func hexValue(_ b: UInt8) -> UInt8? {
            switch b {
            case 48...57: return b - 48
            case 65...70: return b - 55
            case 97...102: return b - 87
            default: return nil
            }
        }
        while i < body.count {
            let b = body[i]
            if b != 92 || i + 1 >= body.count {
                out.append(b)
                i += 1
                continue
            }
            i += 1
            let esc = body[i]
            i += 1
            switch esc {
            case 110: out.append(10) // n
            case 114: out.append(13) // r
            case 116: out.append(9) // t
            case 92: out.append(92) // backslash
            case 34: out.append(34) // quote
            case 39: out.append(39) // apostrophe
            case 48: out.append(0) // 0
            case 120: // xNN
                if i + 1 < body.count, let hi = hexValue(body[i]), let lo = hexValue(body[i + 1]) {
                    out.append(hi << 4 | lo)
                    i += 2
                } else {
                    out.append(120)
                }
            case 117 where i + 1 < body.count && body[i] == 123: // u{...}
                var j = i + 1
                var code: UInt32 = 0
                var valid = false
                while j < body.count, body[j] != 125 {
                    guard let h = hexValue(body[j]), code <= 0x10FFFF >> 4 else { valid = false; break }
                    code = code << 4 | UInt32(h)
                    valid = true
                    j += 1
                }
                if valid, j < body.count, body[j] == 125, let scalar = UnicodeScalar(code) {
                    out.append(contentsOf: Array(String(scalar).utf8))
                    i = j + 1
                } else {
                    out.append(117)
                }
            default:
                out.append(esc)
            }
        }
        return String(bytes: out, encoding: .utf8) ?? String(decoding: out, as: UTF8.self)
    }

    private static func parsePaletteEntry(_ value: String) -> (index: Int, color: Rgb)? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        var cIndex = 0
        var rgb = GhosttyColorRgb()
        let ok = trimmed.withCString { ptr in
            ghostty_color_parse_palette_entry(ptr, trimmed.utf8.count, &cIndex, &rgb) == GHOSTTY_SUCCESS
        }
        if ok {
            return (Int(cIndex), Rgb(rgb.r, rgb.g, rgb.b))
        }
        guard let eq = trimmed.firstIndex(of: "=") else { return nil }
        let left = trimmed[..<eq].trimmingCharacters(in: .whitespaces)
        let right = trimmed[trimmed.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        guard let index = Int(left), (0..<256).contains(index), let color = Rgb.parse(right) else {
            return nil
        }
        return (index, color)
    }

    private static func normalizeRightClick(_ value: String) -> String {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "context-menu", "paste", "copy", "copy-or-paste", "ignore":
            return value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        default:
            return "context-menu"
        }
    }

    private static func normalizeMiddleClick(_ value: String) -> String {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "clipboard-paste", "ignore":
            return value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        default:
            return "primary-paste"
        }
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

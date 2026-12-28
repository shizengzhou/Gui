import Foundation

struct CoreRgbDTO: Codable {
    var r: UInt8
    var g: UInt8
    var b: UInt8

    init(_ color: Rgb) { r = color.r; g = color.g; b = color.b }
    var rgb: Rgb { Rgb(r, g, b) }
}

struct CoreMetricAdjustDTO: Codable {
    var isPercent: Bool
    var amount: Double

    init(_ value: MetricAdjust) { isPercent = value.isPercent; amount = value.amount }
    var value: MetricAdjust { MetricAdjust(isPercent: isPercent, amount: amount) }
}

struct CoreColorChoiceDTO: Codable {
    var kind: String
    var color: CoreRgbDTO?

    init(_ choice: TerminalColorChoice) {
        switch choice {
        case .color(let rgb):
            kind = "color"
            color = CoreRgbDTO(rgb)
        case .cellForeground:
            kind = "cellForeground"
            color = nil
        case .cellBackground:
            kind = "cellBackground"
            color = nil
        }
    }

    var choice: TerminalColorChoice {
        switch kind {
        case "cellForeground": return .cellForeground
        case "cellBackground": return .cellBackground
        default: return .color(color?.rgb ?? Rgb(0, 0, 0))
        }
    }
}

struct CoreFontVariationDTO: Codable {
    var id: String
    var value: Double

    init(_ variation: FontVariation) { id = variation.id; value = variation.value }
    var variation: FontVariation { FontVariation(id: id, value: value) }
}

struct CoreFontSyntheticStyleDTO: Codable {
    var bold: Bool
    var italic: Bool
    var boldItalic: Bool

    init(_ style: FontSyntheticStyle) {
        bold = style.bold
        italic = style.italic
        boldItalic = style.boldItalic
    }
    var style: FontSyntheticStyle {
        FontSyntheticStyle(bold: bold, italic: italic, boldItalic: boldItalic)
    }
}

struct CoreFontCodepointEntryDTO: Codable {
    var lower: UInt32
    var upper: UInt32
    var family: String

    init(_ entry: FontCodepointMapEntry) {
        lower = entry.lower
        upper = entry.upper
        family = entry.family
    }
    var entry: FontCodepointMapEntry {
        FontCodepointMapEntry(lower: lower, upper: upper, family: family)
    }
}

struct CoreClipboardMapEntryDTO: Codable {
    var lower: UInt32
    var upper: UInt32
    var replacementKind: String
    var replacementCodepoint: UInt32
    var replacement: String

    init(_ entry: ClipboardCodepointMap.Entry) {
        lower = entry.lower
        upper = entry.upper
        switch entry.replacement {
        case .codepoint(let code):
            replacementKind = "codepoint"
            replacementCodepoint = code
            replacement = ""
        case .string(let string):
            replacementKind = "string"
            replacementCodepoint = 0
            replacement = string
        }
    }

    var entry: ClipboardCodepointMap.Entry {
        let replacement: ClipboardCodepointMap.Replacement = replacementKind == "codepoint"
            ? .codepoint(replacementCodepoint)
            : .string(replacement)
        return ClipboardCodepointMap.Entry(lower: lower, upper: upper, replacement: replacement)
    }
}

struct CoreInputSourceDTO: Codable {
    var kind: String
    var path: String
    var base64: String

    init(_ source: TerminalInputSource) {
        switch source {
        case .raw(let data):
            kind = "raw"
            path = ""
            base64 = data.base64EncodedString()
        case .path(let string):
            kind = "path"
            path = string
            base64 = ""
        }
    }

    var source: TerminalInputSource {
        if kind == "path" { return .path(path) }
        return .raw(Data(base64Encoded: base64) ?? Data())
    }
}

struct CoreCommandSpecDTO: Codable {
    var kind: String
    var shell: String
    var direct: [String]?

    init(_ spec: TerminalCommandSpec) {
        switch spec {
        case .shell(let command):
            kind = "shell"
            shell = command
            direct = nil
        case .direct(let args):
            kind = "direct"
            shell = ""
            direct = args
        }
    }

    var spec: TerminalCommandSpec {
        if kind == "direct" { return .direct(direct ?? []) }
        return .shell(shell)
    }
}

struct CoreBackgroundBlurDTO: Codable {
    var kind: String
    var radius: Int

    init(_ option: BackgroundBlurOption) {
        switch option {
        case .disabled:
            kind = "disabled"
            radius = 0
        case .enabled(let value):
            kind = "enabled"
            radius = value
        case .macosGlassRegular:
            kind = "macosGlassRegular"
            radius = 20
        case .macosGlassClear:
            kind = "macosGlassClear"
            radius = 20
        }
    }

    var option: BackgroundBlurOption {
        switch kind {
        case "enabled": return .enabled(radius: radius)
        case "macosGlassRegular": return .macosGlassRegular
        case "macosGlassClear": return .macosGlassClear
        default: return .disabled
        }
    }
}

struct CoreNotifyActionDTO: Codable {
    var bell: Bool
    var notify: Bool

    init(_ action: NotifyOnCommandFinishAction) { bell = action.bell; notify = action.notify }
    var action: NotifyOnCommandFinishAction { NotifyOnCommandFinishAction(bell: bell, notify: notify) }
}

struct CoreScrollToBottomDTO: Codable {
    var keystroke: Bool
    var output: Bool

    init(_ option: ScrollToBottomOption) { keystroke = option.keystroke; output = option.output }
    var option: ScrollToBottomOption { ScrollToBottomOption(keystroke: keystroke, output: output) }
}

struct CoreMouseScrollDTO: Codable {
    var precision: Double
    var discrete: Double

    init(_ value: MouseScrollMultiplier) { precision = value.precision; discrete = value.discrete }
    var value: MouseScrollMultiplier { MouseScrollMultiplier(precision: precision, discrete: discrete) }
}

struct CoreSplitZoomDTO: Codable {
    var navigation: Bool

    init(_ value: SplitPreserveZoom) { navigation = value.navigation }
    var value: SplitPreserveZoom { SplitPreserveZoom(navigation: navigation) }
}

struct CorePaletteOverrideDTO: Codable {
    var index: Int
    var color: CoreRgbDTO
}

struct CoreDiagnosticDTO: Codable {
    var severity: String
    var file: String?
    var line: Int?
    var key: String?
    var message: String

    var diagnostic: ConfigDiagnostic {
        ConfigDiagnostic(
            severity: severity == "warning" ? .warning : .error,
            file: file,
            line: line,
            key: key,
            message: message
        )
    }
}

struct CoreRawEntryDTO: Codable {
    var value: String
    var file: String?
    var line: Int
}

struct CoreConfigParseResultDTO: Codable {
    var config: CoreConfigDTO
    var diagnostics: [CoreDiagnosticDTO]
    var keybindEntries: [CoreRawEntryDTO]
    var keyRemapEntries: [CoreRawEntryDTO]
    var linkEntries: [CoreRawEntryDTO]
}

struct CoreConfigDTO: Codable {
    // General
    var command: String = ""
    var workingDirectory: String = ""
    var windowTitle: String = ""
    var windowSaveState: String = "always"
    var windowStepResize: Bool = false
    var confirmCloseSurface: String = "true"
    var autoUpdate: String = "check"

    // Appearance
    var language: String = "auto"
    var windowThemeMode: String = "system"
    var tabPlacement: String = "top"
    var paneHeader: String = "show"
    var compact: Bool = false
    var tabBarVisibility: String = "always"
    var sidebarWidthLeft: Double = 240
    var sidebarWidthRight: Double = 240
    var themeLightName: String = TerminalTheme.lightThemeName
    var themeDarkName: String = TerminalTheme.darkThemeName
    var windowBackgroundOpacity: Double = 1.0
    var backgroundOpacity: Double = 1.0
    var backgroundBlur: CoreBackgroundBlurDTO = CoreBackgroundBlurDTO(.disabled)
    var backgroundImage: String = ""
    var backgroundImageOpacity: Double = 1.0
    var backgroundImageFit: String = "contain"
    var backgroundImagePosition: String = "center"
    var backgroundImageRepeat: Bool = false
    var unfocusedSplitOpacity: Double = 0.7

    // Terminal
    var fontFamily: String = ""
    var fontFallbackFamilies: [String] = []
    var fontFamilyBold: String = ""
    var fontFamilyItalic: String = ""
    var fontFamilyBoldItalic: String = ""
    var fontStyle: String = "default"
    var fontStyleBold: String = "default"
    var fontStyleItalic: String = "default"
    var fontStyleBoldItalic: String = "default"
    var fontSyntheticStyle: CoreFontSyntheticStyleDTO = CoreFontSyntheticStyleDTO(FontSyntheticStyle())
    var fontShapingBreakCursor: Bool = true
    var fontFeatures: [String] = []
    var fontVariations: [CoreFontVariationDTO] = []
    var fontVariationsBold: [CoreFontVariationDTO] = []
    var fontVariationsItalic: [CoreFontVariationDTO] = []
    var fontVariationsBoldItalic: [CoreFontVariationDTO] = []
    var fontThicken: Bool = false
    var fontThickenStrength: Int = 255
    var fontCodepointMap: [CoreFontCodepointEntryDTO] = []
    var fontSize: Double = 13.0
    var adjustCellWidth: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustCellHeight: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustFontBaseline: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustUnderlinePosition: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustUnderlineThickness: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustStrikethroughPosition: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustStrikethroughThickness: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustOverlinePosition: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustOverlineThickness: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustCursorThickness: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustCursorHeight: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustIconHeight: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var adjustBoxThickness: CoreMetricAdjustDTO = CoreMetricAdjustDTO(.zero)
    var boldColor: CoreRgbDTO?
    var backgroundOverride: CoreRgbDTO?
    var foregroundOverride: CoreRgbDTO?
    var cursorColorOverride: CoreRgbDTO?
    var cursorOpacity: Double = 1.0
    var cursorTextColor: CoreRgbDTO?
    var selectionForegroundOverride: CoreRgbDTO?
    var selectionBackgroundOverride: CoreRgbDTO?
    var searchForeground: CoreColorChoiceDTO = CoreColorChoiceDTO(.color(Rgb(0, 0, 0)))
    var searchBackground: CoreColorChoiceDTO = CoreColorChoiceDTO(.color(Rgb(0xFF, 0xE0, 0x82)))
    var searchSelectedForeground: CoreColorChoiceDTO = CoreColorChoiceDTO(.color(Rgb(0, 0, 0)))
    var searchSelectedBackground: CoreColorChoiceDTO = CoreColorChoiceDTO(.color(Rgb(0xF2, 0xA5, 0x7E)))
    var backgroundOpacityCells: Bool = false
    var paletteOverrides: [CorePaletteOverrideDTO] = []
    var paletteGenerate: Bool = false
    var paletteHarmonious: Bool = false
    var cursorStyle: String = ""
    var cursorBlink: Bool = false
    var cursorClickToMove: Bool = true
    var alphaBlending: String = "native"
    var windowColorspace: String = "srgb"
    var customShaders: [String] = []
    var customShaderAnimation: String = "true"
    var faintOpacity: Double = 0.5
    var minimumContrast: Double = 1.0
    var scrollbackLimit: UInt64 = 50_000_000
    var scrollbackLimitLines: UInt64?
    var scrollbackCompression: Bool = true
    var imageStorageLimit: UInt32 = 320_000_000
    var graphemeWidthMethod: String = "unicode"
    var clipboardRead: String = "ask"
    var clipboardWrite: String = "allow"
    var clipboardWriteLimitBytes: UInt64 = GuiConfig.defaultClipboardWriteLimitBytes
    var clipboardCodepointMap: [CoreClipboardMapEntryDTO] = []
    var term: String = "xterm-256color"
    var enquiryResponse: String = ""
    var env: [String: String] = [:]
    var input: [CoreInputSourceDTO] = []
    var selectionWordChars: [UInt32] = GuiConfig.defaultSelectionWordChars
    var shellIntegration: String = "detect"
    var shellIntegrationCursor: Bool = false
    var shellIntegrationCursorSteady: Bool = false
    var shellIntegrationTitle: Bool = true
    var shellIntegrationSudo: Bool = false
    var shellIntegrationSshEnv: Bool = false
    var shellIntegrationSshTerminfo: Bool = false
    var shellIntegrationPath: Bool = true
    var paddingLeft: Int = 10
    var paddingRight: Int = 10
    var paddingTop: Int = 6
    var paddingBottom: Int = 6
    var windowPaddingBalance: String = "false"
    var windowPaddingColor: String = "background"
    var newTabPosition: String = "current"
    var tabInheritWorkingDirectory: Bool = true
    var splitInheritWorkingDirectory: Bool = true
    var windowInheritWorkingDirectory: Bool = true
    var copyOnSelect: String = "primary"
    var clipboardTrimTrailingSpaces: Bool = true
    var pasteProtection: Bool = true
    var pasteBracketedSafe: Bool = true
    var selectionClearOnTyping: Bool = true
    var selectionClearOnCopy: Bool = false
    var rightClickAction: String = "context-menu"
    var middleClickAction: String = "primary-paste"
    var mouseReporting: Bool = true
    var mouseShiftCapture: String = "false"
    var mouseScrollMultiplier: CoreMouseScrollDTO = CoreMouseScrollDTO(MouseScrollMultiplier())
    var mouseHideWhileTyping: Bool = false
    var scrollToBottom: CoreScrollToBottomDTO = CoreScrollToBottomDTO(ScrollToBottomOption())
    var linkUrl: Bool = true
    var linkOsc8: Bool = true
    var linkPreviews: String = "true"
    var dragHandle: String = "auto"
    var focusFollowsMouse: Bool = false
    var clickRepeatInterval: UInt32 = 0
    var splitPreserveZoom: CoreSplitZoomDTO = CoreSplitZoomDTO(SplitPreserveZoom())
    var unfocusedSplitFill: CoreRgbDTO?
    var splitDividerColor: CoreRgbDTO?
    var scrollbar: String = "system"
    var windowVsync: Bool = true
    var windowDecoration: String = "auto"
    var windowWidth: UInt32 = 0
    var windowHeight: UInt32 = 0
    var windowPositionX: Int16?
    var windowPositionY: Int16?
    var maximize: Bool = false
    var fullscreen: String = "false"
    var windowTitleFontFamily: String?
    var windowSubtitle: String = "false"
    var windowInheritFontSize: Bool = true
    var initialCommand: CoreCommandSpecDTO?
    var titleReport: Bool = false
    var vtWindowResizeAllowed: Bool = false
    var waitAfterCommand: Bool = false
    var abnormalCommandExitRuntime: Int = 250

    // Notifications & bell
    var desktopNotifications: Bool = true
    var notifyOnProgramBlock: Bool = true
    var notifyOnProgramDone: Bool = false
    var notifyOnProgramFail: Bool = true
    var bellAudio: Bool = false
    var bellTitle: Bool = true
    var bellBorder: Bool = false
    var bellAttention: Bool = true
    var bellSystem: Bool = false
    var bellAudioPath: String?
    var bellAudioVolume: Double = 0.5
    var notifyOnCommandFinish: String = "never"
    var notifyOnCommandFinishAction: CoreNotifyActionDTO = CoreNotifyActionDTO(NotifyOnCommandFinishAction())
    var notifyOnCommandFinishAfter: UInt64 = 5_000_000_000
    var progressStyle: Bool = true

    // Quick terminal
    var quickTerminalPosition: String = "top"
    var quickTerminalSize: String = "45%"
    var quickTerminalAutohide: Bool = true

    var macosShortcuts: String = "ask"
    var rawValues: [String: String] = [:]
}

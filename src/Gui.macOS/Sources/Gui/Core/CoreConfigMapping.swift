import Foundation

extension GuiConfig {
    /// Applies the fields parsed by Gui.Core onto `base`, leaving the Swift-only parts
    /// (keybinds, key remaps, link rules, profiles) for the caller to update.
    init(core dto: CoreConfigDTO, base: GuiConfig = GuiConfig()) {
        self = base

        command = dto.command
        workingDirectory = dto.workingDirectory
        windowTitle = dto.windowTitle
        windowSaveState = dto.windowSaveState
        windowStepResize = dto.windowStepResize
        confirmCloseSurface = dto.confirmCloseSurface
        autoUpdate = dto.autoUpdate

        language = GuiLanguage(rawValue: dto.language) ?? .auto
        windowThemeMode = WindowThemeMode(rawValue: dto.windowThemeMode) ?? .system
        tabPlacement = TabPlacement(rawValue: dto.tabPlacement) ?? .top
        paneHeader = PaneHeaderMode(rawValue: dto.paneHeader) ?? .show
        compact = dto.compact
        tabBarVisibility = TabBarVisibility(rawValue: dto.tabBarVisibility) ?? .always
        sidebarWidthLeft = dto.sidebarWidthLeft
        sidebarWidthRight = dto.sidebarWidthRight
        themeLightName = dto.themeLightName
        themeDarkName = dto.themeDarkName
        windowBackgroundOpacity = dto.windowBackgroundOpacity
        backgroundOpacity = dto.backgroundOpacity
        backgroundBlur = dto.backgroundBlur.option
        backgroundImage = dto.backgroundImage
        backgroundImageOpacity = dto.backgroundImageOpacity
        backgroundImageFit = dto.backgroundImageFit
        backgroundImagePosition = dto.backgroundImagePosition
        backgroundImageRepeat = dto.backgroundImageRepeat
        unfocusedSplitOpacity = dto.unfocusedSplitOpacity

        fontFamily = dto.fontFamily
        fontFallbackFamilies = dto.fontFallbackFamilies
        fontFamilyBold = dto.fontFamilyBold
        fontFamilyItalic = dto.fontFamilyItalic
        fontFamilyBoldItalic = dto.fontFamilyBoldItalic
        fontStyle = FontStyleOption.parse(dto.fontStyle)
        fontStyleBold = FontStyleOption.parse(dto.fontStyleBold)
        fontStyleItalic = FontStyleOption.parse(dto.fontStyleItalic)
        fontStyleBoldItalic = FontStyleOption.parse(dto.fontStyleBoldItalic)
        fontSyntheticStyle = dto.fontSyntheticStyle.style
        fontShapingBreakCursor = dto.fontShapingBreakCursor
        fontFeatures = dto.fontFeatures
        fontVariations = dto.fontVariations.map(\.variation)
        fontVariationsBold = dto.fontVariationsBold.map(\.variation)
        fontVariationsItalic = dto.fontVariationsItalic.map(\.variation)
        fontVariationsBoldItalic = dto.fontVariationsBoldItalic.map(\.variation)
        fontThicken = dto.fontThicken
        fontThickenStrength = dto.fontThickenStrength
        fontCodepointMap = dto.fontCodepointMap.map(\.entry)
        fontSize = dto.fontSize
        adjustCellWidth = dto.adjustCellWidth.value
        adjustCellHeight = dto.adjustCellHeight.value
        adjustFontBaseline = dto.adjustFontBaseline.value
        adjustUnderlinePosition = dto.adjustUnderlinePosition.value
        adjustUnderlineThickness = dto.adjustUnderlineThickness.value
        adjustStrikethroughPosition = dto.adjustStrikethroughPosition.value
        adjustStrikethroughThickness = dto.adjustStrikethroughThickness.value
        adjustOverlinePosition = dto.adjustOverlinePosition.value
        adjustOverlineThickness = dto.adjustOverlineThickness.value
        adjustCursorThickness = dto.adjustCursorThickness.value
        adjustCursorHeight = dto.adjustCursorHeight.value
        adjustIconHeight = dto.adjustIconHeight.value
        adjustBoxThickness = dto.adjustBoxThickness.value
        boldColor = dto.boldColor?.rgb
        backgroundOverride = dto.backgroundOverride?.rgb
        foregroundOverride = dto.foregroundOverride?.rgb
        cursorColorOverride = dto.cursorColorOverride?.rgb
        cursorOpacity = dto.cursorOpacity
        cursorTextColor = dto.cursorTextColor?.rgb
        selectionForegroundOverride = dto.selectionForegroundOverride?.rgb
        selectionBackgroundOverride = dto.selectionBackgroundOverride?.rgb
        searchForeground = dto.searchForeground.choice
        searchBackground = dto.searchBackground.choice
        searchSelectedForeground = dto.searchSelectedForeground.choice
        searchSelectedBackground = dto.searchSelectedBackground.choice
        backgroundOpacityCells = dto.backgroundOpacityCells
        paletteOverrides = Dictionary(uniqueKeysWithValues: dto.paletteOverrides.map { ($0.index, $0.color.rgb) })
        paletteGenerate = dto.paletteGenerate
        paletteHarmonious = dto.paletteHarmonious
        cursorStyle = CursorStyleOption(rawValue: dto.cursorStyle) ?? .auto
        cursorBlink = dto.cursorBlink
        cursorClickToMove = dto.cursorClickToMove
        alphaBlending = AlphaBlending(rawValue: dto.alphaBlending) ?? .native
        windowColorspace = WindowColorspace(rawValue: dto.windowColorspace) ?? .srgb
        customShaders = dto.customShaders
        customShaderAnimation = CustomShaderAnimation(rawValue: dto.customShaderAnimation) ?? .focused
        faintOpacity = dto.faintOpacity
        minimumContrast = dto.minimumContrast
        scrollbackLimit = dto.scrollbackLimit
        scrollbackLimitLines = dto.scrollbackLimitLines
        scrollbackCompression = dto.scrollbackCompression
        imageStorageLimit = dto.imageStorageLimit
        graphemeWidthMethod = GraphemeWidthMethod(rawValue: dto.graphemeWidthMethod) ?? .unicode
        clipboardRead = ClipboardReadPolicy(rawValue: dto.clipboardRead) ?? .ask
        clipboardWrite = ClipboardReadPolicy(rawValue: dto.clipboardWrite) ?? .allow
        clipboardWriteLimitBytes = dto.clipboardWriteLimitBytes == UInt64.max ? nil : dto.clipboardWriteLimitBytes
        clipboardCodepointMap = ClipboardCodepointMap(entries: dto.clipboardCodepointMap.map(\.entry))
        term = dto.term
        enquiryResponse = dto.enquiryResponse
        env = dto.env
        input = dto.input.map(\.source)
        selectionWordChars = dto.selectionWordChars
        shellIntegration = dto.shellIntegration
        shellIntegrationFeatures = ShellIntegrationFeatures(
            cursor: dto.shellIntegrationCursor,
            cursorSteady: dto.shellIntegrationCursorSteady,
            title: dto.shellIntegrationTitle,
            sudo: dto.shellIntegrationSudo,
            sshEnv: dto.shellIntegrationSshEnv,
            sshTerminfo: dto.shellIntegrationSshTerminfo,
            path: dto.shellIntegrationPath
        )
        paddingLeft = dto.paddingLeft
        paddingRight = dto.paddingRight
        paddingTop = dto.paddingTop
        paddingBottom = dto.paddingBottom
        windowPaddingBalance = WindowPaddingBalance(rawValue: dto.windowPaddingBalance) ?? .disabled
        windowPaddingColor = WindowPaddingColorMode(rawValue: dto.windowPaddingColor) ?? .background
        newTabPosition = dto.newTabPosition
        tabInheritWorkingDirectory = dto.tabInheritWorkingDirectory
        splitInheritWorkingDirectory = dto.splitInheritWorkingDirectory
        windowInheritWorkingDirectory = dto.windowInheritWorkingDirectory
        copyOnSelect = CopyOnSelect(rawValue: dto.copyOnSelect) ?? .primary
        clipboardTrimTrailingSpaces = dto.clipboardTrimTrailingSpaces
        pasteProtection = dto.pasteProtection
        pasteBracketedSafe = dto.pasteBracketedSafe
        selectionClearOnTyping = dto.selectionClearOnTyping
        selectionClearOnCopy = dto.selectionClearOnCopy
        rightClickAction = dto.rightClickAction
        middleClickAction = dto.middleClickAction
        mouseReporting = dto.mouseReporting
        mouseShiftCapture = dto.mouseShiftCapture
        mouseScrollMultiplier = dto.mouseScrollMultiplier.value
        mouseHideWhileTyping = dto.mouseHideWhileTyping
        scrollToBottom = dto.scrollToBottom.option
        linkUrl = dto.linkUrl
        linkOsc8 = dto.linkOsc8
        linkPreviews = LinkPreviewsOption(rawValue: dto.linkPreviews) ?? .on
        dragHandle = dto.dragHandle
        focusFollowsMouse = dto.focusFollowsMouse
        clickRepeatInterval = dto.clickRepeatInterval
        splitPreserveZoom = dto.splitPreserveZoom.value
        unfocusedSplitFill = dto.unfocusedSplitFill?.rgb
        splitDividerColor = dto.splitDividerColor?.rgb
        scrollbar = ScrollbarVisibility(rawValue: dto.scrollbar) ?? .system
        windowVsync = dto.windowVsync
        windowDecoration = WindowDecoration(rawValue: dto.windowDecoration) ?? .auto
        windowWidth = dto.windowWidth
        windowHeight = dto.windowHeight
        windowPositionX = dto.windowPositionX
        windowPositionY = dto.windowPositionY
        maximize = dto.maximize
        fullscreen = FullscreenMode(rawValue: dto.fullscreen) ?? .off
        windowTitleFontFamily = dto.windowTitleFontFamily
        windowSubtitle = WindowSubtitleMode(rawValue: dto.windowSubtitle) ?? .off
        windowInheritFontSize = dto.windowInheritFontSize
        initialCommand = dto.initialCommand?.spec
        titleReport = dto.titleReport
        vtWindowResizeAllowed = dto.vtWindowResizeAllowed
        waitAfterCommand = dto.waitAfterCommand
        abnormalCommandExitRuntime = dto.abnormalCommandExitRuntime

        desktopNotifications = dto.desktopNotifications
        notifyOnProgramBlock = dto.notifyOnProgramBlock
        notifyOnProgramDone = dto.notifyOnProgramDone
        notifyOnProgramFail = dto.notifyOnProgramFail
        bellAudio = dto.bellAudio
        bellTitle = dto.bellTitle
        bellBorder = dto.bellBorder
        bellAttention = dto.bellAttention
        bellSystem = dto.bellSystem
        bellAudioPath = dto.bellAudioPath
        bellAudioVolume = dto.bellAudioVolume
        notifyOnCommandFinish = NotifyOnCommandFinish(rawValue: dto.notifyOnCommandFinish) ?? .never
        notifyOnCommandFinishAction = dto.notifyOnCommandFinishAction.action
        notifyOnCommandFinishAfter = GhosttyDuration(nanoseconds: dto.notifyOnCommandFinishAfter)
        progressStyle = dto.progressStyle

        quickTerminalPosition = QuickTerminalPosition(rawValue: dto.quickTerminalPosition) ?? .top
        quickTerminalSize = dto.quickTerminalSize
        quickTerminalAutohide = dto.quickTerminalAutohide

        macosShortcuts = MacShortcutsOption(rawValue: dto.macosShortcuts) ?? .ask
        rawValues = dto.rawValues
    }

    func coreDTO() -> CoreConfigDTO {
        var dto = CoreConfigDTO()

        dto.command = command
        dto.workingDirectory = workingDirectory
        dto.windowTitle = windowTitle
        dto.windowSaveState = windowSaveState
        dto.windowStepResize = windowStepResize
        dto.confirmCloseSurface = confirmCloseSurface
        dto.autoUpdate = autoUpdate

        dto.language = language.rawValue
        dto.windowThemeMode = windowThemeMode.rawValue
        dto.tabPlacement = tabPlacement.rawValue
        dto.paneHeader = paneHeader.rawValue
        dto.compact = compact
        dto.tabBarVisibility = tabBarVisibility.rawValue
        dto.sidebarWidthLeft = sidebarWidthLeft
        dto.sidebarWidthRight = sidebarWidthRight
        dto.themeLightName = themeLightName
        dto.themeDarkName = themeDarkName
        dto.windowBackgroundOpacity = windowBackgroundOpacity
        dto.backgroundOpacity = backgroundOpacity
        dto.backgroundBlur = CoreBackgroundBlurDTO(backgroundBlur)
        dto.backgroundImage = backgroundImage
        dto.backgroundImageOpacity = backgroundImageOpacity
        dto.backgroundImageFit = backgroundImageFit
        dto.backgroundImagePosition = backgroundImagePosition
        dto.backgroundImageRepeat = backgroundImageRepeat
        dto.unfocusedSplitOpacity = unfocusedSplitOpacity

        dto.fontFamily = fontFamily
        dto.fontFallbackFamilies = fontFallbackFamilies
        dto.fontFamilyBold = fontFamilyBold
        dto.fontFamilyItalic = fontFamilyItalic
        dto.fontFamilyBoldItalic = fontFamilyBoldItalic
        dto.fontStyle = coreFontStyle(fontStyle)
        dto.fontStyleBold = coreFontStyle(fontStyleBold)
        dto.fontStyleItalic = coreFontStyle(fontStyleItalic)
        dto.fontStyleBoldItalic = coreFontStyle(fontStyleBoldItalic)
        dto.fontSyntheticStyle = CoreFontSyntheticStyleDTO(fontSyntheticStyle)
        dto.fontShapingBreakCursor = fontShapingBreakCursor
        dto.fontFeatures = fontFeatures
        dto.fontVariations = fontVariations.map(CoreFontVariationDTO.init)
        dto.fontVariationsBold = fontVariationsBold.map(CoreFontVariationDTO.init)
        dto.fontVariationsItalic = fontVariationsItalic.map(CoreFontVariationDTO.init)
        dto.fontVariationsBoldItalic = fontVariationsBoldItalic.map(CoreFontVariationDTO.init)
        dto.fontThicken = fontThicken
        dto.fontThickenStrength = fontThickenStrength
        dto.fontCodepointMap = fontCodepointMap.map(CoreFontCodepointEntryDTO.init)
        dto.fontSize = fontSize
        dto.adjustCellWidth = CoreMetricAdjustDTO(adjustCellWidth)
        dto.adjustCellHeight = CoreMetricAdjustDTO(adjustCellHeight)
        dto.adjustFontBaseline = CoreMetricAdjustDTO(adjustFontBaseline)
        dto.adjustUnderlinePosition = CoreMetricAdjustDTO(adjustUnderlinePosition)
        dto.adjustUnderlineThickness = CoreMetricAdjustDTO(adjustUnderlineThickness)
        dto.adjustStrikethroughPosition = CoreMetricAdjustDTO(adjustStrikethroughPosition)
        dto.adjustStrikethroughThickness = CoreMetricAdjustDTO(adjustStrikethroughThickness)
        dto.adjustOverlinePosition = CoreMetricAdjustDTO(adjustOverlinePosition)
        dto.adjustOverlineThickness = CoreMetricAdjustDTO(adjustOverlineThickness)
        dto.adjustCursorThickness = CoreMetricAdjustDTO(adjustCursorThickness)
        dto.adjustCursorHeight = CoreMetricAdjustDTO(adjustCursorHeight)
        dto.adjustIconHeight = CoreMetricAdjustDTO(adjustIconHeight)
        dto.adjustBoxThickness = CoreMetricAdjustDTO(adjustBoxThickness)
        dto.boldColor = boldColor.map(CoreRgbDTO.init)
        dto.backgroundOverride = backgroundOverride.map(CoreRgbDTO.init)
        dto.foregroundOverride = foregroundOverride.map(CoreRgbDTO.init)
        dto.cursorColorOverride = cursorColorOverride.map(CoreRgbDTO.init)
        dto.cursorOpacity = cursorOpacity
        dto.cursorTextColor = cursorTextColor.map(CoreRgbDTO.init)
        dto.selectionForegroundOverride = selectionForegroundOverride.map(CoreRgbDTO.init)
        dto.selectionBackgroundOverride = selectionBackgroundOverride.map(CoreRgbDTO.init)
        dto.searchForeground = CoreColorChoiceDTO(searchForeground)
        dto.searchBackground = CoreColorChoiceDTO(searchBackground)
        dto.searchSelectedForeground = CoreColorChoiceDTO(searchSelectedForeground)
        dto.searchSelectedBackground = CoreColorChoiceDTO(searchSelectedBackground)
        dto.backgroundOpacityCells = backgroundOpacityCells
        dto.paletteOverrides = paletteOverrides
            .sorted { $0.key < $1.key }
            .map { CorePaletteOverrideDTO(index: $0.key, color: CoreRgbDTO($0.value)) }
        dto.paletteGenerate = paletteGenerate
        dto.paletteHarmonious = paletteHarmonious
        dto.cursorStyle = cursorStyle.rawValue
        dto.cursorBlink = cursorBlink
        dto.cursorClickToMove = cursorClickToMove
        dto.alphaBlending = alphaBlending.rawValue
        dto.windowColorspace = windowColorspace.rawValue
        dto.customShaders = customShaders
        dto.customShaderAnimation = customShaderAnimation.rawValue
        dto.faintOpacity = faintOpacity
        dto.minimumContrast = minimumContrast
        dto.scrollbackLimit = scrollbackLimit
        dto.scrollbackLimitLines = scrollbackLimitLines
        dto.scrollbackCompression = scrollbackCompression
        dto.imageStorageLimit = imageStorageLimit
        dto.graphemeWidthMethod = graphemeWidthMethod.rawValue
        dto.clipboardRead = clipboardRead.rawValue
        dto.clipboardWrite = clipboardWrite.rawValue
        dto.clipboardWriteLimitBytes = clipboardWriteLimitBytes ?? UInt64.max
        dto.clipboardCodepointMap = clipboardCodepointMap.entries.map(CoreClipboardMapEntryDTO.init)
        dto.term = term
        dto.enquiryResponse = enquiryResponse
        dto.env = env
        dto.input = input.map(CoreInputSourceDTO.init)
        dto.selectionWordChars = selectionWordChars
        dto.shellIntegration = shellIntegration
        dto.shellIntegrationCursor = shellIntegrationFeatures.cursor
        dto.shellIntegrationCursorSteady = shellIntegrationFeatures.cursorSteady
        dto.shellIntegrationTitle = shellIntegrationFeatures.title
        dto.shellIntegrationSudo = shellIntegrationFeatures.sudo
        dto.shellIntegrationSshEnv = shellIntegrationFeatures.sshEnv
        dto.shellIntegrationSshTerminfo = shellIntegrationFeatures.sshTerminfo
        dto.shellIntegrationPath = shellIntegrationFeatures.path
        dto.paddingLeft = paddingLeft
        dto.paddingRight = paddingRight
        dto.paddingTop = paddingTop
        dto.paddingBottom = paddingBottom
        dto.windowPaddingBalance = windowPaddingBalance.rawValue
        dto.windowPaddingColor = windowPaddingColor.rawValue
        dto.newTabPosition = newTabPosition
        dto.tabInheritWorkingDirectory = tabInheritWorkingDirectory
        dto.splitInheritWorkingDirectory = splitInheritWorkingDirectory
        dto.windowInheritWorkingDirectory = windowInheritWorkingDirectory
        dto.copyOnSelect = copyOnSelect.rawValue
        dto.clipboardTrimTrailingSpaces = clipboardTrimTrailingSpaces
        dto.pasteProtection = pasteProtection
        dto.pasteBracketedSafe = pasteBracketedSafe
        dto.selectionClearOnTyping = selectionClearOnTyping
        dto.selectionClearOnCopy = selectionClearOnCopy
        dto.rightClickAction = rightClickAction
        dto.middleClickAction = middleClickAction
        dto.mouseReporting = mouseReporting
        dto.mouseShiftCapture = mouseShiftCapture
        dto.mouseScrollMultiplier = CoreMouseScrollDTO(mouseScrollMultiplier)
        dto.mouseHideWhileTyping = mouseHideWhileTyping
        dto.scrollToBottom = CoreScrollToBottomDTO(scrollToBottom)
        dto.linkUrl = linkUrl
        dto.linkOsc8 = linkOsc8
        dto.linkPreviews = linkPreviews.rawValue
        dto.dragHandle = dragHandle
        dto.focusFollowsMouse = focusFollowsMouse
        dto.clickRepeatInterval = clickRepeatInterval
        dto.splitPreserveZoom = CoreSplitZoomDTO(splitPreserveZoom)
        dto.unfocusedSplitFill = unfocusedSplitFill.map(CoreRgbDTO.init)
        dto.splitDividerColor = splitDividerColor.map(CoreRgbDTO.init)
        dto.scrollbar = scrollbar.rawValue
        dto.windowVsync = windowVsync
        dto.windowDecoration = windowDecoration.rawValue
        dto.windowWidth = windowWidth
        dto.windowHeight = windowHeight
        dto.windowPositionX = windowPositionX
        dto.windowPositionY = windowPositionY
        dto.maximize = maximize
        dto.fullscreen = fullscreen.rawValue
        dto.windowTitleFontFamily = windowTitleFontFamily
        dto.windowSubtitle = windowSubtitle.rawValue
        dto.windowInheritFontSize = windowInheritFontSize
        dto.initialCommand = initialCommand.map(CoreCommandSpecDTO.init)
        dto.titleReport = titleReport
        dto.vtWindowResizeAllowed = vtWindowResizeAllowed
        dto.waitAfterCommand = waitAfterCommand
        dto.abnormalCommandExitRuntime = abnormalCommandExitRuntime

        dto.desktopNotifications = desktopNotifications
        dto.notifyOnProgramBlock = notifyOnProgramBlock
        dto.notifyOnProgramDone = notifyOnProgramDone
        dto.notifyOnProgramFail = notifyOnProgramFail
        dto.bellAudio = bellAudio
        dto.bellTitle = bellTitle
        dto.bellBorder = bellBorder
        dto.bellAttention = bellAttention
        dto.bellSystem = bellSystem
        dto.bellAudioPath = bellAudioPath
        dto.bellAudioVolume = bellAudioVolume
        dto.notifyOnCommandFinish = notifyOnCommandFinish.rawValue
        dto.notifyOnCommandFinishAction = CoreNotifyActionDTO(notifyOnCommandFinishAction)
        dto.notifyOnCommandFinishAfter = notifyOnCommandFinishAfter.nanoseconds
        dto.progressStyle = progressStyle

        dto.quickTerminalPosition = quickTerminalPosition.rawValue
        dto.quickTerminalSize = quickTerminalSize
        dto.quickTerminalAutohide = quickTerminalAutohide

        dto.macosShortcuts = macosShortcuts.rawValue
        dto.rawValues = rawValues
        return dto
    }

    private func coreFontStyle(_ option: FontStyleOption) -> String {
        switch option {
        case .default: return "default"
        case .disabled: return "false"
        case .name(let value): return value
        }
    }
}

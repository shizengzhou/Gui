import AppKit
import SwiftUI

public enum SettingsPage: String, CaseIterable, Identifiable, Hashable {
    case general
    case appearance
    case terminal
    case profiles
    case notifications
    case keys
    case about

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        case .terminal: return "terminal"
        case .profiles: return "person.crop.rectangle.stack"
        case .notifications: return "bell"
        case .keys: return "keyboard"
        case .about: return "info.circle"
        }
    }

    public func title(_ s: Strings) -> String {
        switch self {
        case .general: return s.navGeneral
        case .appearance: return s.navAppearance
        case .terminal: return s.navTerminal
        case .profiles: return s.navProfiles
        case .notifications: return s.navNotifications
        case .keys: return s.navKeys
        case .about: return s.navAbout
        }
    }
}

public struct SettingsView: View {
    @State private var config: GuiConfig = GuiConfig.load()
    @State private var selectedPage: SettingsPage? = .general
    @State private var searchQuery: String = ""
    @State private var systemIsLight: Bool = (NSApp?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua)

    @State private var editingProfile: TerminalProfile? = nil
    @State private var isAddingProfile: Bool = false

    private var tokens: ThemeTokens {
        config.resolvedTokens(systemIsLight: systemIsLight)
    }

    private var s: Strings {
        Strings(language: config.language)
    }

    public init() {}

    public var body: some View {
        NavigationSplitView {
            List(SettingsPage.allCases, selection: $selectedPage) { page in
                Label(page.title(s), systemImage: page.icon)
                    .tag(page)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 215, max: 260)
            .searchable(text: $searchQuery, placement: .sidebar, prompt: s.settingsSearch)
        } detail: {
            detailContent
                .navigationTitle(currentTitle)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            let url = GuiConfig.configFileURL
                            if !FileManager.default.fileExists(atPath: url.path) {
                                GuiConfig.saveValue("font-size", String(Int(config.fontSize)))
                            }
                            NSWorkspace.shared.open(url)
                        } label: {
                            Label(s.openConfig, systemImage: "doc.text")
                        }
                        .help(GuiConfig.configFileURL.path)
                    }
                }
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 780, minHeight: 540)
        .tint(tokens.accent().swiftUIColor)
        .preferredColorScheme(preferredScheme)
        .onReceive(NotificationCenter.default.publisher(for: .guiConfigDidChange)) { _ in
            config = GuiConfig.load()
        }
        .sheet(isPresented: $isAddingProfile) {
            ProfileEditorSheet(
                profile: editingProfile ?? TerminalProfile(name: "", command: "/bin/zsh", workingDirectory: ""),
                strings: s,
                onSave: { updated in
                    if let idx = config.profiles.firstIndex(where: { $0.id == updated.id }) {
                        config.profiles[idx] = updated
                    } else {
                        config.profiles.append(updated)
                    }
                    config.saveProfiles()
                    broadcast()
                    isAddingProfile = false
                    editingProfile = nil
                },
                onCancel: {
                    isAddingProfile = false
                    editingProfile = nil
                }
            )
        }
    }

    private var preferredScheme: ColorScheme? {
        switch config.windowThemeMode {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }

    private var currentTitle: String {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            return s.zh ? "搜索“\(q)”" : "Search \"\(q)\""
        }
        return (selectedPage ?? .general).title(s)
    }

    @ViewBuilder
    private var detailContent: some View {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            searchResultsView(query: q)
        } else {
            switch selectedPage ?? .general {
            case .general: generalPage
            case .appearance: appearancePage
            case .terminal: terminalPage
            case .profiles: profilesPage
            case .notifications: notificationsPage
            case .keys: keysPage
            case .about: aboutPage
            }
        }
    }

    // MARK: - General

    private var generalPage: some View {
        Form {
            Section {
                Toggle(s.saveWindowState, isOn: Binding(
                    get: { config.windowSaveState != "never" },
                    set: { val in
                        config.windowSaveState = val ? "always" : "never"
                        save("window-save-state", config.windowSaveState)
                    }
                ))

                Picker(s.confirmClose, selection: Binding(
                    get: { config.confirmCloseSurface },
                    set: { val in
                        config.confirmCloseSurface = val
                        save("confirm-close-surface", val)
                    }
                )) {
                    Text(s.confirmRunning).tag("true")
                    Text(s.confirmAlways).tag("always")
                    Text(s.confirmNever).tag("false")
                }

                Toggle(s.autoUpdate, isOn: Binding(
                    get: { config.autoUpdate != "off" },
                    set: { val in
                        config.autoUpdate = val ? "check" : "off"
                        save("auto-update", config.autoUpdate)
                    }
                ))
            }

            Section(s.quickTerminalSection) {
                Picker(s.quickPosition, selection: Binding(
                    get: { config.quickTerminalPosition },
                    set: { val in
                        config.quickTerminalPosition = val
                        save("quick-terminal-position", val.rawValue)
                    }
                )) {
                    ForEach(QuickTerminalPosition.allCases, id: \.self) { pos in
                        Text(pos.rawValue.capitalized).tag(pos)
                    }
                }

                TextField(s.quickSize, text: Binding(
                    get: { config.quickTerminalSize },
                    set: { val in
                        config.quickTerminalSize = val
                        save("quick-terminal-size", val)
                    }
                ))

                Toggle(s.quickAutohide, isOn: Binding(
                    get: { config.quickTerminalAutohide },
                    set: { val in
                        config.quickTerminalAutohide = val
                        save("quick-terminal-autohide", val ? "true" : "false")
                    }
                ))
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Appearance

    private var appearancePage: some View {
        let allThemes = ThemeCatalog.shared.allThemes()
        let lightThemes = allThemes.filter(\.isLight).map(\.name)
        let darkThemes = allThemes.filter { !$0.isLight }.map(\.name)

        return Form {
            Section {
                Picker(s.languageLabel, selection: Binding(
                    get: { config.language },
                    set: { val in
                        config.language = val
                        save("language", val.rawValue)
                    }
                )) {
                    Text(s.zh ? "跟随系统" : "System").tag(GuiLanguage.auto)
                    Text("English").tag(GuiLanguage.en)
                    Text("简体中文").tag(GuiLanguage.zhCN)
                }

                Picker(s.windowAppearance, selection: Binding(
                    get: { config.windowThemeMode },
                    set: { val in
                        config.windowThemeMode = val
                        save("window-theme", val.rawValue)
                    }
                )) {
                    Text(s.zh ? "跟随系统" : "System").tag(WindowThemeMode.system)
                    Text(s.zh ? "浅色" : "Light").tag(WindowThemeMode.light)
                    Text(s.zh ? "深色" : "Dark").tag(WindowThemeMode.dark)
                }

                Picker(s.paneHeader, selection: Binding(
                    get: { config.paneHeader },
                    set: { val in
                        config.paneHeader = val
                        save("pane-header", val.rawValue)
                    }
                )) {
                    Text(s.zh ? "显示" : "Show").tag(PaneHeaderMode.show)
                    Text(s.zh ? "隐藏" : "Hidden").tag(PaneHeaderMode.hidden)
                }

                Toggle(isOn: Binding(
                    get: { config.compact },
                    set: { val in
                        config.compact = val
                        save("compact", val ? "true" : "false")
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.compactMode)
                        Text(s.compactDesc)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section(s.themesSection) {
                Picker(s.lightTheme, selection: Binding(
                    get: { config.themeLightName },
                    set: { val in
                        config.themeLightName = val
                        save("theme", config.canonicalThemeValue)
                    }
                )) {
                    ForEach(lightThemes, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }

                Picker(s.darkTheme, selection: Binding(
                    get: { config.themeDarkName },
                    set: { val in
                        config.themeDarkName = val
                        save("theme", config.canonicalThemeValue)
                    }
                )) {
                    ForEach(darkThemes, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
            }

            Section(s.backgroundSection) {
                LabeledContent(s.windowOpacity) {
                    HStack(spacing: 10) {
                        Slider(value: Binding(
                            get: { config.windowBackgroundOpacity },
                            set: { val in
                                config.windowBackgroundOpacity = val
                                save("window-background-opacity", String(format: "%.2f", val))
                            }
                        ), in: 0.2...1.0)
                        .frame(width: 160)
                        Text("\(Int((config.windowBackgroundOpacity * 100).rounded()))%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }

                LabeledContent(s.terminalOpacity) {
                    HStack(spacing: 10) {
                        Slider(value: Binding(
                            get: { config.backgroundOpacity },
                            set: { val in
                                config.backgroundOpacity = val
                                save("background-opacity", String(format: "%.2f", val))
                            }
                        ), in: 0.2...1.0)
                        .frame(width: 160)
                        Text("\(Int((config.backgroundOpacity * 100).rounded()))%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }

                LabeledContent(s.unfocusedOpacity) {
                    HStack(spacing: 10) {
                        Slider(value: Binding(
                            get: { config.unfocusedSplitOpacity },
                            set: { val in
                                config.unfocusedSplitOpacity = val
                                save("unfocused-split-opacity", String(format: "%.2f", val))
                            }
                        ), in: 0.15...1.0)
                        .frame(width: 160)
                        Text("\(Int((config.unfocusedSplitOpacity * 100).rounded()))%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }

                LabeledContent(s.backgroundImage) {
                    HStack(spacing: 8) {
                        TextField(s.zh ? "图片路径…" : "Image path…", text: Binding(
                            get: { config.backgroundImage },
                            set: { val in
                                config.backgroundImage = val
                                save("background-image", val)
                            }
                        ))
                        .frame(width: 180)
                        Button(s.zh ? "选择…" : "Browse…") {
                            let panel = NSOpenPanel()
                            panel.allowedContentTypes = [.image]
                            panel.allowsMultipleSelection = false
                            if panel.runModal() == .OK, let url = panel.url {
                                config.backgroundImage = url.path
                                save("background-image", url.path)
                            }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Terminal

    private var terminalPage: some View {
        let monoFonts = ["SF Mono", "Menlo", "Monaco", "JetBrains Mono", "Fira Code", "Cascadia Mono", "MesloLGS NF"]
        return Form {
            Section(s.fontSection) {
                LabeledContent(s.fontFamily) {
                    HStack(spacing: 6) {
                        TextField("SF Mono", text: Binding(
                            get: { config.fontFamily },
                            set: { val in
                                config.fontFamily = val
                                save("font-family", val)
                            }
                        ))
                        .frame(width: 160)
                        Menu {
                            ForEach(monoFonts, id: \.self) { name in
                                Button(name) {
                                    config.fontFamily = name
                                    save("font-family", name)
                                }
                            }
                        } label: {
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption)
                        }
                        .frame(width: 28)
                    }
                }

                Stepper(value: Binding(
                    get: { config.fontSize },
                    set: { val in
                        config.fontSize = val
                        save("font-size", String(format: "%.1f", val))
                    }
                ), in: 6...72, step: 0.5) {
                    LabeledContent(s.fontSize) {
                        Text(String(format: "%.1f pt", config.fontSize))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent(s.minimumContrast) {
                    HStack(spacing: 10) {
                        Slider(value: Binding(
                            get: { config.minimumContrast },
                            set: { val in
                                config.minimumContrast = val
                                save("minimum-contrast", String(format: "%.1f", val))
                            }
                        ), in: 1.0...10.0, step: 0.5)
                        .frame(width: 160)
                        Text(String(format: "%.1f", config.minimumContrast))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                }
            }

            Section(s.cursorSection) {
                Picker(s.cursorStyle, selection: Binding(
                    get: { config.cursorStyle },
                    set: { val in
                        config.cursorStyle = val
                        save("cursor-style", val.rawValue)
                    }
                )) {
                    Text(s.zh ? "由程序决定" : "Default").tag(CursorStyleOption.auto)
                    Text(s.zh ? "方块" : "Block").tag(CursorStyleOption.block)
                    Text(s.zh ? "竖线" : "Bar").tag(CursorStyleOption.bar)
                    Text(s.zh ? "下划线" : "Underline").tag(CursorStyleOption.underline)
                    Text(s.zh ? "空心方块" : "Hollow Block").tag(CursorStyleOption.blockHollow)
                }

                Toggle(s.cursorBlink, isOn: Binding(
                    get: { config.cursorBlink },
                    set: { val in
                        config.cursorBlink = val
                        save("cursor-style-blink", val ? "true" : "false")
                    }
                ))
            }

            Section(s.behaviorSection) {
                Toggle(s.inheritCwdTab, isOn: Binding(
                    get: { config.tabInheritWorkingDirectory },
                    set: { val in
                        config.tabInheritWorkingDirectory = val
                        save("tab-inherit-working-directory", val ? "true" : "false")
                    }
                ))

                Toggle(s.inheritCwdSplit, isOn: Binding(
                    get: { config.splitInheritWorkingDirectory },
                    set: { val in
                        config.splitInheritWorkingDirectory = val
                        save("split-inherit-working-directory", val ? "true" : "false")
                    }
                ))

                Picker(s.copyOnSelect, selection: Binding(
                    get: { config.copyOnSelect },
                    set: { val in
                        config.copyOnSelect = val
                        save("copy-on-select", val.configValue)
                    }
                )) {
                    Text(s.copyOnSelectNone).tag(CopyOnSelect.none)
                    Text(s.copyOnSelectPrimary).tag(CopyOnSelect.primary)
                    Text(s.copyOnSelectClipboard).tag(CopyOnSelect.clipboard)
                    Text(s.copyOnSelectBoth).tag(CopyOnSelect.both)
                }

                Toggle(s.trimTrailingSpaces, isOn: Binding(
                    get: { config.clipboardTrimTrailingSpaces },
                    set: { val in
                        config.clipboardTrimTrailingSpaces = val
                        save("clipboard-trim-trailing-spaces", val ? "true" : "false")
                    }
                ))

                Toggle(s.pasteProtection, isOn: Binding(
                    get: { config.pasteProtection },
                    set: { val in
                        config.pasteProtection = val
                        save("clipboard-paste-protection", val ? "true" : "false")
                    }
                ))

                Toggle(s.mouseReporting, isOn: Binding(
                    get: { config.mouseReporting },
                    set: { val in
                        config.mouseReporting = val
                        save("mouse-reporting", val ? "true" : "false")
                    }
                ))

                Toggle(s.selectionClearOnTyping, isOn: Binding(
                    get: { config.selectionClearOnTyping },
                    set: { val in
                        config.selectionClearOnTyping = val
                        save("selection-clear-on-typing", val ? "true" : "false")
                    }
                ))

                Toggle(s.selectionClearOnCopy, isOn: Binding(
                    get: { config.selectionClearOnCopy },
                    set: { val in
                        config.selectionClearOnCopy = val
                        save("selection-clear-on-copy", val ? "true" : "false")
                    }
                ))

                Picker(s.rightClickAction, selection: Binding(
                    get: { config.rightClickAction },
                    set: { val in
                        config.rightClickAction = val
                        save("right-click-action", val)
                    }
                )) {
                    Text(s.rightClickContextMenu).tag("context-menu")
                    Text(s.rightClickCopy).tag("copy")
                    Text(s.rightClickPaste).tag("paste")
                    Text(s.rightClickCopyOrPaste).tag("copy-or-paste")
                    Text(s.rightClickIgnore).tag("ignore")
                }

                Picker(s.shellIntegration, selection: Binding(
                    get: { config.shellIntegration },
                    set: { val in
                        config.shellIntegration = val
                        save("shell-integration", val)
                    }
                )) {
                    Text(s.shellIntegrationAuto).tag("detect")
                    Text(s.shellIntegrationNone).tag("none")
                    Text("zsh").tag("zsh")
                    Text("bash").tag("bash")
                    Text("fish").tag("fish")
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Profiles

    private var profilesPage: some View {
        Form {
            Section {
                ForEach(config.profiles) { profile in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name)
                                .font(.body.weight(.medium))
                            let summary = profile.workingDirectory.isEmpty ? profile.command : "\(profile.command) · \(profile.workingDirectory)"
                            Text(summary)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(s.zh ? "编辑" : "Edit") {
                            editingProfile = profile
                            isAddingProfile = true
                        }
                        if config.profiles.count > 1 {
                            Button(s.delete, role: .destructive) {
                                config.profiles.removeAll { $0.id == profile.id }
                                config.saveProfiles()
                                broadcast()
                            }
                        }
                    }
                }
            } header: {
                HStack {
                    Text(s.zh ? "Shell 启动预设" : "Launch Profiles")
                    Spacer()
                    Button {
                        editingProfile = nil
                        isAddingProfile = true
                    } label: {
                        Label(s.addProfile, systemImage: "plus")
                    }
                    .controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Notifications

    private var notificationsPage: some View {
        Form {
            Section {
                Toggle(s.zh ? "桌面通知 (OSC 9 / 777)" : "Desktop notifications (OSC 9 / 777)", isOn: Binding(
                    get: { config.desktopNotifications },
                    set: { val in
                        config.desktopNotifications = val
                        save("desktop-notifications", val ? "true" : "false")
                    }
                ))

                Toggle(s.zh ? "响铃系统提示音" : "Bell system sound", isOn: Binding(
                    get: { config.bellSystem },
                    set: { val in
                        config.bellSystem = val
                        saveBellFeatures()
                    }
                ))

                Toggle(s.zh ? "响铃音频文件" : "Bell audio file", isOn: Binding(
                    get: { config.bellAudio },
                    set: { val in
                        config.bellAudio = val
                        saveBellFeatures()
                    }
                ))

                Toggle(s.zh ? "响铃提示注意 (Dock 闪烁/角标)" : "Bell attention (Dock/badge)", isOn: Binding(
                    get: { config.bellAttention },
                    set: { val in
                        config.bellAttention = val
                        saveBellFeatures()
                    }
                ))

                Toggle(s.zh ? "响铃时标题显示 🔔" : "Bell title prefix", isOn: Binding(
                    get: { config.bellTitle },
                    set: { val in
                        config.bellTitle = val
                        saveBellFeatures()
                    }
                ))

                Toggle(s.zh ? "响铃边框提示" : "Bell border flash", isOn: Binding(
                    get: { config.bellBorder },
                    set: { val in
                        config.bellBorder = val
                        saveBellFeatures()
                    }
                ))

                Toggle(s.zh ? "OSC 7501 阻塞提醒" : "Program status: Blocked alert", isOn: Binding(
                    get: { config.notifyOnProgramBlock },
                    set: { val in config.notifyOnProgramBlock = val }
                ))
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Keys

    private var keysPage: some View {
        let actions = ActionCatalog.all(strings: s)
        return Form {
            ForEach(ActionGroup.allCases, id: \.self) { group in
                let rows = actions.filter {
                    $0.group == group && (!$0.shortcut.isEmpty || config.keybinds.menuShortcut(forActionID: $0.id) != nil)
                }
                if !rows.isEmpty {
                    Section(group.title(strings: s)) {
                        ForEach(rows) { item in
                            LabeledContent {
                                Text(config.keybinds.menuShortcutLabel(forActionID: item.id) ?? item.shortcut)
                                    .font(.system(.callout, design: .monospaced).weight(.medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .glassEffect(.regular, in: .capsule)
                            } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                    Text(item.id)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - About

    private var aboutPage: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    if let appIcon = NSApp?.applicationIconImage {
                        Image(nsImage: appIcon)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 64, height: 64)
                    } else {
                        Image(systemName: "terminal.fill")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(tokens.accent().swiftUIColor)
                            .frame(width: 58, height: 58)
                            .glassEffect(.regular.tint(tokens.accent().swiftUIColor.opacity(0.18)), in: RoundedRectangle(cornerRadius: 14))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Gui for macOS")
                            .font(.title2.weight(.semibold))
                        Text(s.zh ? "基于 macOS 26+ Liquid Glass 与 libghostty-vt 1.0.2 的原生终端" : "Native macOS 26+ Liquid Glass terminal powered by libghostty-vt 1.0.2")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)

                LabeledContent(s.zh ? "配置文件" : "Config file") {
                    Text(GuiConfig.configFileURL.path)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                LabeledContent(s.zh ? "内置主题数量" : "Bundled themes") {
                    Text("\(ThemeCatalog.shared.allThemes().count)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Search

    private func searchResultsView(query: String) -> some View {
        let q = query.lowercased()
        let entries: [(SettingsPage, String, String)] = [
            (.general, s.saveWindowState, "window-save-state"),
            (.general, s.confirmClose, "confirm-close-surface"),
            (.general, s.quickTerminalSection, "quick-terminal"),
            (.appearance, s.languageLabel, "language"),
            (.appearance, s.windowAppearance, "window-theme"),
            (.appearance, s.paneHeader, "pane-header"),
            (.appearance, s.compactMode, "compact"),
            (.appearance, s.lightTheme, "theme light"),
            (.appearance, s.darkTheme, "theme dark"),
            (.appearance, s.windowOpacity, "window-background-opacity"),
            (.appearance, s.terminalOpacity, "background-opacity"),
            (.appearance, s.backgroundImage, "background-image"),
            (.terminal, s.fontFamily, "font-family"),
            (.terminal, s.fontSize, "font-size"),
            (.terminal, s.cursorStyle, "cursor-style"),
            (.terminal, s.cursorBlink, "cursor-style-blink"),
            (.terminal, s.copyOnSelect, "copy-on-select"),
            (.terminal, s.pasteProtection, "clipboard-paste-protection"),
            (.terminal, s.mouseReporting, "mouse-reporting"),
            (.terminal, s.selectionClearOnTyping, "selection-clear-on-typing"),
            (.terminal, s.selectionClearOnCopy, "selection-clear-on-copy"),
            (.terminal, s.rightClickAction, "right-click-action"),
            (.terminal, s.shellIntegration, "shell-integration"),
            (.profiles, s.navProfiles, "profiles shell"),
            (.notifications, s.navNotifications, "bell notifications osc7501"),
            (.keys, s.navKeys, "keybind shortcuts"),
        ]
        let hits = entries.filter { $0.1.lowercased().contains(q) || $0.2.lowercased().contains(q) }

        return Form {
            if hits.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                Section(s.zh ? "匹配项" : "Matches") {
                    ForEach(Array(hits.enumerated()), id: \.offset) { _, hit in
                        Button {
                            selectedPage = hit.0
                            searchQuery = ""
                        } label: {
                            HStack {
                                Label {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(hit.1)
                                            .foregroundStyle(.primary)
                                        Text("\(hit.0.title(s)) · \(hit.2)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: hit.0.icon)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Persistence

    private func save(_ key: String, _ value: String) {
        GuiConfig.saveValue(key, value)
        broadcast()
    }

    private func saveBellFeatures() {
        save("bell-features", config.bellFeatures.serialized())
    }

    private func broadcast() {
        NotificationCenter.default.post(name: .guiConfigDidChange, object: nil)
    }
}

private struct ProfileEditorSheet: View {
    @State var profile: TerminalProfile
    let strings: Strings
    let onSave: (TerminalProfile) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(strings.zh ? "终端配置" : "Terminal Profile")
                .font(.headline)

            Form {
                TextField(strings.zh ? "名称" : "Name", text: $profile.name)
                TextField(strings.zh ? "命令" : "Command", text: $profile.command)
                TextField(strings.zh ? "工作目录（可选）" : "Working Directory (optional)", text: $profile.workingDirectory)
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button(strings.cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(strings.confirm) {
                    guard !profile.name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    onSave(profile)
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

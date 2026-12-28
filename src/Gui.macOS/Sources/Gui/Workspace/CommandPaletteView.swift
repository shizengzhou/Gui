import SwiftUI

public struct CommandPaletteView: View {
    @Bindable public var store: WorkspaceStore
    @Bindable public var tab: TabModel

    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @State private var themeFilter: ThemeFilter = .all
    @State private var hoveredIndex: Int? = nil
    @FocusState private var inputFocused: Bool

    private enum ThemeFilter: String, CaseIterable {
        case all
        case light
        case dark
    }

    private var filteredCommands: [PaletteAction] {
        ActionCatalog.all(strings: store.strings).filter { $0.inPalette && $0.matches(query: query) }
    }

    private var filteredThemes: [ThemeDescriptor] {
        let all = ThemeCatalog.shared.allThemes()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.filter { desc in
            switch themeFilter {
            case .all: break
            case .light: if !desc.isLight { return false }
            case .dark: if desc.isLight { return false }
            }
            if q.isEmpty { return true }
            return desc.name.lowercased().contains(q)
        }
    }

    public var body: some View {
        let tokens = store.tokens
        let s = store.strings

        ZStack(alignment: .top) {
            // Dismiss backdrop
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .onTapGesture { store.dismissPalette(for: tab) }

            VStack(spacing: 0) {
                // Search header
                HStack(spacing: 8) {
                    if tab.paletteMode == .themes {
                        Button {
                            tab.paletteMode = .commands
                            store.previewThemeDescriptor(nil)
                            query = ""
                            selectedIndex = 0
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(tokens.textBody().swiftUIColor)
                                .frame(width: 22, height: 22)
                                .background(tokens.chipHover().swiftUIColor, in: RoundedRectangle(cornerRadius: ThemeTokens.radiusChip))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13))
                            .foregroundStyle(tokens.textFaint().swiftUIColor)
                    }

                    TextField(
                        tab.paletteMode == .themes ? s.themePickerPlaceholder : s.palettePlaceholder,
                        text: $query
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: ThemeTokens.fontTitle))
                    .foregroundStyle(tokens.textStrong().swiftUIColor)
                    .focused($inputFocused)
                    .onSubmit { executeSelected() }

                    if tab.paletteMode == .themes {
                        themeFilterChips(tokens: tokens, strings: s)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)

                Rectangle()
                    .fill(tokens.panelStroke().swiftUIColor)
                    .frame(height: 1)

                // List body (8 visible rows = 8 * 36 + 12 = 300pt, matching Workspace.Palette.cs)
                if tab.paletteMode == .commands {
                    commandList(tokens: tokens, strings: s)
                } else {
                    themeList(tokens: tokens, strings: s)
                }
            }
            .frame(width: 560)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: .black.opacity(0.28), radius: 28, y: 14)
            .padding(.top, 56)
        }
        .onAppear {
            query = ""
            selectedIndex = 0
            inputFocused = true
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
            previewCurrentThemeIfNeeded()
        }
        .onChange(of: tab.paletteMode) { _, mode in
            query = ""
            selectedIndex = 0
            if mode == .themes {
                previewCurrentThemeIfNeeded()
            }
        }
        .onKeyPress(.escape) {
            store.dismissPalette(for: tab)
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(delta: 1)
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveSelection(delta: -1)
            return .handled
        }
    }

    private func themeFilterChips(tokens: ThemeTokens, strings s: Strings) -> some View {
        HStack(spacing: 4) {
            ForEach(ThemeFilter.allCases, id: \.self) { f in
                let label: String = {
                    switch f {
                    case .all: return s.zh ? "全部" : "All"
                    case .light: return s.zh ? "浅色" : "Light"
                    case .dark: return s.zh ? "深色" : "Dark"
                    }
                }()
                let active = themeFilter == f
                Button {
                    themeFilter = f
                    selectedIndex = 0
                    previewCurrentThemeIfNeeded()
                } label: {
                    Text(label)
                        .font(.system(size: ThemeTokens.fontSmall, weight: active ? .semibold : .regular))
                        .foregroundStyle(active ? tokens.accent().swiftUIColor : tokens.textBody().swiftUIColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            active ? tokens.accentSoft().swiftUIColor : tokens.chipHover().swiftUIColor.opacity(0.5),
                            in: RoundedRectangle(cornerRadius: ThemeTokens.radiusChip)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func commandList(tokens: ThemeTokens, strings s: Strings) -> some View {
        let items = filteredCommands
        if items.isEmpty {
            Text(s.noMatches)
                .font(.system(size: ThemeTokens.fontBody))
                .foregroundStyle(tokens.textFaint().swiftUIColor)
                .frame(maxWidth: .infinity, minHeight: 80)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, action in
                            let selected = idx == selectedIndex
                            let hovered = hoveredIndex == idx
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(action.title)
                                        .font(.system(size: ThemeTokens.fontBody, weight: selected ? .medium : .regular))
                                        .foregroundStyle(tokens.textStrong().swiftUIColor)
                                    if s.zh && action.title != action.englishTitle {
                                        Text(action.englishTitle)
                                            .font(.system(size: ThemeTokens.fontCaption))
                                            .foregroundStyle(tokens.textFaint().swiftUIColor)
                                    }
                                }
                                Spacer()
                                let shortcutLabel = store.config.keybinds.menuShortcutLabel(forActionID: action.id) ?? action.shortcut
                                if !shortcutLabel.isEmpty {
                                    Text(shortcutLabel)
                                        .font(.system(size: ThemeTokens.fontSmall, design: .monospaced))
                                        .foregroundStyle(tokens.textFaint().swiftUIColor)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(tokens.chipHover().swiftUIColor, in: RoundedRectangle(cornerRadius: ThemeTokens.radiusChip))
                                }
                                if action.isSubmenu {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(tokens.textFaint().swiftUIColor)
                                }
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(
                                RoundedRectangle(cornerRadius: ThemeTokens.radiusCard)
                                    .fill(selected ? tokens.accentSoft().swiftUIColor : (hovered ? tokens.chipHover().swiftUIColor : .clear))
                            )
                            .contentShape(Rectangle())
                            .id(idx)
                            .onHover { inside in
                                hoveredIndex = inside ? idx : (hoveredIndex == idx ? nil : hoveredIndex)
                            }
                            .onTapGesture {
                                selectedIndex = idx
                                executeAction(action)
                            }
                        }
                    }
                    .padding(6)
                }
                .frame(maxHeight: 300)
                .onChange(of: selectedIndex) { _, newIdx in
                    proxy.scrollTo(newIdx, anchor: .center)
                }
            }
        }
    }

    @ViewBuilder
    private func themeList(tokens: ThemeTokens, strings s: Strings) -> some View {
        let items = filteredThemes
        if items.isEmpty {
            Text(s.noMatches)
                .font(.system(size: ThemeTokens.fontBody))
                .foregroundStyle(tokens.textFaint().swiftUIColor)
                .frame(maxWidth: .infinity, minHeight: 80)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, desc in
                            let selected = idx == selectedIndex
                            let hovered = hoveredIndex == idx
                            let committedName = desc.isLight ? store.config.themeLightName : store.config.themeDarkName
                            let isCommitted = committedName.caseInsensitiveCompare(desc.name) == .orderedSame

                            HStack(spacing: 10) {
                                Image(systemName: desc.isLight ? "sun.max.fill" : "moon.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(desc.isLight ? Color.orange : tokens.accent().swiftUIColor)
                                    .frame(width: 16)

                                Text(desc.name)
                                    .font(.system(size: ThemeTokens.fontBody, weight: selected ? .medium : .regular))
                                    .foregroundStyle(tokens.textStrong().swiftUIColor)

                                Spacer()

                                if isCommitted {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(tokens.accent().swiftUIColor)
                                }
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(
                                RoundedRectangle(cornerRadius: ThemeTokens.radiusCard)
                                    .fill(selected ? tokens.accentSoft().swiftUIColor : (hovered ? tokens.chipHover().swiftUIColor : .clear))
                            )
                            .contentShape(Rectangle())
                            .id(idx)
                            .onHover { inside in
                                hoveredIndex = inside ? idx : (hoveredIndex == idx ? nil : hoveredIndex)
                                if inside {
                                    store.previewThemeDescriptor(desc)
                                }
                            }
                            .onTapGesture {
                                store.commitThemeDescriptor(desc, for: tab)
                            }
                        }
                    }
                    .padding(6)
                }
                .frame(maxHeight: 300)
                .onChange(of: selectedIndex) { _, newIdx in
                    proxy.scrollTo(newIdx, anchor: .center)
                }
            }
        }
    }

    private func moveSelection(delta: Int) {
        let count = tab.paletteMode == .commands ? filteredCommands.count : filteredThemes.count
        guard count > 0 else { return }
        selectedIndex = (selectedIndex + delta + count) % count
        previewCurrentThemeIfNeeded()
    }

    private func previewCurrentThemeIfNeeded() {
        guard tab.paletteMode == .themes else { return }
        let items = filteredThemes
        guard selectedIndex >= 0 && selectedIndex < items.count else { return }
        store.previewThemeDescriptor(items[selectedIndex])
    }

    private func executeSelected() {
        if tab.paletteMode == .commands {
            let items = filteredCommands
            guard selectedIndex >= 0 && selectedIndex < items.count else { return }
            executeAction(items[selectedIndex])
        } else {
            let items = filteredThemes
            guard selectedIndex >= 0 && selectedIndex < items.count else { return }
            store.commitThemeDescriptor(items[selectedIndex], for: tab)
        }
    }

    private func executeAction(_ action: PaletteAction) {
        if action.id == "change_theme" {
            tab.paletteMode = .themes
            query = ""
            selectedIndex = 0
            previewCurrentThemeIfNeeded()
            return
        }
        store.dismissPalette(for: tab)
        store.performAction(action.id)
    }
}

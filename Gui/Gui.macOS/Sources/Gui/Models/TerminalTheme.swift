import Foundation

public struct TerminalTheme: Equatable, Sendable {
    public static let lightThemeName = "Gui Light"
    public static let darkThemeName = "Gui Dark"
    public static let defaultThemeValue = "light:\(lightThemeName),dark:\(darkThemeName)"

    public var name: String
    public var custom: Bool
    public var design: Bool
    public var background: Rgb
    public var foreground: Rgb
    public var cursor: Rgb?
    public var selectionBackground: Rgb?
    public var selectionForeground: Rgb?
    public var palette: [Rgb] // Always 256 entries

    public init(
        name: String = darkThemeName,
        custom: Bool = false,
        design: Bool = true,
        background: Rgb = Rgb(7, 9, 14),
        foreground: Rgb = Rgb(245, 245, 247),
        cursor: Rgb? = nil,
        selectionBackground: Rgb? = nil,
        selectionForeground: Rgb? = nil,
        palette: [Rgb] = TerminalTheme.default256Palette(light: false)
    ) {
        self.name = name
        self.custom = custom
        self.design = design
        self.background = background
        self.foreground = foreground
        self.cursor = cursor
        self.selectionBackground = selectionBackground
        self.selectionForeground = selectionForeground
        self.palette = palette.count == 256 ? palette : TerminalTheme.default256Palette(light: false)
    }

    public var isLight: Bool {
        ThemeTokens.perceivedLuminance(background) > 0.5
    }

    public static func createDesign(light: Bool) -> TerminalTheme {
        if light {
            return TerminalTheme(
                name: lightThemeName,
                custom: false,
                design: true,
                background: Rgb(255, 255, 255),
                foreground: Rgb(36, 41, 47),
                cursor: Rgb(36, 41, 47),
                selectionBackground: Rgb(186, 214, 253),
                selectionForeground: nil,
                palette: default256Palette(light: true)
            )
        } else {
            return TerminalTheme(
                name: darkThemeName,
                custom: false,
                design: true,
                background: Rgb(7, 9, 14),
                foreground: Rgb(245, 245, 247),
                cursor: Rgb(245, 245, 247),
                selectionBackground: Rgb(56, 84, 128),
                selectionForeground: nil,
                palette: default256Palette(light: false)
            )
        }
    }

    public static func default256Palette(light: Bool) -> [Rgb] {
        var pal = [Rgb](repeating: Rgb(0, 0, 0), count: 256)
        let base16: [Rgb] = light
            ? [
                Rgb(36, 41, 47), Rgb(207, 34, 46), Rgb(17, 99, 41), Rgb(154, 103, 0),
                Rgb(9, 105, 218), Rgb(130, 80, 223), Rgb(27, 124, 131), Rgb(110, 119, 129),
                Rgb(87, 96, 106), Rgb(168, 25, 35), Rgb(26, 127, 55), Rgb(191, 135, 0),
                Rgb(33, 139, 255), Rgb(164, 117, 249), Rgb(49, 146, 170), Rgb(36, 41, 47),
            ]
            : [
                Rgb(29, 31, 33), Rgb(204, 102, 102), Rgb(181, 189, 104), Rgb(240, 198, 116),
                Rgb(129, 162, 190), Rgb(178, 148, 187), Rgb(138, 190, 183), Rgb(197, 200, 198),
                Rgb(102, 102, 102), Rgb(213, 78, 83), Rgb(185, 202, 74), Rgb(231, 197, 71),
                Rgb(122, 166, 218), Rgb(195, 151, 216), Rgb(112, 192, 177), Rgb(234, 234, 234),
            ]
        for i in 0..<16 { pal[i] = base16[i] }

        // Standard 6x6x6 xterm color cube (16..231)
        let steps: [UInt8] = [0, 95, 135, 175, 215, 255]
        for r in 0..<6 {
            for g in 0..<6 {
                for b in 0..<6 {
                    pal[16 + r * 36 + g * 6 + b] = Rgb(steps[r], steps[g], steps[b])
                }
            }
        }
        // Grayscale ramp (232..255)
        for i in 0..<24 {
            let v = UInt8(8 + i * 10)
            pal[232 + i] = Rgb(v, v, v)
        }
        return pal
    }
}

public struct ThemeDescriptor: Identifiable, Hashable, Sendable {
    public let name: String
    public let isLight: Bool
    public let url: URL?

    public var id: String { "\(isLight ? "L" : "D"):\(name)" }
}

public final class ThemeCatalog: @unchecked Sendable {
    public static let shared = ThemeCatalog()

    private let lock = NSLock()
    private var cachedThemes: [ThemeDescriptor]?
    private var themeCache: [String: TerminalTheme] = [:]

    private init() {}

    public func themeDirectories() -> [URL] {
        var dirs: [URL] = []
        let fm = FileManager.default

        // 1. User themes
        let home = fm.homeDirectoryForCurrentUser
        dirs.append(home.appendingPathComponent(".config/gui/themes", isDirectory: true))
        dirs.append(home.appendingPathComponent(".config/ghostty/themes", isDirectory: true))

        // 2. App bundle resources
        if let resURL = Bundle.main.resourceURL {
            dirs.append(resURL.appendingPathComponent("Themes", isDirectory: true))
        }

        // 3. Repository bundled themes (walk up from executable / CWD)
        var candidates: [URL] = [
            URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true),
            Bundle.main.bundleURL,
        ]
        if let execURL = Bundle.main.executableURL {
            candidates.append(execURL.deletingLastPathComponent())
        }
        for start in candidates {
            var cur = start
            for _ in 0..<7 {
                let repoThemes = cur.appendingPathComponent("Gui/Gui/Assets/Themes", isDirectory: true)
                if fm.fileExists(atPath: repoThemes.path) {
                    if !dirs.contains(repoThemes) { dirs.append(repoThemes) }
                    break
                }
                let parent = cur.deletingLastPathComponent()
                if parent.path == cur.path { break }
                cur = parent
            }
        }
        return dirs
    }

    public func allThemes() -> [ThemeDescriptor] {
        lock.lock()
        if let cached = cachedThemes {
            lock.unlock()
            return cached
        }
        lock.unlock()

        var list: [ThemeDescriptor] = [
            ThemeDescriptor(name: TerminalTheme.darkThemeName, isLight: false, url: nil),
            ThemeDescriptor(name: TerminalTheme.lightThemeName, isLight: true, url: nil),
        ]
        var seen = Set<String>([
            TerminalTheme.darkThemeName.lowercased(),
            TerminalTheme.lightThemeName.lowercased(),
        ])

        let fm = FileManager.default
        for base in themeDirectories() {
            for (folder, isLight) in [("light", true), ("dark", false)] {
                let sub = base.appendingPathComponent(folder, isDirectory: true)
                guard let items = try? fm.contentsOfDirectory(at: sub, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
                    continue
                }
                for url in items {
                    let name = url.lastPathComponent
                    if name == "CREDITS.md" || name.hasPrefix(".") { continue }
                    let key = name.lowercased()
                    if seen.insert(key).inserted {
                        list.append(ThemeDescriptor(name: name, isLight: isLight, url: url))
                    }
                }
            }
            // Also support flat user themes folder
            if let flatItems = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) {
                for url in flatItems {
                    let isFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
                    guard isFile else { continue }
                    let name = url.lastPathComponent
                    if name == "CREDITS.md" || name.hasPrefix(".") { continue }
                    let key = name.lowercased()
                    if seen.insert(key).inserted {
                        let parsed = parseThemeFile(url: url, name: name)
                        list.append(ThemeDescriptor(name: name, isLight: parsed?.isLight ?? false, url: url))
                    }
                }
            }
        }

        let sorted = list.sorted { a, b in
            let aBuiltIn = a.url == nil
            let bBuiltIn = b.url == nil
            if aBuiltIn != bBuiltIn { return aBuiltIn }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }

        lock.lock()
        cachedThemes = sorted
        lock.unlock()
        return sorted
    }

    public func load(named name: String, fallbackLight: Bool) -> TerminalTheme {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.caseInsensitiveCompare(TerminalTheme.darkThemeName) == .orderedSame {
            return .createDesign(light: false)
        }
        if trimmed.caseInsensitiveCompare(TerminalTheme.lightThemeName) == .orderedSame {
            return .createDesign(light: true)
        }

        // Ghostty treats an absolute path as a direct theme file.
        if trimmed.hasPrefix("/") || trimmed.hasPrefix("~/") {
            let expanded = trimmed.hasPrefix("~/")
                ? FileManager.default.homeDirectoryForCurrentUser.path + String(trimmed.dropFirst())
                : trimmed
            let url = URL(fileURLWithPath: expanded)
            let cacheKey = "path:" + expanded
            lock.lock()
            if let hit = themeCache[cacheKey] {
                lock.unlock()
                return hit
            }
            lock.unlock()
            if let parsed = parseThemeFile(url: url, name: url.lastPathComponent) {
                lock.lock()
                themeCache[cacheKey] = parsed
                lock.unlock()
                return parsed
            }
            return .createDesign(light: fallbackLight)
        }

        let cacheKey = trimmed.lowercased()
        lock.lock()
        if let hit = themeCache[cacheKey] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        if let desc = allThemes().first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }),
           let url = desc.url,
           let parsed = parseThemeFile(url: url, name: desc.name)
        {
            lock.lock()
            themeCache[cacheKey] = parsed
            lock.unlock()
            return parsed
        }
        return .createDesign(light: fallbackLight)
    }

    public func parseThemeFile(url: URL, name: String) -> TerminalTheme? {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return Self.parseThemeText(content, name: name)
    }

    public static func parseThemeText(_ content: String, name: String) -> TerminalTheme {
        var bg = Rgb(7, 9, 14)
        var fg = Rgb(245, 245, 247)
        var cursor: Rgb?
        var selBg: Rgb?
        var selFg: Rgb?
        var palette = TerminalTheme.default256Palette(light: false)
        var hasBg = false

        for rawLine in content.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)

            switch key {
            case "background":
                if let c = Rgb.parse(val) { bg = c; hasBg = true }
            case "foreground":
                if let c = Rgb.parse(val) { fg = c }
            case "cursor-color":
                if let c = Rgb.parse(val) { cursor = c }
            case "selection-background":
                if let c = Rgb.parse(val) { selBg = c }
            case "selection-foreground":
                if let c = Rgb.parse(val) { selFg = c }
            case "palette":
                if let palEq = val.firstIndex(of: "=") {
                    let idxStr = val[..<palEq].trimmingCharacters(in: .whitespaces)
                    let colStr = val[val.index(after: palEq)...].trimmingCharacters(in: .whitespaces)
                    if let idx = Int(idxStr), (0..<256).contains(idx), let c = Rgb.parse(colStr) {
                        palette[idx] = c
                    }
                }
            default:
                break
            }
        }

        if hasBg && ThemeTokens.perceivedLuminance(bg) > 0.5 {
            // Keep parsed ANSI 0-15, only adjust fallback defaults if untouched
        }

        return TerminalTheme(
            name: name,
            custom: true,
            design: false,
            background: bg,
            foreground: fg,
            cursor: cursor,
            selectionBackground: selBg,
            selectionForeground: selFg,
            palette: palette
        )
    }
}

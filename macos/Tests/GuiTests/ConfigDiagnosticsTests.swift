import AppKit
import Darwin
import Foundation
import GuiCoreFFI
import XCTest
@testable import Gui

private final class ClipboardWriteRecorder {
    private let lock = NSLock()
    private var storage: [(GuiClipboardLocation, [GuiClipboardRepresentation])] = []
    private var _shouldSucceed = true

    var shouldSucceed: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _shouldSucceed }
        set { lock.lock(); _shouldSucceed = newValue; lock.unlock() }
    }

    var calls: [(GuiClipboardLocation, [GuiClipboardRepresentation])] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func write(location: GuiClipboardLocation, contents: [GuiClipboardRepresentation]) -> Bool {
        lock.lock()
        storage.append((location, contents))
        let ok = _shouldSucceed
        lock.unlock()
        return ok
    }
}

private final class PTYOutputBox {
    private let lock = NSLock()
    private var storage = Data()

    func append(_ data: Data) {
        lock.lock()
        storage.append(data)
        lock.unlock()
    }

    var text: String {
        lock.lock()
        defer { lock.unlock() }
        return String(decoding: storage, as: UTF8.self)
    }

    func clear() {
        lock.lock()
        storage.removeAll()
        lock.unlock()
    }
}

private func makeTempDirectory(_ prefix: String) throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor
private func waitForScreen(
    _ session: GhosttySession,
    containing needle: String,
    timeout: TimeInterval = 5.0
) async -> String {
    let deadline = Date().addingTimeInterval(timeout)
    var last = ""
    while Date() < deadline {
        last = session.copyScreen(trimTrailingSpaces: false) ?? ""
        if last.contains(needle) { return last }
        try? await Task.sleep(nanoseconds: 20_000_000)
    }
    return last
}

final class ConfigParsingAndDiagnosticsTests: XCTestCase {
    func testSelectionWordCharsDefaultsParsingAndDiagnostics() {
        let defaults = GuiConfig()
        let expected: [UInt32] = [
            0x0000, 0x0020, 0x0009, 0x0027, 0x0022, 0x2502, 0x0060, 0x007C,
            0x003A, 0x003B, 0x002C, 0x0028, 0x0029, 0x005B, 0x005D, 0x007B,
            0x007D, 0x003C, 0x003E, 0x0024,
        ]
        XCTAssertEqual(defaults.selectionWordChars, expected)
        XCTAssertEqual(defaults.selectionWordScalars.map(\.value), expected)

        let parsed = GuiConfig.parseWithDiagnostics(text: #"""
        selection-word-chars = " \t;,\u{2502}"
        """#)
        XCTAssertTrue(parsed.diagnostics.isEmpty, "\(parsed.diagnostics)")
        XCTAssertEqual(parsed.config.selectionWordChars, [0, 0x20, 0x09, 0x3B, 0x2C, 0x2502])

        var config = GuiConfig()
        config.applyText("selection-word-chars = a\\\"b\\\\c")
        XCTAssertEqual(config.selectionWordChars, [0, 0x61, 0x22, 0x62, 0x5C, 0x63])

        config.applyText("selection-word-chars = -:")
        XCTAssertEqual(config.selectionWordChars, [0, 0x2D, 0x3A])
        config.applyText("selection-word-chars =")
        XCTAssertEqual(config.selectionWordChars, expected)

        let bad = GuiConfig.parseWithDiagnostics(text: "selection-word-chars = \\q\n")
        XCTAssertEqual(bad.diagnostics.count, 1)
        XCTAssertEqual(bad.diagnostics.first?.severity, .error)
        XCTAssertEqual(bad.diagnostics.first?.key, "selection-word-chars")
        XCTAssertTrue(bad.diagnostics.first?.message.contains("escape") == true)
        XCTAssertEqual(bad.config.selectionWordChars, expected)
    }

    func testClipboardCodepointMapParsingAndOverlap() {
        let parsed = GuiConfig.parseWithDiagnostics(text: #"""
        clipboard-codepoint-map = U+2500=U+002D
        clipboard-codepoint-map = U+03A3=SUM
        clipboard-codepoint-map = U+2500-U+2503=|
        clipboard-codepoint-map = U+2500=-
        """#)
        XCTAssertTrue(parsed.diagnostics.isEmpty, "\(parsed.diagnostics)")
        let map = parsed.config.clipboardCodepointMap
        XCTAssertEqual(map.entries.count, 4)
        XCTAssertEqual(map.entries[0], .init(lower: 0x2500, upper: 0x2500, replacement: .codepoint(0x2D)))
        XCTAssertEqual(map.entries[1], .init(lower: 0x03A3, upper: 0x03A3, replacement: .string("SUM")))
        XCTAssertEqual(map.entries[2], .init(lower: 0x2500, upper: 0x2503, replacement: .string("|")))
        // Later entries win for overlapping ranges.
        XCTAssertEqual(map.apply(to: "─━Σ"), "-|SUM")
        XCTAssertEqual(map.apply(to: "A"), "A")

        let bareRange = ClipboardCodepointMap.parse("U+1234-5678=Z")
        if case .success(let entries) = bareRange {
            XCTAssertEqual(entries, [.init(lower: 0x1234, upper: 0x5678, replacement: .string("Z"))])
        } else {
            XCTFail("expected documented bare hex endpoint to parse")
        }

        let multi = ClipboardCodepointMap.parse("U+0041=hello")
        if case .success(let entries) = multi {
            let map = ClipboardCodepointMap(entries: entries)
            XCTAssertEqual(map.apply(to: "A!"), "hello!")
        } else {
            XCTFail("expected string replacement")
        }

        let diag = GuiConfig.parseWithDiagnostics(text: """
        clipboard-codepoint-map = U+0041
        clipboard-codepoint-map = U+1234=U+110000
        clipboard-codepoint-map = nope
        """)
        XCTAssertEqual(diag.diagnostics.count, 3)
        XCTAssertTrue(diag.diagnostics.allSatisfy { $0.severity == .error && $0.key == "clipboard-codepoint-map" })
        XCTAssertTrue(diag.config.clipboardCodepointMap.isEmpty)

        var cleared = GuiConfig()
        cleared.applyText("clipboard-codepoint-map = U+0041=X")
        XCTAssertEqual(cleared.clipboardCodepointMap.entries.count, 1)
        cleared.applyText("clipboard-codepoint-map =")
        XCTAssertTrue(cleared.clipboardCodepointMap.isEmpty)
    }

    func testConfigFileIncludesBOMOrderingOptionalQuotedAndCycles() throws {
        let root = try makeTempDirectory("gui-include")
        defer { try? FileManager.default.removeItem(at: root) }
        let sub = root.appendingPathComponent("sub", isDirectory: true)
        let nested = sub.appendingPathComponent("nested", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)

        try """
        font-family = Included Family
        config-file = nested/deeper.conf
        """.write(to: sub.appendingPathComponent("extra.conf"), atomically: true, encoding: .utf8)
        try "tab-position = left\n".write(to: nested.appendingPathComponent("deeper.conf"), atomically: true, encoding: .utf8)
        try "font-size = 15\n".write(to: root.appendingPathComponent("override.conf"), atomically: true, encoding: .utf8)

        let main = root.appendingPathComponent("config")
        let mainText = "\u{FEFF}font-size = 13\n" + """
        config-file = sub/extra.conf
        config-file = ?sub/missing.conf
        config-file = override.conf
        font-size = 13
        """
        try mainText.write(to: main, atomically: true, encoding: .utf8)
        let result = GuiConfig.parseWithDiagnostics(from: main)
        XCTAssertTrue(result.diagnostics.isEmpty, "\(result.diagnostics)")
        XCTAssertEqual(result.config.fontFamily, "Included Family")
        XCTAssertEqual(result.config.tabPlacement, .left)
        // Includes are applied after the including file, in order.
        XCTAssertEqual(result.config.fontSize, 15)

        // A quoted path starting with ? is literal, not optional.
        let literal = root.appendingPathComponent("?literal.conf")
        try "window-theme = dark\n".write(to: literal, atomically: true, encoding: .utf8)
        let quoted = GuiConfig.parseWithDiagnostics(
            text: "config-file = \"?literal.conf\"\n",
            baseDirectory: root
        )
        XCTAssertTrue(quoted.diagnostics.isEmpty, "\(quoted.diagnostics)")
        XCTAssertEqual(quoted.config.windowThemeMode, .dark)

        // `config-file =` clears previously queued includes.
        let cleared = GuiConfig.parseWithDiagnostics(
            text: "config-file = sub/extra.conf\nconfig-file =\n",
            baseDirectory: root
        )
        XCTAssertTrue(cleared.diagnostics.isEmpty, "\(cleared.diagnostics)")
        XCTAssertEqual(cleared.config.fontFamily, "")

        // Missing required file and non-regular file produce diagnostics.
        let missing = GuiConfig.parseWithDiagnostics(
            text: "config-file = missing.conf\nconfig-file = sub\n",
            baseDirectory: root,
            file: main.path
        )
        XCTAssertEqual(missing.diagnostics.count, 2)
        XCTAssertTrue(missing.diagnostics[0].message.contains("error opening config-file"))
        XCTAssertTrue(missing.diagnostics[1].message.contains("not a regular file"))
        XCTAssertEqual(missing.diagnostics[0].file, main.path)
        XCTAssertEqual(missing.diagnostics[0].key, "config-file")

        // Cycles are detected.
        let a = root.appendingPathComponent("a.conf")
        let b = root.appendingPathComponent("b.conf")
        try "config-file = b.conf\n".write(to: a, atomically: true, encoding: .utf8)
        try "config-file = a.conf\n".write(to: b, atomically: true, encoding: .utf8)
        let cycle = GuiConfig.parseWithDiagnostics(text: "config-file = a.conf\n", baseDirectory: root)
        XCTAssertTrue(cycle.diagnostics.contains { $0.message.contains("cycle detected") }, "\(cycle.diagnostics)")

        // Diagnostics from an included file carry the included path and line.
        let badInclude = root.appendingPathComponent("bad.conf")
        try "unknown-in-include = 1\n".write(to: badInclude, atomically: true, encoding: .utf8)
        let includedDiag = GuiConfig.parseWithDiagnostics(text: "config-file = bad.conf\n", baseDirectory: root)
        XCTAssertEqual(includedDiag.diagnostics.count, 1)
        XCTAssertEqual(includedDiag.diagnostics.first?.file, badInclude.path)
        XCTAssertEqual(includedDiag.diagnostics.first?.line, 1)
        XCTAssertEqual(includedDiag.diagnostics.first?.key, "unknown-in-include")
    }

    func testUnknownUnsupportedInvalidAndSyntaxDiagnostics() {
        let text = #"""
        unknown-key-xyz = 1
        keybind = ctrl+a=foo
        link = https://example.com
        this line has no equals
        = value
        link-previews = maybe
        clipboard-write = nope
        clipboard-write-limit-bytes = -5
        selection-word-chars = \q
        font-size = 13
        """#
        let result = GuiConfig.parseWithDiagnostics(text: text, file: "/tmp/test.conf")
        func diagnostic(key: String) -> ConfigDiagnostic? {
            result.diagnostics.first { $0.key == key }
        }
        let unknown = diagnostic(key: "unknown-key-xyz")
        XCTAssertEqual(unknown?.severity, .warning)
        XCTAssertTrue(unknown?.message.contains("unknown configuration key \"unknown-key-xyz\"") == true)
        XCTAssertEqual(unknown?.line, 1)
        XCTAssertEqual(unknown?.file, "/tmp/test.conf")
        XCTAssertEqual(result.config.rawValues["unknown-key-xyz"], "1")

        let keybindProblem = diagnostic(key: "keybind")
        XCTAssertEqual(keybindProblem?.severity, .error)
        XCTAssertTrue(keybindProblem?.message.contains("unknown action") == true)
        XCTAssertFalse(keybindProblem?.message.contains("unsupported configuration key") == true)

        let link = diagnostic(key: "link")
        XCTAssertEqual(link?.severity, .error)
        XCTAssertTrue(link?.message.contains("invalid link rule") == true)
        XCTAssertFalse(link?.message.contains("unsupported configuration key") == true)

        let syntax = result.diagnostics.first { $0.line == 4 }
        XCTAssertEqual(syntax?.severity, .error)
        XCTAssertNil(syntax?.key)
        XCTAssertTrue(syntax?.message.contains("expected") == true)

        let emptyKey = result.diagnostics.first { $0.line == 5 }
        XCTAssertEqual(emptyKey?.severity, .error)
        XCTAssertNil(emptyKey?.key)

        XCTAssertEqual(diagnostic(key: "link-previews")?.severity, .error)
        XCTAssertEqual(diagnostic(key: "clipboard-write")?.severity, .error)
        XCTAssertEqual(diagnostic(key: "clipboard-write-limit-bytes")?.severity, .error)
        XCTAssertEqual(diagnostic(key: "selection-word-chars")?.severity, .error)

        // Valid keys still apply; invalid values retain defaults.
        XCTAssertEqual(result.config.fontSize, 13)
        XCTAssertEqual(result.config.linkPreviews, .on)
        XCTAssertEqual(result.config.clipboardWrite, .allow)
        XCTAssertEqual(result.config.clipboardWriteLimitBytes, GuiConfig.defaultClipboardWriteLimitBytes)
        XCTAssertEqual(result.config.selectionWordChars, GuiConfig.defaultSelectionWordChars)
    }

    func testBOMAndKeyCaseNormalization() {
        let bom = GuiConfig.parseWithDiagnostics(text: "\u{FEFF}font-size = 14\nFONT-FAMILY = Menlo\n")
        XCTAssertTrue(bom.diagnostics.isEmpty, "\(bom.diagnostics)")
        XCTAssertEqual(bom.config.fontSize, 14)
        XCTAssertEqual(bom.config.fontFamily, "Menlo")
    }

    func testConfigLoadReturnsConfigEvenWithDiagnostics() throws {
        let root = try makeTempDirectory("gui-load")
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("config")
        try "bogus-key = 1\nfont-size = 16\n".write(to: file, atomically: true, encoding: .utf8)
        let config = GuiConfig.load(from: file)
        XCTAssertEqual(config.fontSize, 16)
        XCTAssertTrue(config.rawValues.keys.contains("bogus-key"))
    }

    func testThemeAbsolutePathLoadsThemeFileAndValidates() throws {
        let root = try makeTempDirectory("gui-theme")
        defer { try? FileManager.default.removeItem(at: root) }
        let themeFile = root.appendingPathComponent("Custom Theme")
        try """
        background = #102030
        foreground = #f0f0f0
        palette = 1=#aa0000
        """.write(to: themeFile, atomically: true, encoding: .utf8)

        let result = GuiConfig.parseWithDiagnostics(text: "theme = \(themeFile.path)\n")
        XCTAssertTrue(result.diagnostics.isEmpty, "\(result.diagnostics)")
        XCTAssertEqual(result.config.themeDarkName, themeFile.path)
        let resolved = result.config.resolvedTheme(systemIsLight: false)
        XCTAssertEqual(resolved.background, Rgb(0x10, 0x20, 0x30))
        XCTAssertEqual(resolved.foreground, Rgb(0xF0, 0xF0, 0xF0))
        XCTAssertEqual(resolved.palette[1], Rgb(0xAA, 0, 0))

        let missing = GuiConfig.parseWithDiagnostics(text: "theme = /nonexistent/gui-theme\n")
        XCTAssertEqual(missing.diagnostics.count, 1)
        XCTAssertEqual(missing.diagnostics.first?.key, "theme")
        XCTAssertTrue(missing.diagnostics.first?.message.contains("failed to load theme") == true)

        let separator = GuiConfig.parseWithDiagnostics(text: "theme = relative/path\n")
        XCTAssertTrue(separator.diagnostics.contains { $0.key == "theme" && $0.message.contains("path separators") })
    }

    func testEnvAndInputConfigParsing() {
        let result = GuiConfig.parseWithDiagnostics(text: """
        env = FOO=bar
        env = BAZ=qux
        env = FOO=final
        env = BAZ=
        input = raw:hello\\n
        input = path:/tmp/gui-input-file
        input = "Hello, world!"
        """)
        XCTAssertTrue(result.diagnostics.isEmpty, "\(result.diagnostics)")
        XCTAssertEqual(result.config.env, ["FOO": "final"])
        XCTAssertEqual(result.config.input.count, 3)
        XCTAssertEqual(result.config.input[0], .raw(Data("hello\n".utf8)))
        XCTAssertEqual(result.config.input[1], .path("/tmp/gui-input-file"))
        XCTAssertEqual(result.config.input[2], .raw(Data("Hello, world!".utf8)))

        let clears = GuiConfig.parseWithDiagnostics(text: """
        env = A=1
        env =
        input = raw:x
        input =
        """)
        XCTAssertTrue(clears.diagnostics.isEmpty)
        XCTAssertTrue(clears.config.env.isEmpty)
        XCTAssertTrue(clears.config.input.isEmpty)

        let badEnv = GuiConfig.parseWithDiagnostics(text: "env = NOEQUALS\n")
        XCTAssertEqual(badEnv.diagnostics.count, 1)
        XCTAssertEqual(badEnv.diagnostics.first?.key, "env")

        let badInput = GuiConfig.parseWithDiagnostics(text: #"input = raw:\q"# + "\n")
        XCTAssertEqual(badInput.diagnostics.count, 1)
        XCTAssertEqual(badInput.diagnostics.first?.key, "input")

        let binary = TerminalInputSource.parse(#"raw:\x00\x01\xff"#)
        if case .success(.raw(let data)) = binary {
            XCTAssertEqual(data, Data([0x00, 0x01, 0xFF]))
        } else {
            XCTFail("expected raw byte input")
        }
    }

    func testNotificationDurationBellAndProgressConfig() {
        let defaults = GuiConfig()
        XCTAssertEqual(defaults.notifyOnCommandFinish, .never)
        XCTAssertEqual(defaults.notifyOnCommandFinishAction, NotifyOnCommandFinishAction(bell: true, notify: false))
        XCTAssertEqual(defaults.notifyOnCommandFinishAfter, GhosttyDuration(nanoseconds: 5_000_000_000))
        XCTAssertTrue(defaults.progressStyle)
        XCTAssertTrue(defaults.desktopNotifications)
        XCTAssertEqual(defaults.bellFeatures, BellFeatures())

        let result = GuiConfig.parseWithDiagnostics(text: """
        notify-on-command-finish = unfocused
        notify-on-command-finish-action = no-bell,notify
        notify-on-command-finish-after = 1h30m
        progress-style = false
        bell-features = system,audio,no-attention,no-title,border
        desktop-notifications = false
        """)
        XCTAssertTrue(result.diagnostics.isEmpty, "\(result.diagnostics)")
        XCTAssertEqual(result.config.notifyOnCommandFinish, .unfocused)
        XCTAssertEqual(result.config.notifyOnCommandFinishAction, NotifyOnCommandFinishAction(bell: false, notify: true))
        XCTAssertEqual(result.config.notifyOnCommandFinishAfter, GhosttyDuration(nanoseconds: 5_400_000_000_000))
        XCTAssertFalse(result.config.progressStyle)
        XCTAssertFalse(result.config.desktopNotifications)
        XCTAssertEqual(result.config.bellFeatures, BellFeatures(
            system: true,
            audio: true,
            attention: false,
            title: false,
            border: true
        ))
        XCTAssertTrue(result.config.bellAudio)
        XCTAssertTrue(result.config.bellBorder)
        XCTAssertTrue(result.config.bellSystem)
        XCTAssertFalse(result.config.bellTitle)
        XCTAssertFalse(result.config.bellAttention)

        let invalid = GuiConfig.parseWithDiagnostics(text: """
        notify-on-command-finish = sometimes
        notify-on-command-finish-action = bell,bogus
        notify-on-command-finish-after = 1x
        progress-style = maybe
        bell-features = audio,bogus
        desktop-notifications = maybe
        """)
        XCTAssertEqual(invalid.diagnostics.count, 6)
        XCTAssertTrue(invalid.diagnostics.allSatisfy { $0.severity == .error })
        XCTAssertEqual(invalid.config.notifyOnCommandFinish, .never)
        XCTAssertEqual(invalid.config.notifyOnCommandFinishAction, NotifyOnCommandFinishAction())
        XCTAssertEqual(invalid.config.notifyOnCommandFinishAfter, .defaultNotifyAfter)
        XCTAssertTrue(invalid.config.progressStyle)
        XCTAssertEqual(invalid.config.bellFeatures, BellFeatures())
        XCTAssertTrue(invalid.config.desktopNotifications)

        // Serialized bell features round-trip every field explicitly.
        let custom = BellFeatures(system: true, audio: false, attention: false, title: true, border: true)
        if case .success(let parsed) = BellFeatures.parse(custom.serialized()) {
            XCTAssertEqual(parsed, custom)
        } else {
            XCTFail("serialized bell-features did not parse: \(custom.serialized())")
        }
    }

    func testGhosttyDurationParserMatchesGhosttyVectors() {
        let vectors: [(String, UInt64)] = [
            ("0", 0),
            ("100ns", 100),
            ("1µs", 1_000),
            ("1µs1ns", 1_001),
            ("1µs 1ns", 1_001),
            (" 1µs1ns", 1_001),
            ("1µs1ns ", 1_001),
            ("30s", 30_000_000_000),
            ("45s", 45_000_000_000),
            ("500ms", 500_000_000),
            ("1h30m", 5_400_000_000_000),
            ("584y 49w 23h 34m 33s 709ms 551µs 615ns", UInt64.max),
            ("600y", UInt64.max),
            ("100ns100ns", 200),
            ("1h1h", 7_200_000_000_000),
        ]
        for (input, expected) in vectors {
            XCTAssertEqual(GhosttyDuration.parse(input)?.nanoseconds, expected, "duration \(input)")
        }
        for invalid in ["1", "s", "1x", "1 ", "", "   "] {
            XCTAssertNil(GhosttyDuration.parse(invalid), "duration \(invalid) must be invalid")
        }
    }

    func testOtherGhosttyConfigKeysParsingAndValidation() throws {
        let defaults = GuiConfig()
        XCTAssertEqual(defaults.clickRepeatInterval, 0)
        XCTAssertFalse(defaults.focusFollowsMouse)
        XCTAssertNil(defaults.unfocusedSplitFill)
        XCTAssertNil(defaults.splitDividerColor)
        XCTAssertEqual(defaults.splitPreserveZoom, SplitPreserveZoom())
        XCTAssertEqual(defaults.scrollbar, .system)
        XCTAssertTrue(defaults.windowVsync)
        XCTAssertEqual(defaults.windowDecoration, .auto)
        XCTAssertEqual(defaults.windowWidth, 0)
        XCTAssertEqual(defaults.windowHeight, 0)
        XCTAssertNil(defaults.windowPositionX)
        XCTAssertNil(defaults.windowPositionY)
        XCTAssertFalse(defaults.maximize)
        XCTAssertEqual(defaults.fullscreen, .off)
        XCTAssertNil(defaults.windowTitleFontFamily)
        XCTAssertEqual(defaults.windowSubtitle, .off)
        XCTAssertTrue(defaults.windowInheritFontSize)
        XCTAssertNil(defaults.initialCommand)
        XCTAssertFalse(defaults.titleReport)
        XCTAssertFalse(defaults.vtWindowResizeAllowed)
        XCTAssertNil(defaults.bellAudioPath)
        XCTAssertEqual(defaults.bellAudioVolume, 0.5, accuracy: 0.0001)

        let root = try makeTempDirectory("gui-keys")
        defer { try? FileManager.default.removeItem(at: root) }
        let result = GuiConfig.parseWithDiagnostics(text: """
        click-repeat-interval = 350
        focus-follows-mouse = true
        unfocused-split-fill = #102030
        split-divider-color = red
        split-preserve-zoom = navigation
        scrollbar = never
        window-vsync = false
        window-decoration = false
        window-width = 1200
        window-height = 800
        window-position-x = -10
        window-position-y = 20
        maximize = true
        fullscreen = non-native
        window-title-font-family = "SF Pro Display"
        window-subtitle = working-directory
        window-inherit-font-size = false
        initial-command = direct:/bin/echo hello world
        title-report = true
        vt-window-resize-allowed = true
        bell-audio-path = sounds/bell.wav
        bell-audio-volume = 0.75
        """, baseDirectory: root)
        XCTAssertTrue(result.diagnostics.isEmpty, "\(result.diagnostics)")
        let config = result.config
        XCTAssertEqual(config.clickRepeatInterval, 350)
        XCTAssertTrue(config.focusFollowsMouse)
        XCTAssertEqual(config.unfocusedSplitFill, Rgb(0x10, 0x20, 0x30))
        XCTAssertEqual(config.splitDividerColor, Rgb(255, 0, 0))
        XCTAssertEqual(config.splitPreserveZoom, SplitPreserveZoom(navigation: true))
        XCTAssertEqual(config.scrollbar, .never)
        XCTAssertFalse(config.windowVsync)
        XCTAssertEqual(config.windowDecoration, .none)
        XCTAssertEqual(config.windowWidth, 1200)
        XCTAssertEqual(config.windowHeight, 800)
        XCTAssertEqual(config.windowPositionX, -10)
        XCTAssertEqual(config.windowPositionY, 20)
        XCTAssertTrue(config.maximize)
        XCTAssertEqual(config.fullscreen, .nonNative)
        XCTAssertEqual(config.windowTitleFontFamily, "SF Pro Display")
        XCTAssertEqual(config.windowSubtitle, .workingDirectory)
        XCTAssertFalse(config.windowInheritFontSize)
        XCTAssertEqual(config.initialCommand, .direct(["/bin/echo", "hello", "world"]))
        XCTAssertTrue(config.titleReport)
        XCTAssertTrue(config.vtWindowResizeAllowed)
        XCTAssertEqual(config.bellAudioPath, root.appendingPathComponent("sounds/bell.wav").standardizedFileURL.path)
        XCTAssertEqual(config.bellAudioVolume, 0.75, accuracy: 0.0001)

        var commandConfig = GuiConfig()
        commandConfig.applyText("initial-command = shell:echo hi")
        XCTAssertEqual(commandConfig.initialCommand, .shell("echo hi"))
        commandConfig.applyText("initial-command = nvim")
        XCTAssertEqual(commandConfig.initialCommand, .shell("nvim"))
        commandConfig.applyText("initial-command =")
        XCTAssertNil(commandConfig.initialCommand)

        let bad = GuiConfig.parseWithDiagnostics(text: """
        click-repeat-interval = -1
        window-decoration = bogus
        window-width = 99999999999999
        window-position-x = 40000
        fullscreen = maybe
        window-subtitle = always
        initial-command = direct:
        bell-audio-volume = loud
        """)
        XCTAssertEqual(bad.diagnostics.count, 8)
        XCTAssertTrue(bad.diagnostics.allSatisfy { $0.severity == .error })
    }
}

final class ConfigDiagnosticsModelTests: XCTestCase {
    @MainActor
    func testDiagnosticsModelPresentIgnoreAndRePresentOnChange() {
        let first = ConfigDiagnostic(
            severity: .warning,
            file: "/tmp/config",
            line: 2,
            key: "foo",
            message: "unknown configuration key \"foo\""
        )
        let model = ConfigDiagnosticsModel()
        XCTAssertFalse(model.isPresented)

        model.update([first])
        XCTAssertTrue(model.isPresented)
        XCTAssertEqual(model.diagnostics, [first])
        XCTAssertTrue(model.title.contains("Problem"))

        model.ignore()
        XCTAssertFalse(model.isPresented)
        model.update([first])
        XCTAssertFalse(model.isPresented, "the same ignored diagnostics must not reopen")

        let second = ConfigDiagnostic(severity: .error, message: "bad line")
        model.update([second])
        XCTAssertTrue(model.isPresented)

        model.update([])
        XCTAssertFalse(model.isPresented)
        model.update([first])
        XCTAssertTrue(model.isPresented, "clearing diagnostics resets the ignored signature")
    }

    func testDiagnosticDisplayTextIncludesLocationAndKey() {
        let diagnostic = ConfigDiagnostic(
            severity: .error,
            file: "/tmp/config",
            line: 7,
            key: "link-previews",
            message: "invalid value"
        )
        XCTAssertEqual(diagnostic.locationText, "/tmp/config:7: ")
        XCTAssertEqual(diagnostic.displayText, "/tmp/config:7: link-previews: invalid value")

        let noKey = ConfigDiagnostic(severity: .error, file: "/tmp/config", line: 3, message: "bad line")
        XCTAssertEqual(noKey.displayText, "/tmp/config:3: bad line")
    }
}

final class LinkPreviewConfigTests: XCTestCase {
    func testLinkPreviewsParsingAndVisibility() {
        let defaults = GuiConfig()
        XCTAssertEqual(defaults.linkPreviews, .on)
        XCTAssertTrue(defaults.linkPreviews.showsPreview(isOSC8: false))
        XCTAssertTrue(defaults.linkPreviews.showsPreview(isOSC8: true))

        let parsed = GuiConfig.parseWithDiagnostics(text: """
        link-previews = false
        """)
        XCTAssertTrue(parsed.diagnostics.isEmpty)
        XCTAssertEqual(parsed.config.linkPreviews, .off)
        XCTAssertFalse(parsed.config.linkPreviews.showsPreview(isOSC8: false))
        XCTAssertFalse(parsed.config.linkPreviews.showsPreview(isOSC8: true))

        let osc8 = GuiConfig.parseWithDiagnostics(text: "link-previews = osc8\n")
        XCTAssertTrue(osc8.diagnostics.isEmpty)
        XCTAssertEqual(osc8.config.linkPreviews, .osc8)
        XCTAssertFalse(osc8.config.linkPreviews.showsPreview(isOSC8: false))
        XCTAssertTrue(osc8.config.linkPreviews.showsPreview(isOSC8: true))

        let on = GuiConfig.parseWithDiagnostics(text: "link-previews = true\n")
        XCTAssertEqual(on.config.linkPreviews, .on)

        let invalid = GuiConfig.parseWithDiagnostics(text: "link-previews = sometimes\n")
        XCTAssertEqual(invalid.diagnostics.count, 1)
        XCTAssertEqual(invalid.diagnostics.first?.severity, .error)
        XCTAssertEqual(invalid.diagnostics.first?.key, "link-previews")
        XCTAssertEqual(invalid.config.linkPreviews, .on)

        let invalidLink = GuiConfig.parseWithDiagnostics(text: "link = https://example.com\n")
        XCTAssertEqual(invalidLink.diagnostics.count, 1)
        XCTAssertEqual(invalidLink.diagnostics.first?.severity, .error)
        XCTAssertEqual(invalidLink.diagnostics.first?.key, "link")
        XCTAssertTrue(invalidLink.diagnostics.first?.message.contains("invalid link rule") == true)
        XCTAssertTrue(invalidLink.config.linkRules.isEmpty)

        let validLink = GuiConfig.parseWithDiagnostics(text: """
        link = regex:"BUG-[0-9]+",action:open,highlight:hover
        """)
        XCTAssertTrue(validLink.diagnostics.isEmpty, "\(validLink.diagnostics)")
        XCTAssertEqual(validLink.config.linkRules.count, 1)
        XCTAssertEqual(validLink.config.linkRules.first?.regex, "BUG-[0-9]+")
        XCTAssertEqual(validLink.config.linkRules.first?.action, .open)
        XCTAssertEqual(validLink.config.linkRules.first?.highlight, .hover)
    }

    @MainActor
    func testPanePreviewVisibilityHonorsOSC8Source() {
        let config = GuiConfig()
        let theme = TerminalTheme.createDesign(light: false)
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }

        XCTAssertFalse(pane.shouldShowLinkPreview(config: config))
        pane.hoveredLinkURL = "https://example.com"
        pane.hoveredLinkIsOSC8 = false
        XCTAssertTrue(pane.shouldShowLinkPreview(config: config))

        var osc8Config = config
        osc8Config.linkPreviews = .osc8
        XCTAssertFalse(pane.shouldShowLinkPreview(config: osc8Config))
        pane.hoveredLinkIsOSC8 = true
        XCTAssertTrue(pane.shouldShowLinkPreview(config: osc8Config))

        var offConfig = config
        offConfig.linkPreviews = .off
        XCTAssertFalse(pane.shouldShowLinkPreview(config: offConfig))

        pane.clearHoveredLink()
        XCTAssertNil(pane.hoveredLinkURL)
        XCTAssertFalse(pane.hoveredLinkIsOSC8)
    }
}

@MainActor
final class ConfigBehaviorTests: XCTestCase {
    func testSelectionWordCharsChangesRealSelectWordBoundary() {
        let theme = TerminalTheme.createDesign(light: false)
        let session = GhosttySession(cols: 40, rows: 4, theme: theme)
        defer { session.close() }
        session.feedVT("foo-bar:baz")

        session.selectWord(col: 5, row: 0)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), "foo-bar")

        var config = GuiConfig()
        config.applyText("selection-word-chars = -:")
        session.applyConfig(config, theme: theme)
        session.selectWord(col: 5, row: 0)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), "bar")

        // Only '-' is a boundary now, so ':' stays inside the word.
        config.applyText("selection-word-chars = -")
        session.applyConfig(config, theme: theme)
        session.selectWord(col: 5, row: 0)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), "bar:baz")

        // A tab in the boundary list still splits words.
        config.applyText(#"selection-word-chars = "\t-""#)
        session.applyConfig(config, theme: theme)
        session.selectWord(col: 5, row: 0)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), "bar:baz")
    }

    func testClipboardWritePolicyAllowDenyAskRememberAndClear() {
        let theme = TerminalTheme.createDesign(light: false)
        let output = PTYOutputBox()
        let recorder = ClipboardWriteRecorder()

        func makeConfiguredSession(_ text: String) -> GhosttySession {
            let session = GhosttySession(cols: 40, rows: 6, theme: theme)
            var config = GuiConfig()
            config.applyText(text)
            session.applyConfig(config, theme: theme)
            session.ptyWrite = { output.append($0) }
            session.clipboardWriter = recorder.write
            return session
        }

        // allow: OSC 52 writes text and clears on empty payload.
        let allowSession = makeConfiguredSession("clipboard-write = allow\n")
        defer { allowSession.close() }
        allowSession.feedVT("\u{1B}]52;c;aGVsbG8=\u{07}")
        XCTAssertEqual(recorder.calls.count, 1)
        XCTAssertEqual(recorder.calls[0].0, .standard)
        XCTAssertEqual(recorder.calls[0].1.first?.mime, "text/plain")
        XCTAssertEqual(recorder.calls[0].1.first?.data, Data("hello".utf8))

        allowSession.feedVT("\u{1B}]52;c;\u{07}")
        XCTAssertEqual(recorder.calls.count, 2)
        XCTAssertTrue(recorder.calls[1].1.isEmpty, "empty payload requests a clipboard clear")

        // Base64 invalid data is discarded by the library and never reaches the callback.
        allowSession.feedVT("\u{1B}]52;c;!!!bad!!!\u{07}")
        XCTAssertEqual(recorder.calls.count, 2)

        // deny: OSC 52 does not reach the writer.
        let denySession = makeConfiguredSession("clipboard-write = deny\n")
        defer { denySession.close() }
        denySession.feedVT("\u{1B}]52;c;aGVsbG8=\u{07}")
        XCTAssertEqual(recorder.calls.count, 2)

        // ask: prompts; denial skips the writer, approval writes.
        let askSession = makeConfiguredSession("clipboard-write = ask\n")
        defer { askSession.close() }
        var prompts: [GuiClipboardWriteRequest] = []
        var decision = GuiClipboardWriteDecision(allow: false)
        askSession.clipboardWriteConfirmation = { request in
            prompts.append(request)
            return decision
        }
        askSession.feedVT("\u{1B}]52;c;YXNr\u{07}")
        XCTAssertEqual(prompts.count, 1)
        XCTAssertEqual(prompts.first?.contents.first?.data, Data("ask".utf8))
        XCTAssertEqual(recorder.calls.count, 2)

        decision = GuiClipboardWriteDecision(allow: true)
        askSession.feedVT("\u{1B}]52;c;b2s=\u{07}")
        XCTAssertEqual(prompts.count, 2)
        XCTAssertEqual(recorder.calls.count, 3)
        XCTAssertEqual(recorder.calls.last?.1.first?.data, Data("ok".utf8))

        // Unsupported destination/mime returns a failure without writing.
        let bridgeUnsupported = GhosttyClipboardWriteBridge.evaluate(
            request: GuiClipboardWriteRequest(
                location: .primary,
                contents: [GuiClipboardRepresentation(mime: "text/plain", data: Data("x".utf8))]
            ),
            policy: .allow,
            confirmation: { _ in GuiClipboardWriteDecision(allow: true) }
        )
        XCTAssertEqual(bridgeUnsupported.result, GHOSTTY_CLIPBOARD_WRITE_RESULT_UNSUPPORTED)

        let invalidData = GhosttyClipboardWriteBridge.evaluate(
            request: GuiClipboardWriteRequest(
                location: .standard,
                contents: [GuiClipboardRepresentation(mime: "text/plain", data: Data([0xFF, 0xFE]))]
            ),
            policy: .allow,
            confirmation: { _ in GuiClipboardWriteDecision(allow: true) }
        )
        XCTAssertEqual(invalidData.result, GHOSTTY_CLIPBOARD_WRITE_RESULT_INVALID_DATA)

        // Writer failure maps to IO_ERROR.
        recorder.shouldSucceed = false
        let result = GhosttyClipboardWriteBridge.evaluate(
            request: GuiClipboardWriteRequest(
                location: .standard,
                contents: [GuiClipboardRepresentation(mime: "text/plain", data: Data("x".utf8))]
            ),
            policy: .allow,
            confirmation: { _ in GuiClipboardWriteDecision(allow: true) }
        )
        XCTAssertEqual(result.result, GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS)
        recorder.shouldSucceed = true
    }

    func testClipboardWriteLimitAndKittyStatuses() {
        let theme = TerminalTheme.createDesign(light: false)
        let output = PTYOutputBox()
        let recorder = ClipboardWriteRecorder()

        func feedKittyWrite(_ session: GhosttySession, id: String, data: String) {
            session.feedVT("\u{1B}]5522;type=write:id=\(id)\u{1B}\\")
            session.feedVT("\u{1B}]5522;type=wdata:mime=dGV4dC9wbGFpbg==;\(data)\u{1B}\\")
            session.feedVT("\u{1B}]5522;type=wdata\u{1B}\\")
        }

        // Default limit is 64 MiB and reported through the library.
        let defaultSession = GhosttySession(cols: 40, rows: 6, theme: theme)
        defer { defaultSession.close() }
        var config = GuiConfig()
        defaultSession.applyConfig(config, theme: theme)
        XCTAssertEqual(defaultSession.reportedClipboardWriteLimitBytes(), 64 * 1024 * 1024)

        // A tiny limit rejects the whole write with EFBIG and never calls the writer.
        config.applyText("clipboard-write-limit-bytes = 4\n")
        defaultSession.applyConfig(config, theme: theme)
        XCTAssertEqual(defaultSession.reportedClipboardWriteLimitBytes(), 4)
        defaultSession.ptyWrite = { output.append($0) }
        defaultSession.clipboardWriter = recorder.write
        // Stream "Hell" (4 bytes, within limit) then "o" which overflows.
        defaultSession.feedVT("\u{1B}]5522;type=write:id=c1\u{1B}\\")
        defaultSession.feedVT("\u{1B}]5522;type=wdata:mime=dGV4dC9wbGFpbg==;SGVsbA==\u{1B}\\")
        defaultSession.feedVT("\u{1B}]5522;type=wdata:mime=dGV4dC9wbGFpbg==;bw==\u{1B}\\")
        defaultSession.feedVT("\u{1B}]5522;type=wdata\u{1B}\\")
        XCTAssertEqual(recorder.calls.count, 0)
        XCTAssertTrue(output.text.contains("\u{1B}]5522;type=write:status=EFBIG:id=c1\u{1B}\\"), output.text)

        // unlimited removes the cap.
        output.clear()
        config.applyText("clipboard-write-limit-bytes = unlimited\n")
        defaultSession.applyConfig(config, theme: theme)
        XCTAssertEqual(defaultSession.reportedClipboardWriteLimitBytes(), UInt64.max)
        feedKittyWrite(defaultSession, id: "u1", data: "SGVsbG8=") // "Hello"
        XCTAssertEqual(recorder.calls.count, 1)
        XCTAssertEqual(output.text.contains("status=DONE"), true)

        // zero rejects non-empty writes.
        output.clear()
        config.applyText("clipboard-write-limit-bytes = 0\n")
        defaultSession.applyConfig(config, theme: theme)
        XCTAssertEqual(defaultSession.reportedClipboardWriteLimitBytes(), 0)
        feedKittyWrite(defaultSession, id: "z1", data: "SGVsbG8=")
        XCTAssertEqual(recorder.calls.count, 1)
        XCTAssertTrue(output.text.contains("status=EFBIG:id=z1"))

        // Ask + session password grant skips the second prompt.
        output.clear()
        config.applyText("""
        clipboard-write = ask
        clipboard-write-limit-bytes = unlimited
        """)
        let kittySession = GhosttySession(cols: 40, rows: 6, theme: theme)
        defer { kittySession.close() }
        kittySession.applyConfig(config, theme: theme)
        kittySession.ptyWrite = { output.append($0) }
        kittySession.clipboardWriter = recorder.write
        var promptCount = 0
        kittySession.clipboardWriteConfirmation = { request in
            promptCount += 1
            XCTAssertEqual(request.name, "app")
            XCTAssertTrue(request.canRemember)
            XCTAssertFalse(request.granted)
            return GuiClipboardWriteDecision(allow: true, remember: true)
        }
        kittySession.feedVT("\u{1B}]5522;type=write:id=w:pw=c2VjcmV0:name=YXBw\u{1B}\\")
        kittySession.feedVT("\u{1B}]5522;type=wdata:mime=dGV4dC9wbGFpbg==;R2hvc3Q=\u{1B}\\")
        kittySession.feedVT("\u{1B}]5522;type=wdata\u{1B}\\")
        XCTAssertEqual(promptCount, 1)
        XCTAssertEqual(recorder.calls.count, 2)
        XCTAssertTrue(output.text.contains("status=DONE:id=w"))

        output.clear()
        kittySession.feedVT("\u{1B}]5522;type=write:id=w2:pw=c2VjcmV0:name=YXBw\u{1B}\\")
        kittySession.feedVT("\u{1B}]5522;type=wdata:mime=dGV4dC9wbGFpbg==;R2hvc3Qy\u{1B}\\")
        kittySession.feedVT("\u{1B}]5522;type=wdata\u{1B}\\")
        XCTAssertEqual(promptCount, 1, "remembered grant must skip the prompt")
        XCTAssertEqual(recorder.calls.count, 3)
        XCTAssertTrue(output.text.contains("status=DONE:id=w2"))

        // Deny answers EPERM for Kitty writes.
        output.clear()
        config.applyText("clipboard-write = deny\n")
        let denyKitty = GhosttySession(cols: 40, rows: 6, theme: theme)
        defer { denyKitty.close() }
        denyKitty.applyConfig(config, theme: theme)
        denyKitty.ptyWrite = { output.append($0) }
        denyKitty.clipboardWriter = recorder.write
        denyKitty.feedVT("\u{1B}]5522;type=write:id=d\u{1B}\\")
        denyKitty.feedVT("\u{1B}]5522;type=wdata:mime=dGV4dC9wbGFpbg==;R2hvc3Q=\u{1B}\\")
        denyKitty.feedVT("\u{1B}]5522;type=wdata\u{1B}\\")
        XCTAssertEqual(recorder.calls.count, 3)
        XCTAssertTrue(output.text.contains("status=EPERM:id=d"), output.text)
    }

    func testAskDefaultClipboardWriteConfirmationDeniesHeadlessQuickly() {
        let session = GhosttySession(cols: 40, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        var config = GuiConfig()
        config.applyText("clipboard-write = ask\n")
        session.applyConfig(config, theme: .createDesign(light: false))
        let recorder = ClipboardWriteRecorder()
        session.clipboardWriter = recorder.write
        let started = Date()
        session.feedVT("\u{1B}]52;c;aGVsbG8=\u{07}")
        XCTAssertLessThan(Date().timeIntervalSince(started), 2.0)
        XCTAssertEqual(recorder.calls.count, 0)
    }

    func testClipboardCodepointMapAppliesToPlainCopiesOnly() {
        let theme = TerminalTheme.createDesign(light: false)
        let session = GhosttySession(cols: 20, rows: 4, theme: theme)
        defer { session.close() }
        var config = GuiConfig()
        config.applyText("""
        clipboard-codepoint-map = U+0041=XY
        clipboard-codepoint-map = U+2500-U+2501=box
        """)
        session.applyConfig(config, theme: theme)
        session.feedVT("A─━")
        session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 0)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), "XYboxbox")
        XCTAssertEqual(session.copyScreen(trimTrailingSpaces: false), "XYboxbox")

        let vt = session.copySelectionVT() ?? ""
        XCTAssertTrue(vt.contains("A"))
        XCTAssertFalse(vt.contains("XY"), "codepoint map must not rewrite VT output")
        let html = session.copySelectionHTML() ?? ""
        XCTAssertTrue(html.contains("A"))
        XCTAssertFalse(html.contains("XY"), "codepoint map must not rewrite HTML output")

        // Later entries win for overlaps.
        config.applyText("""
        clipboard-codepoint-map = U+0041=first
        clipboard-codepoint-map = U+0041=second
        """)
        session.applyConfig(config, theme: theme)
        config.clipboardCodepointMap = ClipboardCodepointMap(entries: [])
        config.applyText("""
        clipboard-codepoint-map = U+0041=first
        clipboard-codepoint-map = U+0041=second
        """)
        session.applyConfig(config, theme: theme)
        session.setSelection(startCol: 0, startRow: 0, endCol: 0, endRow: 0)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), "second")
    }

    func testEnvOverridesAutoVariablesInRealPty() async {
        var config = GuiConfig()
        config.applyText("""
        shell-integration = off
        env = GUI_ENV_PROBE=from-config
        env = TERM=gui-env-term
        env = TERM_PROGRAM=custom-program
        env = GUI_ENV_REMOVED=nope
        env = GUI_ENV_REMOVED=
        """)
        let session = GhosttySession(cols: 100, rows: 10, theme: .createDesign(light: false))
        defer { session.close() }
        session.applyConfig(config, theme: .createDesign(light: false))
        let command = "/bin/sh -c 'printf \"%s|%s|%s|%s\\n\" \"$GUI_ENV_PROBE\" \"$TERM\" \"$TERM_PROGRAM\" \"${GUI_ENV_REMOVED-unset}\"'"
        session.startShell(command: command, workingDirectory: "/tmp")
        let screen = await waitForScreen(session, containing: "from-config|gui-env-term|custom-program|unset")
        XCTAssertTrue(screen.contains("from-config|gui-env-term|custom-program|unset"), screen)
    }

    func testShellIntegrationEnvironmentOverriddenByUserEnv() {
        let planOnly = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-256color",
            shellIntegration: "detect",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/zsh",
            shellArguments: [],
            userEnvironment: [:]
        )
        let autoZdotdir = planOnly.environment["ZDOTDIR"]
        XCTAssertNotNil(autoZdotdir)
        XCTAssertEqual(autoZdotdir, planOnly.plan.environment["ZDOTDIR"])
        XCTAssertEqual(planOnly.environment["TERM"], "xterm-256color")
        XCTAssertEqual(planOnly.environment["TERM_PROGRAM"], "Gui")

        let overridden = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-256color",
            shellIntegration: "detect",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/zsh",
            shellArguments: [],
            userEnvironment: [
                "ZDOTDIR": "/custom/zdot",
                "TERM": "user-term",
                "TERM_PROGRAM": "user-prog",
                "CUSTOM_KEY": "custom-value",
            ]
        )
        XCTAssertEqual(overridden.environment["ZDOTDIR"], "/custom/zdot")
        XCTAssertEqual(overridden.environment["TERM"], "user-term")
        XCTAssertEqual(overridden.environment["TERM_PROGRAM"], "user-prog")
        XCTAssertEqual(overridden.environment["CUSTOM_KEY"], "custom-value")
    }

    func testInputSourcesResolveAllOrNothing() throws {
        let root = try makeTempDirectory("gui-input")
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("middle.txt")
        try "middle-".write(to: file, atomically: true, encoding: .utf8)

        let combined = TerminalInputSource.resolve([
            .raw(Data("start-".utf8)),
            .path(file.path),
            .raw(Data("end".utf8)),
        ], workingDirectory: "/tmp")
        XCTAssertEqual(combined, Data("start-middle-end".utf8))

        XCTAssertEqual(TerminalInputSource.resolve([], workingDirectory: "/tmp"), Data())
        XCTAssertNil(TerminalInputSource.resolve([.path("/nonexistent/gui-input-xyz")], workingDirectory: "/tmp"))
        XCTAssertNil(TerminalInputSource.resolve([.path(root.path)], workingDirectory: "/tmp"))

        // Relative paths resolve against the terminal working directory.
        let relative = TerminalInputSource.resolve([.path("middle.txt")], workingDirectory: root.path)
        XCTAssertEqual(relative, Data("middle-".utf8))

        // FIFOs and devices are rejected (and never opened/blocked on).
        let fifo = root.appendingPathComponent("pipe")
        XCTAssertEqual(mkfifo(fifo.path, 0o600), 0)
        XCTAssertNil(TerminalInputSource.resolve([.path(fifo.path)], workingDirectory: "/tmp"))

        // Files over 10 MiB are rejected before reading.
        let huge = root.appendingPathComponent("huge.bin")
        FileManager.default.createFile(atPath: huge.path, contents: Data())
        XCTAssertEqual(truncate(huge.path, off_t(TerminalInputSource.maxFileBytes + 1)), 0)
        XCTAssertNil(TerminalInputSource.resolve([.path(huge.path)], workingDirectory: "/tmp"))
    }

    func testTitleReportOptionWiresTerminalResponse() {
        let theme = TerminalTheme.createDesign(light: false)
        let session = GhosttySession(cols: 40, rows: 6, theme: theme)
        defer { session.close() }
        let output = PTYOutputBox()
        session.ptyWrite = { output.append($0) }
        session.feedVT("\u{1B}]2;My Title\u{1B}\\")

        // Disabled by default: CSI 21 t produces nothing.
        session.feedVT("\u{1B}[21t")
        XCTAssertTrue(output.text.isEmpty)

        var config = GuiConfig()
        config.applyText("title-report = true\n")
        session.applyConfig(config, theme: theme)
        session.feedVT("\u{1B}[21t")
        XCTAssertEqual(output.text, "\u{1B}]lMy Title\u{1B}\\")

        config.applyText("title-report = false\n")
        session.applyConfig(config, theme: theme)
        output.clear()
        session.feedVT("\u{1B}[21t")
        XCTAssertTrue(output.text.isEmpty)
    }

    @MainActor
    func testClipboardCodepointMapDoesNotAffectURLCopy() {
        let pasteboard = NSPasteboard.general
        let previous = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            if let previous {
                pasteboard.setString(previous, forType: .string)
            }
        }

        var config = GuiConfig()
        config.command = "/bin/cat"
        config.applyText("""
        clipboard-codepoint-map = U+0068=X
        clipboard-codepoint-map = U+0074=Y
        """)
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let pane = store.focusedPane!
        pane.hoveredLinkURL = "https://example.com"
        store.performAction("copy_url_to_clipboard")
        XCTAssertEqual(pasteboard.string(forType: .string), "https://example.com")

        pane.titleOverride = "Title"
        store.performAction("copy_title_to_clipboard")
        XCTAssertEqual(pasteboard.string(forType: .string), "Title")
    }

    func testInputRawPathConcatenationAndEmptyInRealPty() async throws {
        let root = try makeTempDirectory("gui-pty-input")
        defer { try? FileManager.default.removeItem(at: root) }
        let middle = root.appendingPathComponent("middle.txt")
        try "middle-".write(to: middle, atomically: true, encoding: .utf8)
        let pathOnly = root.appendingPathComponent("path-only.txt")
        try "pathline\n".write(to: pathOnly, atomically: true, encoding: .utf8)

        var config = GuiConfig()
        config.applyText("""
        shell-integration = off
        input = raw:start-
        input = path:\(middle.path)
        input = raw:end\\n
        """)
        let session = GhosttySession(cols: 80, rows: 10, theme: .createDesign(light: false))
        defer { session.close() }
        session.applyConfig(config, theme: .createDesign(light: false))
        session.startShell(
            command: "/bin/sh -c 'IFS= read -r line; printf \"GOT=%s\\n\" \"$line\"'",
            workingDirectory: "/tmp"
        )
        let screen = await waitForScreen(session, containing: "GOT=start-middle-end")
        XCTAssertTrue(screen.contains("GOT=start-middle-end"), screen)

        // Path input is read at launch too.
        let pathConfigText = """
        shell-integration = off
        input = path:\(pathOnly.path)
        """
        let pathSession = GhosttySession(cols: 80, rows: 10, theme: .createDesign(light: false))
        defer { pathSession.close() }
        var pathConfig = GuiConfig()
        pathConfig.applyText(pathConfigText)
        pathSession.applyConfig(pathConfig, theme: .createDesign(light: false))
        pathSession.startShell(
            command: "/bin/sh -c 'IFS= read -r line; printf \"GOT=%s\\n\" \"$line\"'",
            workingDirectory: "/tmp"
        )
        let pathScreen = await waitForScreen(pathSession, containing: "GOT=pathline")
        XCTAssertTrue(pathScreen.contains("GOT=pathline"), pathScreen)

        // Missing source in the batch means nothing is sent at all.
        let missingSession = GhosttySession(cols: 80, rows: 10, theme: .createDesign(light: false))
        defer { missingSession.close() }
        var missingConfig = GuiConfig()
        missingConfig.applyText("""
        shell-integration = off
        input = raw:SHOULD_NOT_SEND\\n
        input = path:/nonexistent/gui-input-file-xyz
        """)
        missingSession.applyConfig(missingConfig, theme: .createDesign(light: false))
        missingSession.startShell(
            command: "/bin/sh -c 'IFS= read -r -t 1 line || echo NOINPUT'",
            workingDirectory: "/tmp"
        )
        let missingScreen = await waitForScreen(missingSession, containing: "NOINPUT")
        XCTAssertTrue(missingScreen.contains("NOINPUT"), missingScreen)
        XCTAssertFalse(missingScreen.contains("SHOULD_NOT_SEND"), missingScreen)

        // `input =` clears previous entries.
        var clearedConfig = GuiConfig()
        clearedConfig.applyText("""
        shell-integration = off
        input = raw:SHOULD_NOT_SEND\\n
        input =
        """)
        XCTAssertTrue(clearedConfig.input.isEmpty)
    }
}

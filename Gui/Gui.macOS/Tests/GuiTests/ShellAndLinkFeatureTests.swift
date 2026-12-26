import AppKit
import Foundation
import XCTest
@testable import Gui

final class DefaultLinkRegexTests: XCTestCase {
    private func match(_ line: String, hoverNeedle: String? = nil) -> TerminalLinkDetector.Match? {
        let cells = line.map { String($0) }
        let needle = hoverNeedle ?? ""
        let hoverCol: Int
        if let range = line.range(of: needle) {
            hoverCol = line.distance(from: line.startIndex, to: range.lowerBound)
        } else {
            hoverCol = 0
        }
        return TerminalLinkDetector.urlMatch(cells: cells, row: 0, hoverCol: hoverCol)
    }

    func testGhosttyDefaultURLAndPathVectors() {
        let cases: [(input: String, expect: String)] = [
            ("hello https://example.com world", "https://example.com"),
            ("https://example.com/foo(bar) more", "https://example.com/foo(bar)"),
            ("https://example.com/foo(bar)baz more", "https://example.com/foo(bar)baz"),
            ("Link inside (https://example.com) parens", "https://example.com"),
            ("Link period https://example.com. More text.", "https://example.com"),
            ("Link trailing comma https://example.com, more text.", "https://example.com"),
            ("Link in double quotes \"https://example.com\" and more", "https://example.com"),
            ("Link in single quotes 'https://example.com' and more", "https://example.com"),
            ("some file with https://google.com https://duckduckgo.com links.", "https://google.com"),
            ("and links in it. links https://yahoo.com mailto:test@example.com ssh://1.2.3.4", "https://yahoo.com"),
            ("also match http://example.com non-secure links", "http://example.com"),
            ("match tel://+12123456789 phone numbers", "tel://+12123456789"),
            ("match with query url https://example.com?query=1&other=2 and more text.", "https://example.com?query=1&other=2"),
            ("url with dashes [mode 2027](https://github.com/contour-terminal/terminal-unicode-core) for better unicode support", "https://github.com/contour-terminal/terminal-unicode-core"),
            ("dot.http://example.com", "http://example.com"),
            ("weird characters https://example.com/~user/?query=1&other=2#hash and more", "https://example.com/~user/?query=1&other=2#hash"),
            ("square brackets https://example.com/[foo] and more", "https://example.com/[foo]"),
            ("[13]:TooManyStatements: TempFile#assign_temp_file_to_entity has approx 7 statements [https://example.com/docs/Too-Many-Statements.md]", "https://example.com/docs/Too-Many-Statements.md"),
            ("match ftp://example.com ftp links", "ftp://example.com"),
            ("match file://example.com file links", "file://example.com"),
            ("match ssh://example.com ssh links", "ssh://example.com"),
            ("match git://example.com git links", "git://example.com"),
            ("/tmp/test.txt http://www.google.com", "/tmp/test.txt"),
            ("match tel:+18005551234 tel links", "tel:+18005551234"),
            ("match magnet:?xt=urn:btih:1234567890 magnet links", "magnet:?xt=urn:btih:1234567890"),
            ("match ipfs://QmSomeHashValue ipfs links", "ipfs://QmSomeHashValue"),
            ("match ipns://QmSomeHashValue ipns links", "ipns://QmSomeHashValue"),
            ("match gemini://example.com gemini links", "gemini://example.com"),
            ("match gopher://example.com gopher links", "gopher://example.com"),
            ("match news:comp.infosystems.www.servers.unix news links", "news:comp.infosystems.www.servers.unix"),
            ("/Users/ghostty.user/code/example.py", "/Users/ghostty.user/code/example.py"),
            ("/Users/ghostty.user/code/../example.py", "/Users/ghostty.user/code/../example.py"),
            ("/Users/ghostty.user/code/../example.py hello world", "/Users/ghostty.user/code/../example.py"),
            ("../example.py", "../example.py"),
            ("../example.py ", "../example.py"),
            ("first time ../example.py contributor ", "../example.py"),
            ("[link](/home/user/ghostty.user/example)", "/home/user/ghostty.user/example"),
            ("Serving HTTP on :: port 8000 (http://[::]:8000/)", "http://[::]:8000/"),
            ("IPv6 address https://[2001:db8::1]:8080/path", "https://[2001:db8::1]:8080/path"),
            ("IPv6 localhost http://[::1]:3000", "http://[::1]:3000"),
            ("Complex IPv6 https://[2001:db8:85a3:8d3:1319:8a2e:370:7348]:443/", "https://[2001:db8:85a3:8d3:1319:8a2e:370:7348]:443/"),
            ("IPv6 with path https://[2001:db8::1]/path/to/resource", "https://[2001:db8::1]/path/to/resource"),
            ("IPv6 with query https://[2001:db8::1]:8080/api?param=value&other=123", "https://[2001:db8::1]:8080/api?param=value&other=123"),
            ("IPv6 compressed http://[2001:db8::]:80/", "http://[2001:db8::]:80/"),
            ("IPv6 multiple zeros http://[2001:0:0:0:0:0:0:1]", "http://[2001:0:0:0:0:0:0:1]"),
            ("IPv6 link-local https://[fe80::1234:5678:9abc]", "https://[fe80::1234:5678:9abc]"),
            ("IPv6 multicast http://[ff02::1]/stream", "http://[ff02::1]/stream"),
            ("IPv6 in markdown [link](http://[2001:db8::1]/docs)", "http://[2001:db8::1]/docs"),
            ("./spaces-end.   ", "./spaces-end"),
            ("./space middle", "./space middle"),
            ("../test folder/file.txt", "../test folder/file.txt"),
            ("/tmp/test folder/file.txt", "/tmp/test folder/file.txt"),
            ("/tmp/test  folder/file.txt", "/tmp/test"),
            ("diff --git a/src/font/shaper/harfbuzz.zig b/src/font/shaper/harfbuzz.zig", "a/src/font/shaper/harfbuzz.zig"),
            ("/tmp/foo /tmp/bar", "/tmp/foo"),
            ("/tmp/foo.txt /tmp/bar.txt", "/tmp/foo.txt"),
            ("src/config/url.zig", "src/config/url.zig"),
            ("app/folder/file.rb:1", "app/folder/file.rb:1"),
            ("modified:   src/config/url.zig", "src/config/url.zig"),
            ("lib/ghostty/terminal.zig:42:10", "lib/ghostty/terminal.zig:42:10"),
            ("some-pkg/src/file.txt more text", "some-pkg/src/file.txt"),
            ("src/foo.c,baz.txt", "src/foo.c"),
            ("~/foo/bar.txt", "~/foo/bar.txt"),
            ("open ~/Documents/notes.md please", "~/Documents/notes.md"),
            ("~/.config/ghostty/config", "~/.config/ghostty/config"),
            ("directory: ~/src/ghostty-org/ghostty", "~/src/ghostty-org/ghostty"),
            ("$HOME/src/config/url.zig", "$HOME/src/config/url.zig"),
            ("project dir: $PWD/src/ghostty/main.zig", "$PWD/src/ghostty/main.zig"),
            ("foo/$BAR/baz", "foo/$BAR/baz"),
            (".foo/bar/$VAR", ".foo/bar/$VAR"),
            (".config/ghostty/config", ".config/ghostty/config"),
            ("loaded from .local/share/ghostty/state.db now", ".local/share/ghostty/state.db"),
            ("../some/where", "../some/where"),
            ("  - shared/src/foo/SomeItem.m:12, shared/src/", "shared/src/foo/SomeItem.m:12"),
            ("foo.local/share", "foo.local/share"),
            ("2024/report.txt", "2024/report.txt"),
            ("./foo bar,baz", "./foo bar"),
            ("/tmp/foo bar,baz", "/tmp/foo bar"),
            ("./.config/ghostty: Needs upstream (main)", "./.config/ghostty"),
            ("./Downloads: Operation not permitted", "./Downloads"),
            ("See /etc/hosts.", "/etc/hosts"),
            ("Wrote ./out/report.pdf.", "./out/report.pdf"),
            ("Edit src/config/url.zig.", "src/config/url.zig"),
            ("Loading /usr/share/foo...", "/usr/share/foo"),
            ("Shift+Cmd+click ~/.config/ghostty/config again.", "~/.config/ghostty/config"),
            ("Is it in /etc/hosts?", "/etc/hosts"),
            ("Did you edit src/main.zig?", "src/main.zig"),
            ("Edit ./config.toml!", "./config.toml"),
            ("see /etc/hosts; then reload", "/etc/hosts"),
            ("./foo bar! wow", "./foo bar"),
            ("cd ../..", "../.."),
            ("cd ../../..", "../../.."),
            ("ls /tmp/..", "/tmp/.."),
            ("ls ~/.", "~/."),
        ]

        for testCase in cases {
            let found = match(testCase.input, hoverNeedle: testCase.expect)
            XCTAssertEqual(found?.text, testCase.expect, "input: \(testCase.input)")
        }

        let noMatchCases = [
            "input/output",
            "foo/bar",
            "$10/bar",
            "$10/$20",
            "$10/bar.txt",
            "foo/bar,baz.txt",
            "foo$BAR/baz.txt",
            "foo~/bar.txt",
            "// foo bar",
            "//foo",
            "see foo/bar.",
        ]
        for line in noMatchCases {
            let cells = line.map { String($0) }
            for col in 0..<max(1, cells.count) {
                XCTAssertNil(
                    TerminalLinkDetector.urlMatch(cells: cells, row: 0, hoverCol: col),
                    "unexpected match in \(line) at \(col)"
                )
            }
        }
    }

    func testWWWMatchesAsURL() throws {
        let line = "visit www.example.com/path?q=1 now"
        let cells = line.map { String($0) }
        let hoverCol = line.distance(from: line.startIndex, to: line.range(of: "www.")!.lowerBound)
        let found = try XCTUnwrap(TerminalLinkDetector.urlMatch(cells: cells, row: 0, hoverCol: hoverCol))
        XCTAssertEqual(found.text, "www.example.com/path?q=1")
        XCTAssertEqual(found.kind, .url)
        XCTAssertEqual(
            TerminalLinkPath.openURL(for: found.text, workingDirectory: "/tmp")?.absoluteString,
            "https://www.example.com/path?q=1"
        )
    }
}

// MARK: - Link rules, matching priority, path resolution

final class LinkRuleAndMatchingTests: XCTestCase {
    func testLinkHighlightAndModsParsing() {
        XCTAssertEqual(LinkMods.parse("cmd"), .superMod)
        XCTAssertEqual(LinkMods.parse("super"), .superMod)
        XCTAssertEqual(LinkMods.parse("ctrl+shift"), [.ctrl, .shift])
        XCTAssertEqual(LinkMods.parse("alt,opt"), [.alt])
        XCTAssertNil(LinkMods.parse("meta"))

        XCTAssertEqual(LinkHighlight.parse("always"), .always)
        XCTAssertEqual(LinkHighlight.parse("hover"), .hover)
        XCTAssertEqual(LinkHighlight.parse("hover_mods:cmd"), .hoverMods(.superMod))
        XCTAssertEqual(LinkHighlight.parse("always_mods:ctrl+shift"), .alwaysMods([.ctrl, .shift]))
        XCTAssertNil(LinkHighlight.parse("often"))
        XCTAssertNil(LinkHighlight.parse("hover_mods:meta"))

        XCTAssertTrue(LinkHighlight.always.matches(mods: []))
        XCTAssertTrue(LinkHighlight.hover.matches(mods: [.shift]))
        XCTAssertTrue(LinkHighlight.hoverMods(.superMod).matches(mods: .superMod))
        XCTAssertFalse(LinkHighlight.hoverMods(.superMod).matches(mods: [.superMod, .shift]))
        XCTAssertFalse(LinkHighlight.alwaysMods([.ctrl, .alt]).matches(mods: .ctrl))
        // Double-click mode ignores modifier requirements.
        XCTAssertTrue(LinkHighlight.hoverMods(.superMod).matches(mods: nil))
    }

    func testLinkRuleParseQuotesEscapesAndDiagnostics() {
        switch LinkRule.parse(#"regex:"BUG-[0-9]+,foo",action:open,highlight:hover_mods:cmd"#) {
        case .success(let rule):
            XCTAssertEqual(rule.regex, "BUG-[0-9]+,foo")
            XCTAssertEqual(rule.action, .open)
            XCTAssertEqual(rule.highlight, .hoverMods(.superMod))
        case .failure(let error):
            XCTFail("unexpected failure: \(error)")
        }

        let defaults = try? LinkRule.parse("regex=BUG-[0-9]+").get()
        XCTAssertEqual(defaults?.action, .open)
        XCTAssertEqual(defaults?.highlight, .defaultRule)

        switch LinkRule.parse(#"regex:"a\"b\\c""#) {
        case .success(let rule):
            XCTAssertEqual(rule.regex, #"a"b\c"#)
        case .failure(let error):
            XCTFail("unexpected failure: \(error)")
        }

        let copyRule = try? LinkRule.parse("regex:BUG-[0-9]+,action:copy_url_to_clipboard,highlight:always").get()
        XCTAssertEqual(copyRule?.action, .copyURLToClipboard)
        XCTAssertEqual(copyRule?.highlight, .always)

        XCTAssertThrowsError(try LinkRule.parse("regex:(").get()) { error in
            let message = (error as? LinkRuleParseError)?.message ?? ""
            XCTAssertTrue(message.contains("invalid regex"), message)
        }
        for bad in [
            "action:open",
            "regex:x,action:explode",
            "regex:x,highlight:often",
            "regex:x,bogus:1",
            "regex:x,unknown",
            "regex:\"unterminated",
            "regex:x,highlight:hover_mods:nope",
        ] {
            if case .success = LinkRule.parse(bad) {
                XCTFail("expected failure for \(bad)")
            }
        }
    }

    func testConfigAccumulatesLinkRulesAndEmptyClears() {
        let parsed = GuiConfig.parseWithDiagnostics(text: """
        link = regex:first,action:open,highlight:hover
        link = regex:"second,with,commas",action:copy_url_to_clipboard,highlight:always_mods:cmd
        """)
        XCTAssertTrue(parsed.diagnostics.isEmpty, "\(parsed.diagnostics)")
        XCTAssertEqual(parsed.config.linkRules.count, 2)
        XCTAssertEqual(parsed.config.linkRules[0].regex, "first")
        XCTAssertEqual(parsed.config.linkRules[1].regex, "second,with,commas")
        XCTAssertEqual(parsed.config.linkRules[1].action, .copyURLToClipboard)
        XCTAssertEqual(parsed.config.linkRules[1].highlight, .alwaysMods(.superMod))

        var config = parsed.config
        config.applyText("link =")
        XCTAssertTrue(config.linkRules.isEmpty)
        XCTAssertEqual(config.linkUrl, true)
    }

    func testRulePriorityAndModifierSemantics() {
        let line = "BUG-123 https://example.com /tmp/test.txt"
        let cells = line.map { String($0) }
        func col(of needle: String) -> Int {
            line.distance(from: line.startIndex, to: line.range(of: needle)!.lowerBound)
        }
        let ruleA = LinkRule(regex: "BUG-[0-9]+", action: .open, highlight: .hover)
        let ruleB = LinkRule(regex: "[A-Z]+-[0-9]+", action: .copyURLToClipboard, highlight: .always)
        let wordRule = LinkRule(regex: "example", action: .open, highlight: .hoverMods(.superMod))

        // Earlier configured rules take precedence.
        let first = TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "BUG"),
            mods: [], rules: [ruleA, ruleB], linkUrl: true
        )
        XCTAssertEqual(first?.text, "BUG-123")
        XCTAssertEqual(first?.action, .open)
        XCTAssertEqual(first?.kind, .custom)
        let second = TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "BUG"),
            mods: [], rules: [ruleB, ruleA], linkUrl: true
        )
        XCTAssertEqual(second?.action, .copyURLToClipboard)

        // Configured rules that require cmd do not match without it.
        XCTAssertNil(TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "example"),
            mods: [], rules: [wordRule], linkUrl: false
        ))
        XCTAssertEqual(TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "example"),
            mods: .superMod, rules: [wordRule], linkUrl: false
        )?.action, .open)

        // link-url=false disables the default URL/path matcher only.
        XCTAssertNil(TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "https"),
            mods: .superMod, rules: [ruleA], linkUrl: false
        ))
        let defaultURL = TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "https"),
            mods: .superMod, rules: [ruleA], linkUrl: true
        )
        XCTAssertEqual(defaultURL?.text, "https://example.com")
        XCTAssertEqual(defaultURL?.kind, .url)
        XCTAssertNil(TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "https"),
            mods: [], rules: [ruleA], linkUrl: true
        ))

        // Default matcher covers file paths and reports them as .path.
        let pathMatch = TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "/tmp/test.txt"),
            mods: .superMod, rules: [], linkUrl: true
        )
        XCTAssertEqual(pathMatch?.text, "/tmp/test.txt")
        XCTAssertEqual(pathMatch?.kind, .path)
        XCTAssertTrue(pathMatch?.isPath == true)

        // Double-click mode ignores modifier requirements on rules too.
        let noMods = TerminalLinkDetector.match(
            cells: cells, row: 0, hoverCol: col(of: "example"),
            mods: nil, rules: [wordRule], linkUrl: false
        )
        XCTAssertEqual(noMods?.text, "example")
    }

    func testOSC8PriorityConditions() {
        let hyperlink = (uri: "https://osc8.test", cells: Set([0, 1, 2]))
        XCTAssertNil(TerminalLinkDetector.osc8Match(hyperlink: hyperlink, linkOsc8: false, mods: .superMod))
        XCTAssertNil(TerminalLinkDetector.osc8Match(hyperlink: hyperlink, linkOsc8: true, mods: []))
        XCTAssertNil(TerminalLinkDetector.osc8Match(hyperlink: hyperlink, linkOsc8: true, mods: [.superMod, .shift]))
        let match = TerminalLinkDetector.osc8Match(hyperlink: hyperlink, linkOsc8: true, mods: .superMod)
        XCTAssertEqual(match?.text, "https://osc8.test")
        XCTAssertEqual(match?.isOSC8, true)
        XCTAssertEqual(match?.kind, .osc8)
        // Double-click mode accepts OSC 8 without modifiers.
        XCTAssertEqual(TerminalLinkDetector.osc8Match(hyperlink: hyperlink, linkOsc8: true, mods: nil)?.text, "https://osc8.test")
    }

    func testPathResolutionMatchesGhosttySemantics() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-link-path-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("report.txt")
        try "hello".write(to: file, atomically: true, encoding: .utf8)
        let spaced = root.appendingPathComponent("dir with spaces")
        try FileManager.default.createDirectory(at: spaced, withIntermediateDirectories: true)

        XCTAssertEqual(
            TerminalLinkPath.resolveForOpening("report.txt", workingDirectory: root.path),
            file.path
        )
        XCTAssertEqual(
            TerminalLinkPath.resolveForOpening("./report.txt", workingDirectory: root.path),
            file.path
        )
        XCTAssertEqual(
            TerminalLinkPath.resolveForOpening("dir with spaces", workingDirectory: root.path),
            spaced.path
        )
        XCTAssertNil(TerminalLinkPath.resolveForOpening("missing.txt", workingDirectory: root.path))
        XCTAssertNil(TerminalLinkPath.resolveForOpening(file.path, workingDirectory: root.path))
        XCTAssertNil(TerminalLinkPath.resolveForOpening("report.txt", workingDirectory: ""))

        XCTAssertEqual(
            TerminalLinkPath.openURL(for: "report.txt", workingDirectory: root.path)?.path,
            file.path
        )
        // Missing relative paths fall back to the raw match (with ~ expanded).
        let missing = try XCTUnwrap(TerminalLinkPath.openURL(for: "missing.txt", workingDirectory: root.path))
        XCTAssertTrue(missing.path.hasSuffix("/missing.txt"))
        XCTAssertNotEqual(missing.path, root.appendingPathComponent("missing.txt").path)
        XCTAssertEqual(
            TerminalLinkPath.openURL(for: "https://example.com/a", workingDirectory: root.path)?.absoluteString,
            "https://example.com/a"
        )
        XCTAssertEqual(
            TerminalLinkPath.expandedPath("~/x"),
            NSHomeDirectory() + "/x"
        )
    }

    @MainActor
    func testPaneLinkMetadataCopyAndPreview() {
        let config = GuiConfig()
        let theme = TerminalTheme.createDesign(light: false)
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }
        pane.hoveredLinkURL = "BUG-123"
        pane.hoveredLinkIsOSC8 = false
        pane.hoveredLinkIsPath = false
        pane.hoveredLinkAction = .copyURLToClipboard
        XCTAssertTrue(pane.shouldShowLinkPreview(config: config))
        XCTAssertEqual(pane.hoveredLinkURL, "BUG-123")
        XCTAssertEqual(pane.hoveredLinkAction, .copyURLToClipboard)
        var osc8Config = config
        osc8Config.linkPreviews = .osc8
        XCTAssertFalse(pane.shouldShowLinkPreview(config: osc8Config))
        pane.hoveredLinkIsOSC8 = true
        XCTAssertTrue(pane.shouldShowLinkPreview(config: osc8Config))
        pane.hoveredLinkIsPath = true
        pane.clearHoveredLink()
        XCTAssertNil(pane.hoveredLinkURL)
        XCTAssertFalse(pane.hoveredLinkIsPath)
        XCTAssertEqual(pane.hoveredLinkAction, .open)
    }

    @MainActor
    func testOSC7WithHostUpdatesSessionPwd() {
        let session = GhosttySession(cols: 20, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        session.feedVT("\u{1b}]7;file://example-host/private/tmp/gui-link-verify\u{07}")
        XCTAssertEqual(session.pwd, "/private/tmp/gui-link-verify")
    }

    func testPathMatchWithSpacesMapsEveryCell() throws {
        let line = "open /tmp/test folder/file.txt"
        let cells = line.map { String($0) }
        let path = "/tmp/test folder/file.txt"
        let start = line.distance(from: line.startIndex, to: line.range(of: path)!.lowerBound)
        let hoverCol = line.distance(from: line.startIndex, to: line.range(of: "folder")!.lowerBound)
        let match = try XCTUnwrap(TerminalLinkDetector.match(
            cells: cells, row: 3, hoverCol: hoverCol,
            mods: .superMod, rules: [], linkUrl: true
        ))
        XCTAssertEqual(match.text, path)
        XCTAssertEqual(match.kind, .path)
        let expected = Set((start..<(start + path.count)).map { 3 * 65536 + $0 })
        XCTAssertEqual(match.cells, expected)
    }

    @MainActor
    func testConfigReloadClearsStaleHoveredLink() {
        let theme = TerminalTheme.createDesign(light: false)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        var config = GuiConfig()
        config.applyText("link = regex:BUG-[0-9]+,action:copy_url_to_clipboard,highlight:hover")
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }
        let view = TerminalNSView(pane: pane, config: config, tokens: tokens)
        pane.hoveredLinkURL = "BUG-123"
        pane.hoveredLinkAction = .copyURLToClipboard
        pane.hoveredLinkIsPath = false

        var updated = config
        updated.applyText("link = regex:ISSUE-[0-9]+,action:open,highlight:always")
        XCTAssertNotEqual(config.linkRules, updated.linkRules)
        XCTAssertNotEqual(config, updated)
        view.updateState(pane: pane, config: updated, tokens: tokens, isFocused: false)
        XCTAssertNil(pane.hoveredLinkURL)
        XCTAssertEqual(pane.hoveredLinkAction, .open)
    }
}

// MARK: - Shell integration plans, scripts and features

final class ShellIntegrationFeatureTests: XCTestCase {
    private func features(all: Bool) -> ShellIntegrationFeatures {
        if all {
            return ShellIntegrationFeatures(
                cursor: true, cursorSteady: true, title: true,
                sudo: true, sshEnv: true, sshTerminfo: true, path: true
            )
        }
        return ShellIntegrationFeatures(
            cursor: false, cursorSteady: false, title: false,
            sudo: false, sshEnv: false, sshTerminfo: false, path: false
        )
    }

    func testGhosttyFeatureStringMatchesGhosttyOrder() {
        let all = ShellIntegrationFeatures(
            cursor: true, cursorSteady: false, title: true,
            sudo: true, sshEnv: true, sshTerminfo: true, path: true
        )
        XCTAssertEqual(all.ghosttyFeatureString, "cursor:blink,path,ssh-env,ssh-terminfo,sudo,title")
        let steady = ShellIntegrationFeatures(
            cursor: true, cursorSteady: true, title: false,
            sudo: false, sshEnv: false, sshTerminfo: false, path: false
        )
        XCTAssertEqual(steady.ghosttyFeatureString, "cursor:steady")
        XCTAssertEqual(features(all: false).ghosttyFeatureString, "")
    }

    func testPlanZshBashFishExecutableAndEnvironment() throws {
        let env = ["PATH": "/usr/bin:/bin", "XDG_DATA_DIRS": "/opt/share"]
        let bin = "/Applications/Gui.app/Contents/MacOS"
        let features = self.features(all: true)
        for shell in ["/bin/zsh", "/bin/bash", "/opt/homebrew/bin/fish"] {
            let plan = ShellIntegration.plan(
                executablePath: shell,
                arguments: [],
                mode: "detect",
                features: features,
                environment: env,
                binDir: bin
            )
            XCTAssertEqual(plan.environment["GHOSTTY_BIN_DIR"], bin, shell)
            XCTAssertEqual(plan.environment["PATH"], "/usr/bin:/bin:" + bin, shell)
            XCTAssertEqual(
                plan.environment["GHOSTTY_SHELL_FEATURES"],
                "cursor:steady,path,ssh-env,ssh-terminfo,sudo,title",
                shell
            )
            switch URL(fileURLWithPath: shell).lastPathComponent {
            case "zsh":
                XCTAssertEqual(plan.argv0, "-zsh")
                XCTAssertNotNil(plan.environment["ZDOTDIR"])
            case "bash":
                XCTAssertEqual(plan.arguments.first, "--rcfile")
            default:
                XCTAssertTrue(plan.arguments.first?.hasPrefix("--init-command=source '") == true)
            }
        }
        // Already-present bin dir is not appended twice.
        let duplicate = ShellIntegration.plan(
            executablePath: "/bin/zsh",
            arguments: [],
            mode: "detect",
            features: features,
            environment: ["PATH": "/usr/bin:" + bin],
            binDir: bin
        )
        XCTAssertNil(duplicate.environment["PATH"])
        XCTAssertEqual(duplicate.environment["GHOSTTY_BIN_DIR"], bin)
    }

    func testPlanElvishExposesXDGModule() throws {
        let plan = ShellIntegration.plan(
            executablePath: "/usr/local/bin/elvish",
            arguments: [],
            mode: "detect",
            features: ShellIntegrationFeatures(cursor: false, title: false, sudo: true, sshEnv: true, sshTerminfo: true, path: true),
            environment: ["XDG_DATA_DIRS": "/opt/share"],
            binDir: "/tmp/gui-bin"
        )
        let xdg = try XCTUnwrap(plan.environment["XDG_DATA_DIRS"])
        let root = try XCTUnwrap(plan.environment["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"])
        XCTAssertEqual(xdg, root + ":/opt/share")
        XCTAssertEqual(plan.environment["GHOSTTY_SHELL_FEATURES"], "path,ssh-env,ssh-terminfo,sudo")
        let module = root + "/elvish/lib/ghostty-integration.elv"
        let content = try String(contentsOfFile: module, encoding: .utf8)
        for needle in [
            "133;A;cl=line;aid=", "GHOSTTY_SHELL_FEATURES", "sudo-with-terminfo",
            "--preserve-env=TERMINFO", "GHOSTTY_BIN_DIR", "Gui", "+ssh",
            "--forward-env=false", "--terminfo=false", "XDG_DATA_DIRS",
        ] {
            XCTAssertTrue(content.contains(needle), "elvish module missing \(needle)")
        }
        // Explicit shell-integration mode selects the same shell.
        let forced = ShellIntegration.plan(
            executablePath: "/usr/local/bin/elvish",
            arguments: [],
            mode: "elvish",
            features: .defaults,
            environment: [:],
            binDir: "/tmp/gui-bin"
        )
        XCTAssertNotNil(forced.environment["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"])

        // Default XDG_DATA_DIRS when unset, and no duplicate when present.
        let defaults = ShellIntegration.plan(
            executablePath: "/usr/local/bin/elvish",
            arguments: [],
            mode: "detect",
            features: .defaults,
            environment: [:],
            binDir: nil
        )
        let root2 = try XCTUnwrap(defaults.environment["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"])
        XCTAssertEqual(defaults.environment["XDG_DATA_DIRS"], root2 + ":/usr/local/share:/usr/share")
        let again = ShellIntegration.plan(
            executablePath: "/usr/local/bin/elvish",
            arguments: [],
            mode: "detect",
            features: .defaults,
            environment: ["XDG_DATA_DIRS": root2 + ":/usr/local/share:/usr/share"],
            binDir: nil
        )
        XCTAssertEqual(again.environment["XDG_DATA_DIRS"], root2 + ":/usr/local/share:/usr/share")
    }

    func testPlanNushellExecuteAndUnsupportedArguments() throws {
        let features = ShellIntegrationFeatures(sudo: true, sshEnv: true, sshTerminfo: true, path: true)
        let plan = ShellIntegration.plan(
            executablePath: "/opt/homebrew/bin/nu",
            arguments: [],
            mode: "detect",
            features: features,
            environment: ["XDG_DATA_DIRS": "/opt/share", "PATH": "/usr/bin"],
            binDir: "/tmp/gui-bin"
        )
        XCTAssertEqual(plan.arguments, ["--execute", "use ghostty *"])
        let root = try XCTUnwrap(plan.environment["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"])
        XCTAssertEqual(plan.environment["XDG_DATA_DIRS"], root + ":/opt/share")
        XCTAssertEqual(plan.environment["GHOSTTY_BIN_DIR"], "/tmp/gui-bin")
        XCTAssertEqual(plan.environment["PATH"], "/usr/bin:/tmp/gui-bin")
        let module = try String(contentsOfFile: root + "/nushell/vendor/autoload/ghostty.nu", encoding: .utf8)
        for needle in ["export module ghostty", "GHOSTTY_SHELL_FEATURES", "Gui", "+ssh", "--preserve-env=TERMINFO", "GHOSTTY_SHELL_INTEGRATION_XDG_DIR"] {
            XCTAssertTrue(module.contains(needle), "nushell module missing \(needle)")
        }
        // Explicit nushell mode and nushell stem alias.
        let forced = ShellIntegration.plan(
            executablePath: "/opt/homebrew/bin/nu",
            arguments: [],
            mode: "nushell",
            features: features,
            environment: [:],
            binDir: "/tmp/gui-bin"
        )
        XCTAssertEqual(forced.arguments.first, "--execute")

        // Preserved user args after --execute.
        let withArgs = ShellIntegration.plan(
            executablePath: "/opt/homebrew/bin/nu",
            arguments: ["-i", "--config", "my.nu"],
            mode: "detect",
            features: features,
            environment: [:],
            binDir: "/tmp/gui-bin"
        )
        XCTAssertEqual(withArgs.arguments, ["--execute", "use ghostty *", "-i", "--config", "my.nu"])

        // Unsupported options abort injection but keep XDG env set.
        for bad in [["-c", "echo hi"], ["--command", "exit"], ["--lsp"], ["-ic", "x"]] {
            let plan = ShellIntegration.plan(
                executablePath: "/usr/bin/nu",
                arguments: bad,
                mode: "detect",
                features: features,
                environment: ["XDG_DATA_DIRS": "/opt/share"],
                binDir: "/tmp/gui-bin"
            )
            XCTAssertEqual(plan.arguments, bad)
            XCTAssertNotNil(plan.environment["XDG_DATA_DIRS"])
            XCTAssertNotNil(plan.environment["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"])
        }
    }

    func testScriptsContainFeaturesAndPassSyntaxChecks() throws {
        let features = self.features(all: true)
        let bin = "/Applications/Gui.app/Contents/MacOS"

        let bashPlan = ShellIntegration.plan(
            executablePath: "/bin/bash", arguments: [], mode: "detect",
            features: features, environment: [:], binDir: bin
        )
        let bashRc = try XCTUnwrap(bashPlan.arguments.dropFirst().first)
        let bashScript = try String(contentsOfFile: bashRc, encoding: .utf8)
        for marker in [
            "133;A;cl=line", "133;B", "133;C", "133;D", "]7;file://", "[6 q",
            "GHOSTTY_BIN_DIR", "sudo()", "--preserve-env=TERMINFO", "--edit",
            "+ssh", "--forward-env=false", "--terminfo=false", "GHOSTTY_BIN_DIR/Gui",
        ] {
            XCTAssertTrue(bashScript.contains(marker), "bash script missing \(marker)")
        }
        XCTAssertTrue(bashScript.contains("${PWD//[%]/%25}"), "bash script must not corrupt OSC 7 paths")
        XCTAssertEqual(runCheck("/bin/bash", ["-n", bashRc]), 0, "bash -n failed")

        let zshPlan = ShellIntegration.plan(
            executablePath: "/bin/zsh", arguments: [], mode: "detect",
            features: features, environment: [:], binDir: bin
        )
        let zdotdir = try XCTUnwrap(zshPlan.environment["ZDOTDIR"])
        let zshScript = try String(contentsOfFile: zdotdir + "/integration.zsh", encoding: .utf8)
        for marker in [
            "133;A;cl=line", "133;B", "133;C", "133;D", "]7;file://", "[6 q",
            "GHOSTTY_BIN_DIR", "function sudo()", "--preserve-env=TERMINFO",
            "+ssh", "--forward-env=false", "--terminfo=false", "GHOSTTY_BIN_DIR/Gui",
        ] {
            XCTAssertTrue(zshScript.contains(marker), "zsh script missing \(marker)")
        }
        XCTAssertTrue(zshScript.contains("${PWD//[%]/%25}"), "zsh script must not corrupt OSC 7 paths")
        XCTAssertEqual(runCheck("/bin/zsh", ["-n", zdotdir + "/integration.zsh"]), 0, "zsh -n failed")

        // Fish script content is asserted even when fish is not installed;
        // its syntax check runs whenever the binary is available.
        let fishPlan = ShellIntegration.plan(
            executablePath: "/opt/homebrew/bin/fish", arguments: [], mode: "detect",
            features: features, environment: [:], binDir: bin
        )
        let fishArg = try XCTUnwrap(fishPlan.arguments.first)
        let fishQuoteStart = try XCTUnwrap(fishArg.firstIndex(of: "'"))
        let fishQuoteEnd = try XCTUnwrap(fishArg.lastIndex(of: "'"))
        let fishScriptPath = String(fishArg[fishArg.index(after: fishQuoteStart)..<fishQuoteEnd])
        let fishScript = try String(contentsOfFile: fishScriptPath, encoding: .utf8)
        for marker in [
            "133;A;cl=line", "133;B", "133;C", "133;D", "]7;file://", "[6 q",
            "GHOSTTY_BIN_DIR", "--preserve-env=TERMINFO", "+ssh",
            "--forward-env=false", "--terminfo=false", "GHOSTTY_BIN_DIR/Gui",
        ] {
            XCTAssertTrue(fishScript.contains(marker), "fish script missing \(marker)")
        }
        for fishPath in ["/opt/homebrew/bin/fish", "/usr/local/bin/fish"] where FileManager.default.isExecutableFile(atPath: fishPath) {
            XCTAssertEqual(runCheck(fishPath, ["-n", fishScriptPath]), 0, "fish -n failed")
            break
        }
    }

    private func runCheck(_ path: String, _ args: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        process.standardError = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { return -1 }
        process.waitUntilExit()
        return process.terminationStatus
    }

    private func waitUntil(_ timeout: TimeInterval, _ check: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if check() { return true }
            usleep(20_000)
        }
        return check()
    }

    private final class DataBox: @unchecked Sendable {
        private let lock = NSLock()
        private var data = Data()
        func append(_ value: Data) {
            lock.lock(); data.append(value); lock.unlock()
        }
        var string: String {
            lock.lock(); defer { lock.unlock() }
            return String(decoding: data, as: UTF8.self)
        }
    }

    func testRealPtyZshAndBashEmitClLineAndRunWrappers() throws {
        for shell in ["/bin/zsh", "/bin/bash"] {
            let root = FileManager.default.temporaryDirectory
                .appendingPathComponent("gui-pty-shell-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: root) }
            let home = root.appendingPathComponent("home")
            let fakeBin = root.appendingPathComponent("fakebin")
            let guiBin = root.appendingPathComponent("guibin")
            let terminfo = root.appendingPathComponent("terminfo")
            for dir in [home, fakeBin, guiBin, terminfo] {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            let log = root.appendingPathComponent("log.txt")
            let fakeSudo = fakeBin.appendingPathComponent("sudo")
            try """
            #!/bin/sh
            printf 'SUDO:%s|TERMINFO=%s\\n' "$*" "${TERMINFO:-}" >> "$GUI_TEST_LOG"
            """.write(to: fakeSudo, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fakeSudo.path)
            let fakeGui = guiBin.appendingPathComponent("Gui")
            try """
            #!/bin/sh
            printf 'GUI:%s|TERM=%s\\n' "$*" "${TERM:-}" >> "$GUI_TEST_LOG"
            """.write(to: fakeGui, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fakeGui.path)

            let pty = PosixPty()
            let output = DataBox()
            pty.onOutput = { output.append($0) }
            let features = ShellIntegrationFeatures(
                cursor: true, cursorSteady: true, title: true,
                sudo: true, sshEnv: true, sshTerminfo: true, path: true
            )
            let basePath = fakeBin.path + ":/usr/bin:/bin:/usr/sbin:/sbin"
            let started = pty.start(
                command: shell,
                workingDirectory: root.path,
                cols: 120,
                rows: 16,
                shellIntegration: "detect",
                shellIntegrationFeatures: features,
                term: "xterm-256color",
                environment: [
                    "HOME": home.path,
                    "PATH": basePath,
                    "GUI_TEST_LOG": log.path,
                ],
                binDirectory: guiBin.path,
                terminfoDirectory: terminfo.path
            )
            XCTAssertTrue(started, shell)
            defer { pty.close() }
            XCTAssertTrue(
                waitUntil(8.0) { output.string.contains("133;A;cl=line") },
                "\(shell) did not emit 133;A;cl=line: \(output.string.suffix(400))"
            )
            XCTAssertTrue(output.string.contains("]7;file://"), "\(shell) missing OSC 7")
            XCTAssertFalse(output.string.contains("%25\u{07}"), "\(shell) OSC 7 path was corrupted: \(output.string.prefix(300))")
            // System profile path_helper prepends system paths; put the
            // fake sudo/ssh bin dir first before exercising the wrappers.
            pty.write(Data("export PATH=\"\(fakeBin.path):$PATH\"\n".utf8))
            pty.write(Data("printf 'PATHCHECK=%s\\n' \"$PATH\"\n".utf8))
            pty.write(Data("sudo echo hi\n".utf8))
            pty.write(Data("sudo -e file.txt\n".utf8))
            pty.write(Data("sudo --edit file.txt\n".utf8))
            pty.write(Data("ssh example.com\n".utf8))
            _ = waitUntil(8.0) {
                output.string.contains("PATHCHECK=")
                    && FileManager.default.fileExists(atPath: log.path)
                    && ((try? String(contentsOf: log, encoding: .utf8))?.contains("GUI:") == true)
            }
            pty.write(Data("exit\n".utf8))
            let screen = output.string
            let logText = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
            let pathLine: String = {
                guard let range = screen.range(of: "PATHCHECK=", options: .backwards) else { return "" }
                let rest = screen[range.upperBound...]
                return String(rest.prefix { !$0.isNewline })
            }()
            let pathParts = pathLine.split(separator: ":").map(String.init)
            XCTAssertTrue(pathParts.contains(guiBin.path), "\(shell) PATH missing gui bin: \(pathLine)")
            XCTAssertTrue(pathParts.contains(fakeBin.path), "\(shell) PATH missing fakebin: \(pathLine)")
            XCTAssertTrue(logText.contains("SUDO:--preserve-env=TERMINFO echo hi|TERMINFO=\(terminfo.path)"), "\(shell): \(logText)")
            XCTAssertTrue(logText.contains("SUDO:-e file.txt|"), "\(shell): \(logText)")
            XCTAssertTrue(logText.contains("SUDO:--edit file.txt|"), "\(shell): \(logText)")
            XCTAssertFalse(logText.contains("--preserve-env=TERMINFO -e"), "\(shell): \(logText)")
            XCTAssertFalse(logText.contains("--preserve-env=TERMINFO --edit"), "\(shell): \(logText)")
            XCTAssertTrue(logText.contains("GUI:+ssh -- example.com|"), "\(shell): \(logText)")
        }
    }

    func testTerminfoResourceDiscoveryAndEnvironmentResolution() {
        let defaultDir = ShellIntegration.defaultTerminfoDirectory()
        // In the package checkout the shared asset directory is found.
        if let defaultDir {
            XCTAssertTrue(FileManager.default.fileExists(atPath: defaultDir + "/78/xterm-ghostty"))
        }

        let resolved = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-ghostty",
            shellIntegration: "detect",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/zsh",
            shellArguments: [],
            userEnvironment: [:],
            binDirectory: "/tmp/gui-bin",
            terminfoDirectory: "/tmp/gui-terminfo"
        )
        XCTAssertEqual(resolved.environment["TERM"], "xterm-ghostty")
        XCTAssertEqual(resolved.environment["TERMINFO"], "/tmp/gui-terminfo")
        XCTAssertEqual(resolved.environment["GHOSTTY_BIN_DIR"], "/tmp/gui-bin")
        XCTAssertEqual(resolved.environment["PATH"], "/usr/bin:/tmp/gui-bin")
        XCTAssertEqual(resolved.environment["GHOSTTY_SHELL_FEATURES"], "path,title")

        // Without bundled terminfo, xterm-ghostty falls back to xterm-256color.
        let missingTerminfo = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-ghostty",
            shellIntegration: "none",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/zsh",
            shellArguments: [],
            userEnvironment: [:],
            binDirectory: "/tmp/gui-bin",
            terminfoDirectory: nil
        )
        // defaultTerminfoDirectory may exist in the checkout; only assert
        // consistency: if no dir was found, TERM fell back.
        if missingTerminfo.environment["TERMINFO"] == nil {
            XCTAssertEqual(missingTerminfo.environment["TERM"], "xterm-256color")
        }

        // Default xterm-256color keeps working with TERMINFO pointing at the
        // bundled database (verified with real infocmp when available).
        let standard = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-256color",
            shellIntegration: "detect",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/zsh",
            shellArguments: [],
            userEnvironment: [:],
            binDirectory: "/tmp/gui-bin",
            terminfoDirectory: defaultDir
        )
        XCTAssertEqual(standard.environment["TERM"], "xterm-256color")
        if let dir = defaultDir {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/infocmp")
            process.arguments = ["xterm-256color"]
            var env = ProcessInfo.processInfo.environment
            env["TERMINFO"] = dir
            process.environment = env
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                process.waitUntilExit()
                XCTAssertEqual(process.terminationStatus, 0, "TERMINFO broke xterm-256color lookup")
            } catch {
                XCTFail("infocmp failed to run: \(error)")
            }
        }
    }
}

// MARK: - SSH wrapper

final class SSHWrapperTests: XCTestCase {
    func testArgumentsParsing() throws {
        let simple = try SSHWrapper.parseArguments(["--terminfo=false", "user@example.com"]).get()
        XCTAssertFalse(simple.terminfo)
        XCTAssertTrue(simple.forwardEnv)
        XCTAssertEqual(simple.sshArgs, ["user@example.com"])

        let shortFlags = try SSHWrapper.parseArguments(["-p", "2222", "user@example.com"]).get()
        XCTAssertEqual(shortFlags.sshArgs, ["-p", "2222", "user@example.com"])

        let explicit = try SSHWrapper.parseArguments(["--verbose", "--", "--rare", "host"]).get()
        XCTAssertTrue(explicit.verbose)
        XCTAssertEqual(explicit.sshArgs, ["--rare", "host"])

        let flags = try SSHWrapper.parseArguments([
            "--forward-env=false", "--cache=no", "--ssh=/bin/echo", "--no-terminfo", "--verbose",
        ]).get()
        XCTAssertFalse(flags.forwardEnv)
        XCTAssertFalse(flags.cache)
        XCTAssertFalse(flags.terminfo)
        XCTAssertTrue(flags.verbose)
        XCTAssertEqual(flags.ssh, "/bin/echo")

        let sshSpace = try SSHWrapper.parseArguments(["--ssh", "/bin/echo", "host"]).get()
        XCTAssertEqual(sshSpace.ssh, "/bin/echo")
        XCTAssertEqual(sshSpace.sshArgs, ["host"])

        guard case .failure(.unknownFlag(let name)) = SSHWrapper.parseArguments(["--nope", "host"]) else {
            return XCTFail("expected unknown flag")
        }
        XCTAssertEqual(name, "--nope")
        guard case .failure(.invalidValue) = SSHWrapper.parseArguments(["--terminfo=maybe", "host"]) else {
            return XCTFail("expected invalid value")
        }
        guard case .failure(.help) = SSHWrapper.parseArguments(["--help"]) else {
            return XCTFail("expected help")
        }
    }

    func testConnectionArgsParseMatchesGhostty() {
        struct Case {
            let args: [String]
            let len: Int
            var command = false
            var session = true
            var optionsEnd: Int? = nil
        }
        let cases: [Case] = [
            Case(args: [], len: 0),
            Case(args: ["host"], len: 1),
            Case(args: ["host", "ls", "-la"], len: 1, command: true),
            Case(args: ["-p", "2222", "host", "vim"], len: 3, command: true),
            Case(args: ["host", "-p", "2222", "vim"], len: 3, command: true),
            Case(args: ["host", "-t", "vim", "-p", "2222"], len: 2, command: true),
            Case(args: ["-vp2222", "host", "ls"], len: 2, command: true),
            Case(args: ["-vp", "2222", "host", "ls"], len: 3, command: true),
            Case(args: ["-o", "User=bob", "host", "ls"], len: 3, command: true),
            Case(args: ["--", "host", "-p", "2222"], len: 2, command: true, optionsEnd: 0),
            Case(args: ["--", "host"], len: 2, optionsEnd: 0),
            Case(args: ["-p", "2222", "--", "host"], len: 4, optionsEnd: 2),
            Case(args: ["host", "--", "-p", "2222"], len: 1, command: true),
            Case(args: ["host", "--"], len: 1),
            Case(args: ["host", ""], len: 1),
            Case(args: ["host", "", ""], len: 1, command: true),
            Case(args: ["host", "--", ""], len: 1),
            Case(args: ["--"], len: 1, optionsEnd: 0),
            Case(args: ["-p"], len: 1),
            Case(args: ["-G", "host"], len: 2, session: false),
            Case(args: ["-O", "check", "host"], len: 3, session: false),
            Case(args: ["-V"], len: 1, session: false),
            Case(args: ["host", "ls", "-G"], len: 1, command: true),
            Case(args: ["-lG", "host"], len: 2),
        ]
        for testCase in cases {
            let got = SSHConnectionArgs.parse(testCase.args)
            XCTAssertEqual(got.args.count, testCase.len, "\(testCase.args)")
            XCTAssertEqual(got.command, testCase.command, "\(testCase.args)")
            XCTAssertEqual(got.session, testCase.session, "\(testCase.args)")
            XCTAssertEqual(got.optionsEnd, testCase.optionsEnd, "\(testCase.args)")
        }
    }

    func testConfigurationParseAndOpensTerminal() {
        let stdout = """
        user alice
        hostname example.com
        requesttty force
        sessiontype none
        stdinnull yes
        forkafterauthentication yes
        remotecommand tmux new -A
        """
        let config = SSHConfiguration.parse(stdout)
        XCTAssertEqual(config?.requestTTY, "force")
        XCTAssertEqual(config?.sessionType, "none")
        XCTAssertEqual(config?.stdinNull, true)
        XCTAssertEqual(config?.forkAfterAuthentication, true)
        XCTAssertEqual(config?.remoteCommand, true)

        XCTAssertEqual(SSHConfiguration.parse("user alice\nhostname example.com\nport 22\n")?.destination, "alice@example.com")
        XCTAssertEqual(SSHConfiguration.parse("user alice\nhostname example.com\nport 2222\n")?.destination, "alice@example.com:2222")
        XCTAssertEqual(SSHConfiguration.parse("user alice\nhostname ::1\nport 2222\n")?.destination, "alice@[::1]:2222")
        XCTAssertEqual(SSHConfiguration.parse("hostname example.com\nport 22\nuser alice\n")?.destination, "alice@example.com")
        XCTAssertNil(SSHConfiguration.parse("hostname example.com\nport 22\n"))
        XCTAssertNil(SSHConfiguration.parse("user alice\nport 22\n"))
        XCTAssertNil(SSHConfiguration.parse(""))

        let opens: [(SSHConfiguration, Bool, Bool, Bool)] = [
            (SSHConfiguration(), false, true, true),
            (SSHConfiguration(), true, true, false),
            (SSHConfiguration(), false, false, false),
            ({ var c = SSHConfiguration(); c.requestTTY = "true"; return c }(), true, true, true),
            ({ var c = SSHConfiguration(); c.requestTTY = "true"; return c }(), false, false, false),
            ({ var c = SSHConfiguration(); c.requestTTY = "force"; return c }(), false, false, true),
            ({ var c = SSHConfiguration(); c.requestTTY = "false"; return c }(), false, true, false),
            ({ var c = SSHConfiguration(); c.sessionType = "none"; return c }(), false, true, false),
            ({ var c = SSHConfiguration(); c.sessionType = "subsystem"; return c }(), false, true, false),
            ({ var c = SSHConfiguration(); c.forkAfterAuthentication = true; return c }(), false, true, false),
            ({ var c = SSHConfiguration(); c.remoteCommand = true; return c }(), false, true, false),
            ({ var c = SSHConfiguration(); c.remoteCommand = true; c.requestTTY = "true"; return c }(), false, true, true),
        ]
        for (config, command, stdinTTY, expected) in opens {
            XCTAssertEqual(config.opensTerminal(command: command, stdinTTY: stdinTTY), expected)
        }
    }

    private struct Recorder {
        var captureCalls: [(executable: String, args: [String], stdin: Data?)] = []
        var execCalls: [(executable: String, args: [String], env: [String: String]?)] = []
    }

    private func makeConfigOutput() -> Data {
        Data("""
        user alice
        hostname example.com
        port 22
        requesttty auto
        sessiontype default
        stdinnull no
        forkafterauthentication no
        """.utf8)
    }

    func testWrapperForwardsEnvInstallsTerminfoAndCaches() throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-ssh-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        let cache = temp.appendingPathComponent("ssh_cache").path
        let env = ["PATH": "/usr/bin:/bin", "HOME": temp.path]

        func runWrapper(exit: Int32 = 0, arguments: [String] = ["host"], cachePath: String? = cache, cacheEnabled: Bool? = nil) -> (code: Int32, recorder: Recorder, stderr: String) {
            var recorder = Recorder()
            var errors = ""
            let data = Data("FAKE-TERMINFO-DATA".utf8)
            let capture: SSHCaptureRunner = { executable, args, _, stdin in
                recorder.captureCalls.append((executable, args, stdin))
                if args.first == "-G" {
                    return SSHProcessResult(status: 0, stdout: self.makeConfigOutput())
                }
                return SSHProcessResult(status: 0)
            }
            let exec: SSHExecRunner = { executable, args, environment in
                recorder.execCalls.append((executable, args, environment))
                return exit
            }
            let code = SSHWrapper.run(
                arguments: arguments,
                environment: env,
                cachePath: cachePath,
                terminfoData: data,
                terminfoVersion: "v1",
                stdinIsTTY: true,
                stderr: { errors += $0 },
                captureRunner: capture,
                execRunner: exec
            )
            return (code, recorder, errors)
        }

        let first = runWrapper(exit: 7)
        XCTAssertEqual(first.code, 7)
        XCTAssertEqual(first.recorder.captureCalls.count, 2)
        let install = first.recorder.captureCalls[1]
        XCTAssertTrue(install.args.contains("ControlMaster=yes"))
        XCTAssertTrue(install.args.contains("ControlPersist=no"))
        XCTAssertTrue(install.args.contains("ClearAllForwardings=yes"))
        XCTAssertTrue(install.args.contains("-T"))
        XCTAssertTrue(install.args.contains { $0.contains("ControlPath=") })
        XCTAssertTrue(install.args.last?.contains("tic -x -o ~/.terminfo -") == true)
        XCTAssertEqual(install.stdin, Data("FAKE-TERMINFO-DATA".utf8))
        XCTAssertEqual(first.recorder.execCalls.count, 1)
        let execCall = first.recorder.execCalls[0]
        XCTAssertEqual(execCall.args, [
            "-o", "SendEnv=COLORTERM",
            "-o", "SendEnv=TERM_PROGRAM",
            "-o", "SendEnv=TERM_PROGRAM_VERSION",
            "host",
        ])
        XCTAssertEqual(execCall.env?["TERM"], "xterm-ghostty")
        XCTAssertTrue(first.stderr.contains("Setting up xterm-ghostty terminfo on alice@example.com..."))
        // Non-zero exit must not cache the install.
        XCTAssertFalse(FileManager.default.fileExists(atPath: cache))
        XCTAssertEqual(execCall.executable.hasSuffix("/ssh"), true)

        // Success writes the cache; the next run skips the install.
        let second = runWrapper(exit: 0)
        XCTAssertEqual(second.code, 0)
        XCTAssertEqual(second.recorder.captureCalls.count, 2)
        let cacheText = try String(contentsOfFile: cache, encoding: .utf8)
        XCTAssertTrue(cacheText.contains("alice@example.com|"), cacheText)
        XCTAssertTrue(cacheText.contains("|v1"), cacheText)

        let third = runWrapper(exit: 0)
        XCTAssertEqual(third.code, 0)
        XCTAssertEqual(third.recorder.captureCalls.count, 1, "cached host must skip install")
        XCTAssertEqual(third.recorder.captureCalls[0].args.first, "-G")
        XCTAssertEqual(third.recorder.execCalls[0].env?["TERM"], "xterm-ghostty")

        // --cache=false forces install even when cached and never writes.
        let noCache = runWrapper(exit: 0, arguments: ["--cache=false", "host"], cachePath: cache)
        XCTAssertEqual(noCache.recorder.captureCalls.count, 2, "--cache=false must install every time")
        XCTAssertEqual(noCache.recorder.execCalls[0].env?["TERM"], "xterm-ghostty")
    }

    func testWrapperInstallFailureSkipsNonInteractiveAndDisabledFeatures() throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-ssh-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        let env = ["PATH": "/usr/bin:/bin", "HOME": temp.path, "TERM": "xterm-ghostty"]
        let data = Data("TERMINFO".utf8)

        func run(
            arguments: [String],
            stdinIsTTY: Bool = true,
            installStatus: Int32 = 0,
            exit: Int32 = 0
        ) -> (code: Int32, recorder: Recorder, stderr: String) {
            let uniqueCache = temp.appendingPathComponent("cache-\(UUID().uuidString)").path
            var recorder = Recorder()
            var errors = ""
            let capture: SSHCaptureRunner = { executable, args, _, stdin in
                recorder.captureCalls.append((executable, args, stdin))
                if args.first == "-G" {
                    if args.contains("-N") || args.contains("-T") {
                        var output = String(decoding: self.makeConfigOutput(), as: UTF8.self)
                        output = output.replacingOccurrences(of: "requesttty auto", with: "requesttty false")
                        return SSHProcessResult(status: 0, stdout: Data(output.utf8))
                    }
                    return SSHProcessResult(status: 0, stdout: self.makeConfigOutput())
                }
                return SSHProcessResult(status: installStatus)
            }
            let exec: SSHExecRunner = { executable, args, environment in
                recorder.execCalls.append((executable, args, environment))
                return exit
            }
            let code = SSHWrapper.run(
                arguments: arguments,
                environment: env,
                cachePath: uniqueCache,
                terminfoData: data,
                terminfoVersion: "v1",
                stdinIsTTY: stdinIsTTY,
                stderr: { errors += $0 },
                captureRunner: capture,
                execRunner: exec
            )
            return (code, recorder, errors)
        }

        // Install failure warns and falls back to xterm-256color, continuing.
        let failed = run(arguments: ["host"], installStatus: 1, exit: 42)
        XCTAssertEqual(failed.code, 42)
        XCTAssertTrue(failed.stderr.contains("Warning: failed to install terminfo"), failed.stderr)
        XCTAssertEqual(failed.recorder.execCalls[0].env?["TERM"], "xterm-256color")

        // Remote command (no -t) skips install and uses fallback TERM.
        let command = run(arguments: ["host", "ls"])
        XCTAssertEqual(command.recorder.captureCalls.count, 1)
        XCTAssertEqual(command.recorder.execCalls[0].env?["TERM"], "xterm-256color")
        XCTAssertEqual(command.recorder.execCalls[0].args.last, "ls")

        // -N has requesttty=false from ssh -G; install is skipped.
        let noSession = run(arguments: ["-N", "host"])
        XCTAssertEqual(noSession.recorder.captureCalls.count, 1)
        XCTAssertEqual(noSession.recorder.captureCalls[0].args.first, "-G")
        XCTAssertEqual(noSession.recorder.execCalls[0].env?["TERM"], "xterm-256color")

        // Non-tty stdin with auto RequestTTY skips install.
        let nonTTY = run(arguments: ["host"], stdinIsTTY: false)
        XCTAssertEqual(nonTTY.recorder.captureCalls.count, 1)
        XCTAssertEqual(nonTTY.recorder.execCalls[0].env?["TERM"], "xterm-256color")

        // --forward-env=false drops SendEnv but keeps TERM behavior.
        let noForward = run(arguments: ["--forward-env=false", "host"])
        XCTAssertFalse(noForward.recorder.execCalls[0].args.contains("SendEnv=COLORTERM"))
        XCTAssertEqual(noForward.recorder.execCalls[0].env?["TERM"], "xterm-ghostty")

        // --terminfo=false skips install and falls back to xterm-256color.
        let noTerminfo = run(arguments: ["--terminfo=false", "host"])
        XCTAssertEqual(noTerminfo.recorder.captureCalls.count, 0)
        XCTAssertEqual(noTerminfo.recorder.execCalls[0].args.first, "-o")
        XCTAssertEqual(noTerminfo.recorder.execCalls[0].args[1], "SendEnv=COLORTERM")
        XCTAssertEqual(noTerminfo.recorder.execCalls[0].env?["TERM"], "xterm-256color")

        // Both disabled: no SendEnv and TERM left untouched.
        let bothOff = run(arguments: ["--forward-env=false", "--terminfo=false", "host"])
        XCTAssertEqual(bothOff.recorder.execCalls[0].args, ["host"])
        XCTAssertEqual(bothOff.recorder.execCalls[0].env?["TERM"], "xterm-ghostty")

        // --ssh=<path> selects the binary.
        let custom = run(arguments: ["--ssh=/bin/echo", "--terminfo=false", "host"])
        XCTAssertEqual(custom.recorder.execCalls[0].executable, "/bin/echo")

        // Argument errors exit 2 with usage.
        var errors = ""
        let invalid = SSHWrapper.run(
            arguments: ["--bogus", "host"],
            environment: env,
            stderr: { errors += $0 },
            captureRunner: { _, _, _, _ in SSHProcessResult(status: 0) },
            execRunner: { _, _, _ in 0 }
        )
        XCTAssertEqual(invalid, 2)
        XCTAssertTrue(errors.contains("unknown flag"))
        XCTAssertTrue(errors.contains("Usage: Gui +ssh"))
        errors = ""
        let empty = SSHWrapper.run(
            arguments: [],
            environment: env,
            stderr: { errors += $0 },
            captureRunner: { _, _, _, _ in SSHProcessResult(status: 0) },
            execRunner: { _, _, _ in 0 }
        )
        XCTAssertEqual(empty, 2)
        XCTAssertTrue(errors.contains("no ssh arguments"))
    }

    func testDiskCacheAndCacheCLI() throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-cache-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        let path = temp.appendingPathComponent("ssh_cache").path

        for valid in ["example.com", "user@example.com", "user@example.com:2222", "user@[::1]:2222", "[2001:db8::1]:22", "::1"] {
            XCTAssertTrue(SSHDiskCache.isValidCacheKey(valid), valid)
        }
        for invalid in ["", ".example.com", "@example.com", "user@", "user@@example", "user@example.com:", "user@example.com:0", "user@example.com:022", "user@example.com:65536", "user@[::1]"] {
            XCTAssertFalse(SSHDiskCache.isValidCacheKey(invalid), invalid)
        }

        try SSHDiskCache.add(path: path, key: "alice@example.com", version: "v1", timestamp: 100)
        XCTAssertTrue(try SSHDiskCache.contains(path: path, key: "alice@example.com", version: "v1"))
        XCTAssertFalse(try SSHDiskCache.contains(path: path, key: "alice@example.com", version: "v2"))
        try SSHDiskCache.add(path: path, key: "bob@example.com:2222", version: "v1", timestamp: 200)
        let attrs = try FileManager.default.attributesOfItem(atPath: path)
        XCTAssertEqual((attrs[.posixPermissions] as? NSNumber)?.intValue, 0o600)

        let env = ["HOME": temp.path]
        var out = ""
        var err = ""
        XCTAssertEqual(SSHCacheCLI.run(arguments: [], environment: env, cachePath: path, stdout: { out += $0 }, stderr: { err += $0 }), 0)
        XCTAssertTrue(out.contains("alice@example.com"))
        XCTAssertTrue(out.contains("bob@example.com:2222"))

        out = ""; err = ""
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["example.com"], environment: env, cachePath: path, stdout: { out += $0 }, stderr: { err += $0 }), 0)
        XCTAssertTrue(out.contains("alice@example.com"))
        XCTAssertTrue(out.contains("bob@example.com:2222"))
        out = ""; err = ""
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["example.com:2222"], environment: env, cachePath: path, stdout: { out += $0 }, stderr: { err += $0 }), 0)
        XCTAssertFalse(out.contains("alice@example.com"))
        XCTAssertTrue(out.contains("bob@example.com:2222"))
        out = ""; err = ""
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["nobody@example.com"], environment: env, cachePath: path, stdout: { out += $0 }, stderr: { err += $0 }), 1)

        XCTAssertEqual(SSHCacheCLI.run(arguments: ["--remove=alice@example.com"], environment: env, cachePath: path, stdout: { _ in }, stderr: { _ in }), 0)
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["--remove=alice@example.com"], environment: env, cachePath: path, stdout: { _ in }, stderr: { _ in }), 1)
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["--add=bad host!"], environment: env, cachePath: path, stdout: { _ in }, stderr: { _ in }), 2)
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["--add=a@example.com", "--clear"], environment: env, cachePath: path, stdout: { _ in }, stderr: { _ in }), 2)
        out = ""; err = ""
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["--prune=1s"], environment: env, cachePath: path, stdout: { out += $0 }, stderr: { err += $0 }), 0)
        XCTAssertTrue(out.contains("Pruned cache entries:"))
        XCTAssertEqual(SSHCacheCLI.run(arguments: ["--clear"], environment: env, cachePath: path, stdout: { _ in }, stderr: { _ in }), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: path))
    }

    func testWrapperWithRealFakeSSHScript() throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-fake-ssh-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        let binDir = temp.appendingPathComponent("bin")
        try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
        let log = temp.appendingPathComponent("log.txt")
        let ticIn = temp.appendingPathComponent("tic.in")
        let ssh = binDir.appendingPathComponent("ssh")
        try """
        #!/bin/sh
        if [ "$1" = "-G" ]; then
          echo "user alice"
          echo "hostname example.com"
          echo "port 22"
          echo "requesttty auto"
          echo "sessiontype default"
          echo "stdinnull no"
          echo "forkafterauthentication no"
          exit 0
        fi
        if [ "$1" = "-o" ] && [ "$2" = "ControlMaster=yes" ]; then
          cat > "$GUI_FAKE_TIC_IN"
          echo "INSTALL:$*" >> "$GUI_TEST_LOG"
          exit 0
        fi
        echo "FINAL:$*" >> "$GUI_TEST_LOG"
        echo "TERM:$TERM" >> "$GUI_TEST_LOG"
        exit 0
        """.write(to: ssh, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: ssh.path)
        let env = [
            "PATH": binDir.path + ":/usr/bin:/bin",
            "HOME": temp.path,
            "GUI_TEST_LOG": log.path,
            "GUI_FAKE_TIC_IN": ticIn.path,
            "TMPDIR": temp.path + "/",
        ]
        let cache = temp.appendingPathComponent("cache").path
        var err = ""
        let code = SSHWrapper.run(
            arguments: ["host"],
            environment: env,
            cachePath: cache,
            terminfoData: Data("TERMINFO-BYTES".utf8),
            terminfoVersion: "v1",
            stdinIsTTY: true,
            stderr: { err += $0 },
            captureRunner: SSHWrapper.defaultCaptureRunner,
            execRunner: SSHWrapper.defaultExecRunner
        )
        XCTAssertEqual(code, 0, err)
        let logText = try String(contentsOf: log, encoding: .utf8)
        XCTAssertTrue(logText.contains("FINAL:-o SendEnv=COLORTERM -o SendEnv=TERM_PROGRAM -o SendEnv=TERM_PROGRAM_VERSION host"), logText)
        XCTAssertTrue(logText.contains("TERM:xterm-ghostty"), logText)
        XCTAssertEqual(try String(contentsOf: ticIn, encoding: .utf8), "TERMINFO-BYTES")
        XCTAssertTrue(try SSHDiskCache.contains(path: cache, key: "alice@example.com", version: "v1"))

        // Second run must not invoke the install again.
        let second = SSHWrapper.run(
            arguments: ["host"],
            environment: env,
            cachePath: cache,
            terminfoData: Data("TERMINFO-BYTES".utf8),
            terminfoVersion: "v1",
            stdinIsTTY: true,
            stderr: { _ in },
            captureRunner: SSHWrapper.defaultCaptureRunner,
            execRunner: SSHWrapper.defaultExecRunner
        )
        XCTAssertEqual(second, 0)
        let logText2 = try String(contentsOf: log, encoding: .utf8)
        XCTAssertEqual(logText2.components(separatedBy: "INSTALL:").count, 2, logText2)
    }
}

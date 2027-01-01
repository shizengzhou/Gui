import AppKit
import UniformTypeIdentifiers
import Foundation
import GuiCoreFFI
import Metal
import XCTest
@testable import Gui

private final class PTYOutputCollector {
    private let lock = NSLock()
    private var storage = Data()

    func append(_ data: Data) {
        lock.lock()
        storage.append(data)
        lock.unlock()
    }

    var data: Data {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    var text: String {
        String(decoding: data, as: UTF8.self)
    }

    func clear() {
        lock.lock()
        storage.removeAll()
        lock.unlock()
    }
}

private final class LockedBox<Value> {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func get() -> Value {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ newValue: Value) {
        lock.lock()
        value = newValue
        lock.unlock()
    }
}

private func makeSession(
    cols: UInt16 = 40,
    rows: UInt16 = 10,
    theme: TerminalTheme = .createDesign(light: false)
) -> GhosttySession {
    GhosttySession(cols: cols, rows: rows, theme: theme)
}

private func waitUntil(
    timeout: TimeInterval = 3.0,
    _ condition: () -> Bool
) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if condition() { return true }
        Thread.sleep(forTimeInterval: 0.005)
    }
    return condition()
}

final class TerminalConfigOptionTests: XCTestCase {
    func testNewTerminalOptionsDefaultsMatchGhostty() {
        let config = GuiConfig()
        XCTAssertEqual(config.scrollbackLimit, 50_000_000)
        XCTAssertNil(config.scrollbackLimitLines)
        XCTAssertTrue(config.scrollbackCompression)
        XCTAssertEqual(config.graphemeWidthMethod, .unicode)
        XCTAssertEqual(config.clipboardRead, .ask)
        XCTAssertEqual(config.term, "xterm-256color")
        XCTAssertEqual(config.enquiryResponse, "")
    }

    func testNewTerminalOptionsParsingAndInvalidValuesRetain() {
        var config = GuiConfig()
        config.applyText("""
        scrollback-limit-lines = 1234
        scrollback-limit = 9876
        scrollback-compression = no
        grapheme-width-method = LEGACY
        clipboard-read = Allow
        term = "gui-test-term"
        enquiry-response = "hello\\nworld"
        """)
        XCTAssertEqual(config.scrollbackLimitLines, 1234)
        XCTAssertEqual(config.scrollbackLimit, 9876)
        XCTAssertFalse(config.scrollbackCompression)
        XCTAssertEqual(config.graphemeWidthMethod, .legacy)
        XCTAssertEqual(config.clipboardRead, .allow)
        XCTAssertEqual(config.term, "gui-test-term")
        XCTAssertEqual(config.enquiryResponse, "hello\nworld")

        // Invalid values must leave the previous value untouched.
        config.applyText("""
        scrollback-limit-lines = nope
        scrollback-limit = nope
        scrollback-compression = maybe
        grapheme-width-method = wcwidth
        clipboard-read = always
        """)
        XCTAssertEqual(config.scrollbackLimitLines, 1234)
        XCTAssertEqual(config.scrollbackLimit, 9876)
        XCTAssertFalse(config.scrollbackCompression)
        XCTAssertEqual(config.graphemeWidthMethod, .legacy)
        XCTAssertEqual(config.clipboardRead, .allow)

        config.applyText("""
        scrollback-limit-lines = unlimited
        scrollback-limit = unlimited
        scrollback-compression = yes
        grapheme-width-method = unicode
        clipboard-read = deny
        term = ""
        enquiry-response =
        """)
        XCTAssertNil(config.scrollbackLimitLines)
        XCTAssertEqual(config.scrollbackLimit, UInt64.max)
        XCTAssertTrue(config.scrollbackCompression)
        XCTAssertEqual(config.graphemeWidthMethod, .unicode)
        XCTAssertEqual(config.clipboardRead, .deny)
        XCTAssertEqual(config.term, "xterm-256color")
        XCTAssertEqual(config.enquiryResponse, "")

        config.applyText("enquiry-response = \"prefix\\x41\\t\\r\\0\\u{1F642}\\\"\\\\\"")
        XCTAssertEqual(config.enquiryResponse, "prefixA\t\r\u{0}\u{1F642}\"\\")
    }

    func testRealPtyReceivesConfiguredTermAndKeepsDefault() async {
        func termFromShell(_ configured: String?) async -> String {
            let session = GhosttySession(cols: 60, rows: 10, theme: .createDesign(light: false))
            let exp = expectation(description: "pty output")
            let matchedBox = LockedBox<String?>(nil)
            session.onFrameDirty = {
                if matchedBox.get() != nil { return }
                let frame = session.extractFrame()
                let text = frame.cellsByRow.map { $0.map(\.text).joined() }.joined(separator: "\n")
                if let range = text.range(of: "TERM=[^\\s]+", options: .regularExpression) {
                    matchedBox.set(String(text[range]))
                    exp.fulfill()
                }
            }
            if let configured {
                var config = GuiConfig()
                config.applyText("term = \(configured)\nshell-integration = off\n")
                session.applyConfig(config, theme: .createDesign(light: false))
            } else {
                var config = GuiConfig()
                config.applyText("shell-integration = off\n")
                session.applyConfig(config, theme: .createDesign(light: false))
            }
            session.startShell(command: "/bin/sh -c 'printf \"TERM=%s\\n\" \"$TERM\"'", workingDirectory: "/tmp")
            await fulfillment(of: [exp], timeout: 5.0)
            session.close()
            return matchedBox.get() ?? ""
        }

        let configured = await termFromShell("gui-custom-term")
        XCTAssertEqual(configured, "TERM=gui-custom-term")
        let defaultTerm = await termFromShell(nil)
        XCTAssertEqual(defaultTerm, "TERM=xterm-256color")
    }
}

final class TerminalQueryOptionTests: XCTestCase {
    func testGraphemeWidthMethodUnicodeAndLegacyViaMode2027() {
        let theme = TerminalTheme.createDesign(light: false)
        let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"

        let unicodeSession = makeSession(cols: 20, rows: 4, theme: theme)
        unicodeSession.feedVT(family)
        XCTAssertEqual(unicodeSession.currentMode(ghostty_mode_new(2027, false)), true)
        let unicodeRow = unicodeSession.extractFrame().cellsByRow[0]
        let unicodeText = unicodeRow.map(\.text).joined()
        XCTAssertEqual(unicodeText, family)
        let unicodeWidth = unicodeRow.reduce(0) { $0 + $1.width }
        XCTAssertEqual(unicodeWidth, 2, "mode 2027 unicode width treats the ZWJ family as one wide grapheme")
        unicodeSession.close()

        var legacyConfig = GuiConfig()
        legacyConfig.graphemeWidthMethod = .legacy
        let legacySession = makeSession(cols: 20, rows: 4, theme: theme)
        legacySession.applyConfig(legacyConfig, theme: theme)
        XCTAssertEqual(legacySession.currentMode(ghostty_mode_new(2027, false)), false)
        legacySession.feedVT(family)
        let legacyRow = legacySession.extractFrame().cellsByRow[0]
        let legacyWidth = legacyRow.reduce(0) { $0 + $1.width }
        XCTAssertGreaterThan(legacyWidth, unicodeWidth, "legacy width spreads the ZWJ sequence across more cells")
        legacySession.close()

        // A later config reload applies only to new terminals, not the
        // current mode/default of an existing one.
        let first = makeSession(cols: 20, rows: 4, theme: theme)
        var config = GuiConfig()
        config.graphemeWidthMethod = .legacy
        first.applyConfig(config, theme: theme)
        XCTAssertEqual(first.currentMode(ghostty_mode_new(2027, false)), false)
        first.feedVT("\u{1b}[?2027h")
        XCTAssertEqual(first.currentMode(ghostty_mode_new(2027, false)), true)
        config.graphemeWidthMethod = .legacy
        first.applyConfig(config, theme: theme)
        XCTAssertEqual(first.currentMode(ghostty_mode_new(2027, false)), true)
        first.feedVT("\u{1b}c")
        XCTAssertEqual(first.currentMode(ghostty_mode_new(2027, false)), false, "RIS restores the first configured default")
        first.close()

        let second = makeSession(cols: 20, rows: 4, theme: theme)
        var unicodeConfig = GuiConfig()
        unicodeConfig.graphemeWidthMethod = .unicode
        second.applyConfig(unicodeConfig, theme: theme)
        XCTAssertEqual(second.currentMode(ghostty_mode_new(2027, false)), true)
        second.close()
    }

    func testColorSchemeQueryAndUnsolicitedReportsMatchGhosttyWire() {
        let output = PTYOutputCollector()
        let themeDark = TerminalTheme.createDesign(light: false)
        let themeLight = TerminalTheme.createDesign(light: true)
        let session = makeSession(theme: themeDark)
        defer { session.close() }
        session.ptyWrite = { output.append($0) }

        session.feedVT("\u{1b}[?996n")
        XCTAssertEqual(output.data, Data("\u{1b}[?997;1n".utf8), "dark scheme query reply")

        output.clear()
        session.applyTheme(themeLight)
        XCTAssertTrue(output.data.isEmpty, "no unsolicited report before mode 2031 is enabled")

        session.feedVT("\u{1b}[?996n")
        XCTAssertEqual(output.data, Data("\u{1b}[?997;2n".utf8), "light scheme query reply")

        output.clear()
        session.feedVT("\u{1b}[?2031h")
        output.clear()
        session.applyTheme(themeDark)
        XCTAssertEqual(output.data, Data("\u{1b}[?997;1n".utf8))
        output.clear()
        session.applyTheme(themeLight)
        XCTAssertEqual(output.data, Data("\u{1b}[?997;2n".utf8))
        output.clear()
        session.applyTheme(themeLight)
        XCTAssertTrue(output.data.isEmpty, "unchanged scheme sends no report")

        session.feedVT("\u{1b}[?2031l")
        output.clear()
        session.applyTheme(themeDark)
        XCTAssertTrue(output.data.isEmpty, "mode 2031 gates unsolicited reports")
        output.clear()
        session.feedVT("\u{1b}[?996n")
        XCTAssertEqual(output.data, Data("\u{1b}[?997;1n".utf8), "queries still answer when reporting is off")
    }

    func testDeviceAttributesMatchGhosttySurface() {
        let output = PTYOutputCollector()
        let session = makeSession()
        defer { session.close() }
        session.ptyWrite = { output.append($0) }

        session.feedVT("\u{1b}[c")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[?62;22;52c")
        output.clear()

        session.feedVT("\u{1b}[>c")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[>1;10;0c")
        output.clear()

        // Ghostty's macOS surface does not answer DA3; the C API callback
        // cannot suppress a default DCS reply once installed, so the zero unit
        // id mirrors the library default (documented limitation).
        session.feedVT("\u{1b}[=c")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}P!|00000000\u{1b}\\")
    }

    func testSizeReportsUseSessionGeometryAndTrackResize() {
        let output = PTYOutputCollector()
        let session = makeSession(cols: 20, rows: 5)
        defer { session.close() }
        session.ptyWrite = { output.append($0) }
        session.resize(cols: 20, rows: 5, cellWidthPx: 8, cellHeightPx: 16)

        session.feedVT("\u{1b}[14t")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[4;80;160t")
        output.clear()
        session.feedVT("\u{1b}[16t")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[6;16;8t")
        output.clear()
        session.feedVT("\u{1b}[18t")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[8;5;20t")
        output.clear()
        session.feedVT("\u{1b}[19t")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[9;5;20t")
        output.clear()

        // Cell-only change must reach the size callback and query replies.
        session.resize(cols: 20, rows: 5, cellWidthPx: 10, cellHeightPx: 20)
        session.feedVT("\u{1b}[16t")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[6;20;10t")
        output.clear()
        session.feedVT("\u{1b}[14t")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[4;100;200t")
        output.clear()

        session.resize(cols: 12, rows: 3, cellWidthPx: 7, cellHeightPx: 14)
        session.feedVT("\u{1b}[14t\u{1b}[18t")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[4;42;84t\u{1b}[8;3;12t")
        output.clear()

        // Mode 2048 enables in-band reports using the same callback data.
        session.feedVT("\u{1b}[?2048h")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}[48;3;12;42;84t")
    }

    func testTerminfoNameXtversionAndEnquiryResponses() {
        let output = PTYOutputCollector()
        let session = makeSession()
        defer { session.close() }
        session.ptyWrite = { output.append($0) }

        // Default configuration advertises xterm-256color through XTGETTCAP TN.
        session.feedVT("\u{1b}P+q544e\u{1b}\\")
        XCTAssertEqual(
            String(decoding: output.data, as: UTF8.self),
            "\u{1b}P1+r544E=787465726D2D323536636F6C6F72\u{1b}\\"
        )
        output.clear()

        var config = GuiConfig()
        config.applyText("term = gui-term\nenquiry-response = \"hello\\r\"\n")
        session.applyConfig(config, theme: .createDesign(light: false))
        session.feedVT("\u{1b}P+q544e\u{1b}\\")
        XCTAssertEqual(
            String(decoding: output.data, as: UTF8.self),
            "\u{1b}P1+r544E=" + Data("gui-term".utf8).map { String(format: "%02X", $0) }.joined() + "\u{1b}\\"
        )
        output.clear()

        // ENQ is silent by default and replies with the configured string.
        session.feedVT("\u{05}")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "hello\r")
        output.clear()

        let silent = makeSession()
        defer { silent.close() }
        let silentOutput = PTYOutputCollector()
        silent.ptyWrite = { silentOutput.append($0) }
        silent.feedVT("\u{05}")
        XCTAssertTrue(silentOutput.data.isEmpty, "empty enquiry-response must not answer ENQ")

        // XTVERSION uses the real Gui version from Info.plist (fallback in tests).
        output.clear()
        session.feedVT("\u{1b}[>q")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}P>|Gui 1.0.0\u{1b}\\")
    }
}

final class ClipboardReadOptionTests: XCTestCase {
    func testOSC52ReadAllowReturnsBase64AndDenyDoesNotLeak() {
        let theme = TerminalTheme.createDesign(light: false)
        let output = PTYOutputCollector()
        let session = makeSession(theme: theme)
        defer { session.close() }
        session.ptyWrite = { output.append($0) }

        var requests: [GuiClipboardReadRequest] = []
        session.clipboardReadPolicy = .allow
        session.clipboardReadReader = { request in
            requests.append(request)
            return GuiClipboardSnapshot(
                contents: [GuiClipboardRepresentation(mime: "text/plain", data: Data("hello".utf8))],
                available: ["text/plain"]
            )
        }
        var confirmations = 0
        session.clipboardReadConfirmation = { _, _ in
            confirmations += 1
            return GuiClipboardReadDecision(allow: false)
        }

        session.feedVT("\u{1b}]52;c;?\u{07}")
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.location, .standard)
        XCTAssertEqual(requests.first?.mimes, ["text/plain"])
        XCTAssertEqual(requests.first?.list, false)
        XCTAssertEqual(requests.first?.granted, false)
        XCTAssertEqual(requests.first?.canRemember, false)
        XCTAssertEqual(confirmations, 0, "allow must not prompt")
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}]52;c;aGVsbG8=\u{07}")
        output.clear()

        // deny rejects without reading the clipboard or leaking contents.
        let secret = Data("TOP-SECRET-CLIPBOARD".utf8)
        let secretBase64 = secret.base64EncodedString()
        session.clipboardReadPolicy = .deny
        session.clipboardReadReader = { _ in
            XCTFail("deny must not read the clipboard")
            return GuiClipboardSnapshot(contents: [GuiClipboardRepresentation(mime: "text/plain", data: secret)])
        }
        session.clipboardReadConfirmation = { _, _ in
            XCTFail("deny must not prompt")
            return GuiClipboardReadDecision(allow: true)
        }
        session.feedVT("\u{1b}]52;c;?\u{07}")
        let deniedReply = String(decoding: output.data, as: UTF8.self)
        XCTAssertEqual(deniedReply, "\u{1b}]52;c;\u{07}")
        XCTAssertFalse(deniedReply.contains(secretBase64))
        XCTAssertFalse(deniedReply.contains("TOP-SECRET-CLIPBOARD"))
        output.clear()

        // ask prompts; denial returns no data and no leak.
        session.clipboardReadPolicy = .ask
        var promptedSnapshot: GuiClipboardSnapshot?
        var promptCount = 0
        session.clipboardReadReader = { _ in
            GuiClipboardSnapshot(
                contents: [GuiClipboardRepresentation(mime: "text/plain", data: secret)],
                available: ["text/plain"]
            )
        }
        session.clipboardReadConfirmation = { _, snapshot in
            promptCount += 1
            promptedSnapshot = snapshot
            return GuiClipboardReadDecision(allow: false, remember: true)
        }
        session.feedVT("\u{1b}]52;c;?\u{07}")
        XCTAssertEqual(promptCount, 1)
        XCTAssertEqual(promptedSnapshot?.contents.first?.data, secret)
        let askDenied = String(decoding: output.data, as: UTF8.self)
        XCTAssertEqual(askDenied, "\u{1b}]52;c;\u{07}")
        XCTAssertFalse(askDenied.contains(secretBase64))
        XCTAssertFalse(askDenied.contains("TOP-SECRET-CLIPBOARD"))
        output.clear()

        // ask approval serves the clipboard.
        session.clipboardReadConfirmation = { _, _ in
            promptCount += 1
            return GuiClipboardReadDecision(allow: true, remember: true)
        }
        promptCount = 0
        session.feedVT("\u{1b}]52;c;?\u{07}")
        XCTAssertEqual(promptCount, 1)
        XCTAssertEqual(String(decoding: output.data, as: UTF8.self), "\u{1b}]52;c;\(secretBase64)\u{07}")
        output.clear()

        // Empty non-listing ask response is served without prompting and
        // answers with an empty clipboard.
        session.clipboardReadReader = { _ in GuiClipboardSnapshot() }
        session.clipboardReadConfirmation = { _, _ in
            XCTFail("empty non-listing read must not prompt")
            return GuiClipboardReadDecision(allow: true)
        }
        session.feedVT("\u{1b}]52;c;?\u{07}")
        let emptyReply = String(decoding: output.data, as: UTF8.self)
        XCTAssertEqual(emptyReply, "\u{1b}]52;c;\u{07}")
        XCTAssertFalse(emptyReply.contains(secretBase64))
        output.clear()
    }

    func testOSC52AskDefaultConfirmationIsHeadlessAndDeniesWithoutHanging() {
        let session = makeSession()
        defer { session.close() }
        let output = PTYOutputCollector()
        session.ptyWrite = { output.append($0) }
        session.clipboardReadPolicy = .ask
        let secret = Data("ASK-SECRET".utf8)
        session.clipboardReadReader = { _ in
            GuiClipboardSnapshot(contents: [GuiClipboardRepresentation(mime: "text/plain", data: secret)])
        }
        let started = Date()
        session.feedVT("\u{1b}]52;c;?\u{07}")
        let elapsed = Date().timeIntervalSince(started)
        XCTAssertLessThan(elapsed, 2.0, "headless default confirmation must deny immediately")
        let reply = String(decoding: output.data, as: UTF8.self)
        XCTAssertFalse(reply.contains(secret.base64EncodedString()))
        XCTAssertFalse(reply.contains("ASK-SECRET"))

        let direct = GuiClipboardSupport.defaultConfirmation(
            request: GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"]),
            snapshot: GuiClipboardSnapshot(contents: [GuiClipboardRepresentation(mime: "text/plain", data: secret)]),
            timeout: 1.0
        )
        XCTAssertFalse(direct.allow)
    }

    func testClipboardBridgePolicyPromptRememberAndOrdering() {
        let plain = GuiClipboardRepresentation(mime: "text/plain", data: Data("plain".utf8))
        let html = GuiClipboardRepresentation(mime: "text/html", data: Data("<b>hi</b>".utf8))
        let json = GuiClipboardRepresentation(mime: "application/json", data: Data("{}".utf8))
        let snapshot = GuiClipboardSnapshot(
            contents: [plain, html, json],
            available: ["text/html", "text/plain", "application/json"]
        )
        let baseRequest = GuiClipboardReadRequest(
            location: .standard,
            mimes: ["text/html", "text/plain", "text/html", "text/unknown"],
            list: false,
            name: "app",
            granted: false,
            canRemember: true
        )

        var prompts = 0
        let allow = GhosttyClipboardReadBridge.evaluate(
            request: baseRequest,
            policy: .allow,
            reader: { _ in snapshot },
            confirmation: { _, _ in
                prompts += 1
                return GuiClipboardReadDecision(allow: false)
            }
        )
        XCTAssertEqual(allow.result, GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS)
        XCTAssertEqual(allow.contents, [html, plain], "request order is preserved, deduplicated, and unrequested MIMEs filtered")
        XCTAssertTrue(allow.available.isEmpty, "available only when list is requested")
        XCTAssertFalse(allow.remember)
        XCTAssertEqual(prompts, 0)

        let listed = GhosttyClipboardReadBridge.evaluate(
            request: GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"], list: true),
            policy: .ask,
            reader: { _ in snapshot },
            confirmation: { _, _ in
                prompts += 1
                return GuiClipboardReadDecision(allow: true, remember: true)
            }
        )
        XCTAssertEqual(prompts, 1)
        XCTAssertEqual(listed.result, GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS)
        XCTAssertEqual(listed.available, snapshot.available)
        XCTAssertFalse(listed.remember, "canRemember defaults false so remember is ignored")

        let remembered = GhosttyClipboardReadBridge.evaluate(
            request: GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"], list: true, canRemember: true),
            policy: .ask,
            reader: { _ in snapshot },
            confirmation: { _, _ in GuiClipboardReadDecision(allow: true, remember: true) }
        )
        XCTAssertTrue(remembered.remember)
        XCTAssertEqual(remembered.available, snapshot.available)

        let noRemember = GhosttyClipboardReadBridge.evaluate(
            request: GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"], canRemember: false),
            policy: .ask,
            reader: { _ in snapshot },
            confirmation: { _, _ in GuiClipboardReadDecision(allow: true, remember: true) }
        )
        XCTAssertFalse(noRemember.remember)

        // granted skips the prompt and serves data.
        var grantedPrompts = 0
        let granted = GhosttyClipboardReadBridge.evaluate(
            request: GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"], granted: true),
            policy: .ask,
            reader: { _ in snapshot },
            confirmation: { _, _ in
                grantedPrompts += 1
                return GuiClipboardReadDecision(allow: false)
            }
        )
        XCTAssertEqual(grantedPrompts, 0)
        XCTAssertEqual(granted.result, GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS)
        XCTAssertEqual(granted.contents, [plain])

        // Targets-only listing (mimes empty) is served without prompting.
        var listPrompts = 0
        let listOnly = GhosttyClipboardReadBridge.evaluate(
            request: GuiClipboardReadRequest(location: .standard, mimes: [], list: true, granted: false),
            policy: .ask,
            reader: { _ in snapshot },
            confirmation: { _, _ in
                listPrompts += 1
                return GuiClipboardReadDecision(allow: false)
            }
        )
        XCTAssertEqual(listPrompts, 0)
        XCTAssertEqual(listOnly.result, GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS)
        XCTAssertEqual(listOnly.available, snapshot.available)

        // Empty non-listing snapshots are successful empty reads without prompting.
        var emptyPrompts = 0
        let empty = GhosttyClipboardReadBridge.evaluate(
            request: GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"], list: false),
            policy: .ask,
            reader: { _ in GuiClipboardSnapshot() },
            confirmation: { _, _ in
                emptyPrompts += 1
                return GuiClipboardReadDecision(allow: true)
            }
        )
        XCTAssertEqual(emptyPrompts, 0)
        XCTAssertEqual(empty.result, GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS)
        XCTAssertTrue(empty.contents.isEmpty)

        // Deny never reads or prompts.
        let denied = GhosttyClipboardReadBridge.evaluate(
            request: baseRequest,
            policy: .deny,
            reader: { _ in
                XCTFail("deny must not read")
                return snapshot
            },
            confirmation: { _, _ in
                XCTFail("deny must not prompt")
                return GuiClipboardReadDecision(allow: true)
            }
        )
        XCTAssertEqual(denied.result, GHOSTTY_CLIPBOARD_READ_RESULT_DENIED)
        XCTAssertTrue(denied.contents.isEmpty)
        XCTAssertFalse(denied.remember)

        let unsupported = GhosttyClipboardReadBridge.evaluate(
            request: baseRequest,
            policy: .allow,
            reader: { _ in nil },
            confirmation: { _, _ in GuiClipboardReadDecision(allow: true) }
        )
        XCTAssertEqual(unsupported.result, GHOSTTY_CLIPBOARD_READ_RESULT_UNSUPPORTED)
        XCTAssertTrue(unsupported.contents.isEmpty)

        // Inline reject from confirmation also denies, and never remembers.
        let rejected = GhosttyClipboardReadBridge.evaluate(
            request: baseRequest,
            policy: .ask,
            reader: { _ in snapshot },
            confirmation: { _, _ in GuiClipboardReadDecision(allow: false, remember: true) }
        )
        XCTAssertEqual(rejected.result, GHOSTTY_CLIPBOARD_READ_RESULT_DENIED)
        XCTAssertFalse(rejected.remember)
    }

    func testClipboardPromptAlertMatchesGhosttyTextAndButtons() {
        let request = GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"], canRemember: true)
        let snapshot = GuiClipboardSnapshot(contents: [GuiClipboardRepresentation(mime: "text/plain", data: Data("preview".utf8))])
        let (alert, checkbox) = GuiClipboardSupport.makeConfirmationAlert(request: request, snapshot: snapshot)
        XCTAssertEqual(alert.messageText, "Authorize Clipboard Access")
        XCTAssertTrue(alert.informativeText.contains("An application is attempting to read from the clipboard.\nThe current clipboard contents are shown below."))
        XCTAssertTrue(alert.informativeText.contains("preview"))
        XCTAssertEqual(alert.buttons.map(\.title), ["Allow", "Deny"])
        XCTAssertEqual(alert.buttons.first?.keyEquivalent, "\r")
        XCTAssertEqual(alert.buttons.last?.keyEquivalent, "\u{1b}")
        XCTAssertEqual(checkbox?.title, "Remember this choice for the session")
        XCTAssertEqual(checkbox?.state, .off)

        let noRemember = GuiClipboardReadRequest(location: .standard, mimes: ["text/plain"], canRemember: false)
        let (_, noCheckbox) = GuiClipboardSupport.makeConfirmationAlert(request: noRemember, snapshot: snapshot)
        XCTAssertNil(noCheckbox)
    }

    func testPasteboardHelpersMatchGhosttyWithoutTouchingGeneralPasteboard() {
        XCTAssertEqual(GuiClipboardSupport.pasteboard(for: .selection)?.name, NSPasteboard.Name("com.mitchellh.ghostty.selection"))
        XCTAssertNil(GuiClipboardSupport.pasteboard(for: .primary))
        XCTAssertEqual(GuiClipboardSupport.pasteboardType(forMIME: "text/plain"), .string)
        XCTAssertEqual(GuiClipboardSupport.pasteboardType(forMIME: "text/html"), NSPasteboard.PasteboardType("public.html"))
        // Non-text MIMEs resolve through the system's MIME -> UTType mapping
        // (the same mapping Ghostty's macOS pasteboard bridge uses). An
        // unregistered MIME gets the system's dynamic type rather than raw
        // MIME text on current macOS, so assert the OS contract and round-trip.
        let unknownMime = "application/x-gui-unknown"
        let expectedUnknown: NSPasteboard.PasteboardType
        if let utType = UTType(mimeType: unknownMime) {
            expectedUnknown = NSPasteboard.PasteboardType(utType.identifier)
        } else {
            expectedUnknown = NSPasteboard.PasteboardType(unknownMime)
        }
        XCTAssertEqual(GuiClipboardSupport.pasteboardType(forMIME: unknownMime), expectedUnknown)
        XCTAssertEqual(GuiClipboardSupport.shellEscape("a b\"c'd"), "a\\ b\\\"c\\'d")

        let name = NSPasteboard.Name("com.gui.test.clipboard.\(UUID().uuidString)")
        let pasteboard = NSPasteboard(name: name)
        defer { pasteboard.clearContents() }
        pasteboard.clearContents()
        pasteboard.setData(Data("<b>hi</b>".utf8), forType: NSPasteboard.PasteboardType("public.html"))
        pasteboard.setString("plain text", forType: .string)

        let request = GuiClipboardReadRequest(location: .standard, mimes: ["text/html", "text/plain", "text/html"], list: true)
        let snapshot = GuiClipboardSupport.snapshot(of: pasteboard, for: request)
        XCTAssertEqual(snapshot.contents.map(\.mime), ["text/html", "text/plain"])
        XCTAssertEqual(snapshot.contents.first?.data, Data("<b>hi</b>".utf8))
        XCTAssertEqual(snapshot.contents.last?.data, Data("plain text".utf8))
        XCTAssertEqual(snapshot.available.first, "text/plain")
        XCTAssertEqual(Set(snapshot.available), Set(["text/plain", "text/html"]))
        XCTAssertEqual(snapshot.available.filter { $0 == "text/plain" }.count, 1)

        pasteboard.clearContents()
        XCTAssertTrue(pasteboard.setData(Data("raw".utf8), forType: expectedUnknown))
        XCTAssertEqual(GuiClipboardSupport.data(of: pasteboard, forMIME: unknownMime), Data("raw".utf8))
        pasteboard.clearContents()
        let url = URL(fileURLWithPath: "/tmp/a b")
        XCTAssertTrue(pasteboard.writeObjects([url as NSURL]))
        XCTAssertEqual(GuiClipboardSupport.data(of: pasteboard, forMIME: "text/plain"), Data("/tmp/a\\ b".utf8))
        XCTAssertEqual(GuiClipboardSupport.data(of: pasteboard, forMIME: "text/uri-list"), Data("file:///tmp/a%20b\r\n".utf8))
        let fileAvailable = GuiClipboardSupport.availableMIMEs(of: pasteboard)
        XCTAssertEqual(Array(fileAvailable.prefix(2)), ["text/plain", "text/uri-list"])
    }

    func testSessionLockMainThreadPumpsPendingWorkInsteadOfDeadlocking() {
        XCTAssertTrue(Thread.isMainThread, "XCTest sync tests run on the main thread")
        let lock = SessionLock()
        let completed = LockedBox(false)
        let release = DispatchSemaphore(value: 0)
        let held = DispatchSemaphore(value: 0)
        let worker = DispatchQueue.global(qos: .userInitiated)

        worker.async {
            lock.lock()
            lock.beginMainWait()
            lock.performOnMain {
                completed.set(true)
                release.signal()
            }
            held.signal()
            // The background "parser" only releases the lock after the main
            // thread has run the pending confirmation work. If the main thread
            // simply blocked on the mutex this would deadlock until the timeout.
            if release.wait(timeout: .now() + 1.5) == .timedOut {
                release.signal()
            }
            lock.endMainWait()
            lock.unlock()
        }

        held.wait()
        // This would deadlock if the main thread blocked on the mutex without
        // servicing pendingMainWork: the parser only unlocks after main work.
        lock.lock()
        lock.unlock()
        XCTAssertTrue(completed.get(), "main thread must execute pending work while blocked on the session lock")
    }
}

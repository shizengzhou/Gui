import AppKit
import Foundation
import XCTest
@testable import Gui

private final class PromptClickPTYBox: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()

    func append(_ value: Data) {
        lock.lock()
        data.append(value)
        lock.unlock()
    }

    var snapshot: Data {
        lock.lock(); defer { lock.unlock() }
        return data
    }

    var text: String {
        String(decoding: snapshot, as: UTF8.self)
    }

    func clear() {
        lock.lock()
        data.removeAll()
        lock.unlock()
    }
}

private func makePromptClickSession(
    cols: Int = 20,
    rows: Int = 5,
    prompt: String = "> ",
    input: String = "hello",
    ownIntegration: Bool = true,
    config: GuiConfig = GuiConfig()
) -> GhosttySession {
    let theme = TerminalTheme.createDesign(light: false)
    let session = GhosttySession(cols: UInt16(cols), rows: UInt16(rows), theme: theme)
    session.applyConfig(config, theme: theme)
    session.feedVT("\u{1b}]133;A;cl=line\u{07}\(prompt)\u{1b}]133;B\u{07}\(input)")
    session.setOwnShellIntegrationForTesting(ownIntegration)
    return session
}

private func moveCursor(_ session: GhosttySession, col: Int, row: Int) {
    session.feedVT("\u{1b}[\(row + 1);\(col + 1)H")
}

// MARK: - Configuration and own-integration tracking

final class CursorClickToMoveConfigTests: XCTestCase {
    func testCursorClickToMoveDefaultsParsingValidationAndReload() {
        var config = GuiConfig()
        XCTAssertTrue(config.cursorClickToMove, "Ghostty defaults cursor-click-to-move to true")

        let parsed = GuiConfig.parseWithDiagnostics(text: "cursor-click-to-move = false\n")
        XCTAssertTrue(parsed.diagnostics.isEmpty, "\(parsed.diagnostics)")
        XCTAssertFalse(parsed.config.cursorClickToMove)

        config.applyText("cursor-click-to-move = no")
        XCTAssertFalse(config.cursorClickToMove)
        config.applyText("cursor-click-to-move = yes")
        XCTAssertTrue(config.cursorClickToMove)
        config.applyText("cursor-click-to-move = off")
        XCTAssertFalse(config.cursorClickToMove)
        config.applyText("cursor-click-to-move = on")
        XCTAssertTrue(config.cursorClickToMove)

        // Invalid values report an error and retain the previous value.
        config.applyText("cursor-click-to-move = false")
        let invalid = GuiConfig.parseWithDiagnostics(text: "cursor-click-to-move = maybe\n")
        XCTAssertEqual(invalid.diagnostics.count, 1)
        XCTAssertEqual(invalid.diagnostics.first?.severity, .error)
        XCTAssertEqual(invalid.diagnostics.first?.key, "cursor-click-to-move")
        XCTAssertTrue(invalid.config.cursorClickToMove, "invalid value keeps the default")

        var reload = GuiConfig()
        reload.applyText("cursor-click-to-move = false")
        XCTAssertFalse(reload.cursorClickToMove)
        let diagnostic = reload.applyTextWithDiagnostics("cursor-click-to-move = nope\n")
        XCTAssertEqual(diagnostic.count, 1)
        XCTAssertEqual(diagnostic.first?.severity, .error)
        XCTAssertFalse(reload.cursorClickToMove, "invalid reload retains the old value")
        reload.applyText("cursor-click-to-move = true")
        XCTAssertTrue(reload.cursorClickToMove)

        // Empty values follow the strict boolean parser style: diagnostic and
        // previous value retained.
        let empty = GuiConfig.parseWithDiagnostics(text: "cursor-click-to-move =\n")
        XCTAssertEqual(empty.diagnostics.count, 1)
        XCTAssertEqual(empty.diagnostics.first?.severity, .error)
        XCTAssertTrue(empty.config.cursorClickToMove)
    }

    func testCursorClickToMoveIsSupportedNotUnsupported() {
        let parsed = GuiConfig.parseWithDiagnostics(text: """
        cursor-click-to-move = true
        """)
        XCTAssertTrue(parsed.diagnostics.isEmpty, "\(parsed.diagnostics)")
        XCTAssertFalse(
            parsed.diagnostics.contains { $0.message.contains("unsupported configuration key") }
        )
    }

    func testShellLaunchPlanIntegrationInjectedOnlyForOwnPromptHooks() throws {
        let features = ShellIntegrationFeatures.defaults
        let bin = "/Applications/Gui.app/Contents/MacOS"

        func plan(_ shell: String, args: [String] = [], mode: String = "detect") -> ShellLaunchPlan {
            ShellIntegration.plan(
                executablePath: shell,
                arguments: args,
                mode: mode,
                features: features,
                environment: [:],
                binDir: bin
            )
        }

        // bash/zsh/fish install Gui's own prompt hooks automatically.
        for shell in ["/bin/bash", "/bin/zsh", "/opt/homebrew/bin/fish"] {
            let p = plan(shell)
            XCTAssertTrue(p.integrationInjected, shell)
        }

        // Disabled, mismatched, unsupported and command-carrying launches do
        // not inject anything.
        XCTAssertFalse(plan("/bin/zsh", mode: "none").integrationInjected)
        XCTAssertFalse(plan("/bin/bash", mode: "zsh").integrationInjected)
        XCTAssertFalse(plan("/bin/sh").integrationInjected)
        XCTAssertFalse(plan("/bin/bash", args: ["-c", "echo hi"]).integrationInjected)
        XCTAssertFalse(plan("/bin/zsh", args: ["-c", "echo hi"]).integrationInjected)
        XCTAssertFalse(plan("/opt/homebrew/bin/fish", args: ["-c", "echo hi"]).integrationInjected)

        // Elvish only exposes a module via XDG_DATA_DIRS; the shell does not
        // load it automatically, so its prompt hooks never emit OSC 133.
        let elvish = plan("/usr/local/bin/elvish")
        XCTAssertNotNil(elvish.environment["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"])
        XCTAssertFalse(elvish.integrationInjected)
        let elvishForced = plan("/usr/local/bin/elvish", mode: "elvish")
        XCTAssertNotNil(elvishForced.environment["GHOSTTY_SHELL_INTEGRATION_XDG_DIR"])
        XCTAssertFalse(elvishForced.integrationInjected)

        // Nushell's module is loaded with --execute on a normal launch, but it
        // never installs prompt hooks or emits OSC 133/cl=line; rejected args
        // abort injection too. Neither path qualifies for own prompt clicks.
        let nu = plan("/opt/homebrew/bin/nu")
        XCTAssertEqual(nu.arguments, ["--execute", "use ghostty *"])
        XCTAssertFalse(nu.integrationInjected)
        for bad in [["-c", "echo hi"], ["--command", "exit"], ["--lsp"], ["-ic", "x"]] {
            let rejected = plan("/usr/bin/nu", args: bad)
            XCTAssertEqual(rejected.arguments, bad)
            XCTAssertFalse(rejected.integrationInjected)
        }
    }

    func testResolveEnvironmentPlanFlagIgnoresUserEnvOverrides() {
        let zsh = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-256color",
            shellIntegration: "detect",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/zsh",
            shellArguments: [],
            userEnvironment: [
                "ZDOTDIR": "/custom/zdot",
                "GHOSTTY_SHELL_FEATURES": "none",
            ]
        )
        XCTAssertTrue(zsh.plan.integrationInjected)
        XCTAssertEqual(zsh.environment["ZDOTDIR"], "/custom/zdot", "user env still wins the environment")
        XCTAssertEqual(zsh.environment["GHOSTTY_SHELL_FEATURES"], "none")

        let disabled = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-256color",
            shellIntegration: "none",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/zsh",
            shellArguments: [],
            userEnvironment: [:]
        )
        XCTAssertFalse(disabled.plan.integrationInjected)

        let unsupported = PosixPty.resolveEnvironment(
            base: ["PATH": "/usr/bin"],
            term: "xterm-256color",
            shellIntegration: "detect",
            shellIntegrationFeatures: .defaults,
            executablePath: "/bin/sh",
            shellArguments: ["-c", "true"],
            userEnvironment: [:]
        )
        XCTAssertFalse(unsupported.plan.integrationInjected)
    }

    func testGhosttySessionOwnIntegrationFlagFollowsLaunchPlan() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-prompt-integration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let theme = TerminalTheme.createDesign(light: false)

        // Default before startShell.
        let fresh = GhosttySession(cols: 60, rows: 10, theme: theme)
        defer { fresh.close() }
        XCTAssertFalse(fresh.hasOwnShellIntegration)

        // Unsupported shell / -c: no injection.
        let sh = GhosttySession(cols: 60, rows: 10, theme: theme)
        defer { sh.close() }
        var shConfig = GuiConfig()
        shConfig.env = ["HOME": root.path, "ZDOTDIR": root.path]
        sh.applyConfig(shConfig, theme: theme)
        sh.startShell(command: "/bin/sh -c 'true'", workingDirectory: "/tmp")
        XCTAssertFalse(sh.hasOwnShellIntegration)

        // Same session start with an environment that looks like integration
        // (nested shell inheritance) must not read the environment.
        let nested = GhosttySession(cols: 60, rows: 10, theme: theme)
        defer { nested.close() }
        var nestedConfig = GuiConfig()
        nestedConfig.env = [
            "HOME": root.path,
            "ZDOTDIR": root.path,
            "GHOSTTY_SHELL_FEATURES": "cursor:blink,path",
            "GHOSTTY_BIN_DIR": "/tmp/gui",
        ]
        nested.applyConfig(nestedConfig, theme: theme)
        nested.startShell(command: "/bin/sh -c 'true'", workingDirectory: "/tmp")
        XCTAssertFalse(nested.hasOwnShellIntegration)

        // zsh with detection gets its own integration plan; user env overriding
        // ZDOTDIR changes the child env but not this plan-derived flag.
        let zsh = GhosttySession(cols: 60, rows: 10, theme: theme)
        defer { zsh.close() }
        var zshConfig = GuiConfig()
        zshConfig.env = ["HOME": root.path, "ZDOTDIR": root.path]
        zsh.applyConfig(zshConfig, theme: theme)
        zsh.startShell(command: "/bin/zsh", workingDirectory: "/tmp")
        XCTAssertTrue(zsh.hasOwnShellIntegration)

        // shell-integration=none disables the plan flag even for zsh.
        let none = GhosttySession(cols: 60, rows: 10, theme: theme)
        defer { none.close() }
        var noneConfig = GuiConfig()
        noneConfig.applyText("shell-integration = none")
        noneConfig.env = ["HOME": root.path, "ZDOTDIR": root.path]
        none.applyConfig(noneConfig, theme: theme)
        none.startShell(command: "/bin/zsh", workingDirectory: "/tmp")
        XCTAssertFalse(none.hasOwnShellIntegration)
    }
}

// MARK: - Session-side approximation

final class CursorClickToMoveSessionTests: XCTestCase {
    func testMoveRightLeftSameCellAndEndOfInputRule() {
        let session = makePromptClickSession()
        defer { session.close() }

        // Cursor starts on the blank cell after "hello" (col 7).
        XCTAssertNotNil(session.promptClickMove(clickCol: 7, clickRow: 0))
        XCTAssertEqual(session.promptClickMove(clickCol: 7, clickRow: 0), .zero)
        XCTAssertEqual(session.promptClickMove(clickCol: 2, clickRow: 0), PromptClickMove(left: 5, right: 0))
        XCTAssertEqual(session.promptClickMove(clickCol: 6, clickRow: 0), PromptClickMove(left: 1, right: 0))

        // Cursor on 'h' (col 2).
        moveCursor(session, col: 2, row: 0)
        XCTAssertEqual(session.promptClickMove(clickCol: 4, clickRow: 0), PromptClickMove(left: 0, right: 2))
        XCTAssertEqual(session.promptClickMove(clickCol: 3, clickRow: 0), PromptClickMove(left: 0, right: 1))
        XCTAssertEqual(session.promptClickMove(clickCol: 2, clickRow: 0), .zero)
        // Click beyond input: h->e->l->l->o then one extra to the empty cell.
        XCTAssertEqual(session.promptClickMove(clickCol: 15, clickRow: 0), PromptClickMove(left: 0, right: 5))
        // Click on a lower blank row clamps to the end via the +1 rule.
        XCTAssertEqual(session.promptClickMove(clickCol: 5, clickRow: 1), PromptClickMove(left: 0, right: 5))

        // Cursor on 'o' (col 6).
        moveCursor(session, col: 6, row: 0)
        XCTAssertEqual(session.promptClickMove(clickCol: 2, clickRow: 0), PromptClickMove(left: 4, right: 0))
        XCTAssertEqual(session.promptClickMove(clickCol: 4, clickRow: 0), PromptClickMove(left: 2, right: 0))
        XCTAssertEqual(session.promptClickMove(clickCol: 15, clickRow: 0), PromptClickMove(left: 0, right: 1))

        // Cursor at the end (blank cell, page cell output): no +1.
        moveCursor(session, col: 7, row: 0)
        XCTAssertEqual(session.promptClickMove(clickCol: 15, clickRow: 0), .zero)
    }

    func testRejectsPromptOutputBeforePromptAlternateAndNonInputCursor() {
        // Previous output line above the current prompt.
        let session = makePromptClickSession()
        defer { session.close() }
        let theme = TerminalTheme.createDesign(light: false)
        let scrolled = GhosttySession(cols: 20, rows: 5, theme: theme)
        defer { scrolled.close() }
        scrolled.feedVT("old output\r\n\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}hello")
        scrolled.setOwnShellIntegrationForTesting(true)
        // Cursor is at row 1, col 7.
        XCTAssertNil(scrolled.promptClickMove(clickCol: 2, clickRow: 0), "click on output before prompt")
        XCTAssertNil(scrolled.promptClickMove(clickCol: 0, clickRow: 1), "click on prompt text")
        XCTAssertNil(scrolled.promptClickMove(clickCol: 1, clickRow: 1), "click on prompt prefix/space")
        XCTAssertEqual(scrolled.promptClickMove(clickCol: 2, clickRow: 1), PromptClickMove(left: 5, right: 0))

        // Non-input cursor: move onto the prompt '>' cell.
        moveCursor(scrolled, col: 0, row: 1)
        XCTAssertNil(scrolled.promptClickMove(clickCol: 4, clickRow: 1), "cursor not on input")

        // Alternate screen.
        moveCursor(scrolled, col: 2, row: 1)
        XCTAssertNotNil(scrolled.promptClickMove(clickCol: 4, clickRow: 1))
        scrolled.feedVT("\u{1b}[?1049h")
        XCTAssertNil(scrolled.promptClickMove(clickCol: 4, clickRow: 1), "alternate screen")

        // Output text inside the input row: clicking the output cell is
        // rejected, while clicking the following input still skips it.
        let mixed = GhosttySession(cols: 20, rows: 5, theme: theme)
        defer { mixed.close() }
        mixed.feedVT("\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}h\u{1b}]133;C\u{07}X\u{1b}]133;B\u{07}llo")
        mixed.setOwnShellIntegrationForTesting(true)
        moveCursor(mixed, col: 2, row: 0)
        XCTAssertNil(mixed.promptClickMove(clickCol: 3, clickRow: 0), "click on output cell")
        XCTAssertEqual(mixed.promptClickMove(clickCol: 5, clickRow: 0), PromptClickMove(left: 0, right: 2))
        moveCursor(mixed, col: 6, row: 0)
        XCTAssertEqual(mixed.promptClickMove(clickCol: 2, clickRow: 0), PromptClickMove(left: 3, right: 0))

        // Cursor in command output is not at a prompt.
        let output = GhosttySession(cols: 20, rows: 5, theme: theme)
        defer { output.close() }
        output.feedVT("\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}echo\r\n\u{1b}]133;C\u{07}OUTPUT")
        output.setOwnShellIntegrationForTesting(true)
        XCTAssertNil(output.promptClickMove(clickCol: 2, clickRow: 0))

        // Baseline prompt still works in the same helper session.
        XCTAssertEqual(session.promptClickMove(clickCol: 2, clickRow: 0), PromptClickMove(left: 5, right: 0))
    }

    func testSoftWrappedInputAndNonContinuationStop() {
        let session = makePromptClickSession(cols: 10, rows: 5, input: "abcdefghij")
        defer { session.close() }
        // Row 0: "> abcdefgh", row 1: "ij" (wrap continuation).
        XCTAssertEqual(session.copyScreen(trimTrailingSpaces: false), "> abcdefghij")

        // Cursor at end: row 1 col 2 (blank after j).
        XCTAssertEqual(session.promptClickMove(clickCol: 1, clickRow: 1), PromptClickMove(left: 1, right: 0))
        XCTAssertEqual(session.promptClickMove(clickCol: 0, clickRow: 1), PromptClickMove(left: 2, right: 0))
        XCTAssertEqual(session.promptClickMove(clickCol: 2, clickRow: 0), PromptClickMove(left: 10, right: 0))
        XCTAssertNil(session.promptClickMove(clickCol: 0, clickRow: 0), "prompt cell")

        // Cursor on 'a' (row 0 col 2) clicking forward across the soft wrap.
        moveCursor(session, col: 2, row: 0)
        XCTAssertEqual(session.promptClickMove(clickCol: 1, clickRow: 1), PromptClickMove(left: 0, right: 9))
        XCTAssertEqual(session.promptClickMove(clickCol: 2, clickRow: 1), PromptClickMove(left: 0, right: 10))

        // Hard line break: row iteration stops at the non-wrapped cursor row.
        let hard = makePromptClickSession(cols: 20, rows: 5, input: "hello")
        defer { hard.close() }
        moveCursor(hard, col: 2, row: 0)
        // Blank lower row clamps to the end of the current input.
        XCTAssertEqual(hard.promptClickMove(clickCol: 15, clickRow: 1), PromptClickMove(left: 0, right: 5))

        // Explicit continuation row followed by a new prompt: movement clamps
        // at the end of the continuation input, matching Ghostty's test.
        let separate = GhosttySession(cols: 20, rows: 5, theme: .createDesign(light: false))
        defer { separate.close() }
        separate.feedVT("""
        \u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}hello\r\n\
        \u{1b}]133;A;k=s;cl=line\u{07}\u{1b}]133;B\u{07}world\r\n\
        \u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}again
        """)
        separate.setOwnShellIntegrationForTesting(true)
        moveCursor(separate, col: 0, row: 1)
        XCTAssertEqual(separate.promptClickMove(clickCol: 2, clickRow: 2), PromptClickMove(left: 0, right: 5))
    }

    func testWideCharactersAndWrappedSpacerTargets() {
        let theme = TerminalTheme.createDesign(light: false)
        let wide = GhosttySession(cols: 20, rows: 5, theme: theme)
        defer { wide.close() }
        wide.feedVT("\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}a\u{6f22}b")
        wide.setOwnShellIntegrationForTesting(true)
        // Cursor at end col 6.
        XCTAssertEqual(wide.promptClickMove(clickCol: 3, clickRow: 0), PromptClickMove(left: 2, right: 0))
        XCTAssertEqual(wide.promptClickMove(clickCol: 4, clickRow: 0), PromptClickMove(left: 2, right: 0))
        XCTAssertEqual(wide.promptClickMove(clickCol: 2, clickRow: 0), PromptClickMove(left: 3, right: 0))

        moveCursor(wide, col: 2, row: 0)
        XCTAssertEqual(wide.promptClickMove(clickCol: 3, clickRow: 0), PromptClickMove(left: 0, right: 1))
        XCTAssertEqual(wide.promptClickMove(clickCol: 4, clickRow: 0), PromptClickMove(left: 0, right: 1))
        XCTAssertEqual(wide.promptClickMove(clickCol: 5, clickRow: 0), PromptClickMove(left: 0, right: 2))

        // Wide character at the right edge leaves a spacer head on row 0 and
        // wraps to row 1; clicking the spacer targets the wide character.
        let wrapped = GhosttySession(cols: 6, rows: 4, theme: theme)
        defer { wrapped.close() }
        wrapped.feedVT("\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}abc\u{6f22}d")
        wrapped.feedVT("\u{1b}[1;3H")
        wrapped.setOwnShellIntegrationForTesting(true)
        XCTAssertEqual(wrapped.promptClickMove(clickCol: 5, clickRow: 0), PromptClickMove(left: 0, right: 3))

        moveCursor(wrapped, col: 3, row: 1)
        XCTAssertEqual(wrapped.promptClickMove(clickCol: 5, clickRow: 0), PromptClickMove(left: 2, right: 0))
    }

    func testDECCKMArrowBytesConfigAndOwnIntegrationGates() {
        let session = makePromptClickSession()
        defer { session.close() }
        let pty = PromptClickPTYBox()
        session.ptyWrite = { pty.append($0) }

        // Normal cursor keys: ESC [ C / ESC [ D, repeated in one write.
        moveCursor(session, col: 2, row: 0)
        XCTAssertTrue(session.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertEqual(pty.text, "\u{1b}[C\u{1b}[C")

        pty.clear()
        moveCursor(session, col: 6, row: 0)
        XCTAssertTrue(session.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertEqual(pty.text, "\u{1b}[D\u{1b}[D")

        // DECCKM application cursor keys: ESC O C / ESC O D.
        session.feedVT("\u{1b}[?1h")
        pty.clear()
        moveCursor(session, col: 2, row: 0)
        XCTAssertTrue(session.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertEqual(pty.text, "\u{1b}OC\u{1b}OC")

        pty.clear()
        moveCursor(session, col: 6, row: 0)
        XCTAssertTrue(session.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertEqual(pty.text, "\u{1b}OD\u{1b}OD")

        session.feedVT("\u{1b}[?1l")
        pty.clear()
        moveCursor(session, col: 2, row: 0)
        XCTAssertTrue(session.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertEqual(pty.text, "\u{1b}[C\u{1b}[C")

        // Same-cell click sends nothing.
        pty.clear()
        XCTAssertFalse(session.applyPromptClickMove(clickCol: 2, clickRow: 0))
        XCTAssertTrue(pty.snapshot.isEmpty)

        // cursor-click-to-move=false disables at the session layer too.
        var config = GuiConfig()
        config.applyText("cursor-click-to-move = false")
        session.applyConfig(config, theme: .createDesign(light: false))
        pty.clear()
        XCTAssertNil(session.promptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertFalse(session.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertTrue(pty.snapshot.isEmpty)

        config.applyText("cursor-click-to-move = true")
        session.applyConfig(config, theme: .createDesign(light: false))
        XCTAssertTrue(session.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertEqual(pty.text, "\u{1b}[C\u{1b}[C")

        // Without own integration, even a terminal full of manual
        // OSC 133/cl=line markers never sends anything.
        let manual = GhosttySession(cols: 20, rows: 5, theme: .createDesign(light: false))
        defer { manual.close() }
        let manualPTY = PromptClickPTYBox()
        manual.ptyWrite = { manualPTY.append($0) }
        manual.feedVT("\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}hello")
        moveCursor(manual, col: 2, row: 0)
        XCTAssertFalse(manual.hasOwnShellIntegration)
        XCTAssertNil(manual.promptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertFalse(manual.applyPromptClickMove(clickCol: 4, clickRow: 0))
        XCTAssertTrue(manualPTY.snapshot.isEmpty)
    }

    func testScrollbackViewportMappingUsesScreenCoordinates() throws {
        let session = GhosttySession(cols: 12, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        let pty = PromptClickPTYBox()
        session.ptyWrite = { pty.append($0) }
        var text = ""
        for i in 0..<8 {
            text += "row\(i)\r\n"
        }
        session.feedVT(text)
        XCTAssertGreaterThan(session.scrollbackRowCount() ?? 0, 0)
        // Put the prompt on the third active row so it can be viewed while
        // the viewport is scrolled up by one row.
        session.feedVT("\u{1b}[3;1H\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}hello")
        session.setOwnShellIntegrationForTesting(true)
        session.scrollToBottom()
        session.scrollViewport(deltaRows: -1)

        let scrollback = try XCTUnwrap(session.scrollbackRowCount())
        let offset = Int(session.scrollbarState()?.offset ?? 0)
        // Prompt screen row is scrollback + activeRow(2).
        let promptScreenRow = scrollback + 2
        let promptViewportRow = promptScreenRow - offset
        XCTAssertEqual(promptViewportRow, 3)

        // Cursor at the end of "hello" on the prompt row; clicking 'h' in the
        // scrolled viewport maps to the same screen cell.
        XCTAssertEqual(
            session.promptClickMove(clickCol: 2, clickRow: promptViewportRow),
            PromptClickMove(left: 5, right: 0)
        )
        // Top visible row is scrollback/previous output: before the prompt.
        XCTAssertNil(session.promptClickMove(clickCol: 2, clickRow: 0))

        // At the bottom the prompt moves to active row 2 of the viewport.
        session.scrollToBottom()
        let bottomOffset = Int(session.scrollbarState()?.offset ?? 0)
        let bottomPromptRow = promptScreenRow - bottomOffset
        XCTAssertEqual(bottomPromptRow, 2)
        XCTAssertTrue(session.applyPromptClickMove(clickCol: 2, clickRow: bottomPromptRow))
        XCTAssertEqual(pty.text, "\u{1b}[D\u{1b}[D\u{1b}[D\u{1b}[D\u{1b}[D")
    }

    func testCalculatorCapsAnomalousArrowCount() {
        let cols = 5000
        var cells = [PromptClickCellInfo]()
        cells.reserveCapacity(cols)
        cells.append(PromptClickCellInfo(semantic: .prompt, wide: .narrow, hasText: true))
        cells.append(PromptClickCellInfo(semantic: .prompt, wide: .narrow, hasText: true))
        for _ in 2..<cols {
            cells.append(PromptClickCellInfo(semantic: .input, wide: .narrow, hasText: true))
        }
        let row = PromptClickRowInfo(
            wrap: false,
            wrapContinuation: false,
            semanticPrompt: .prompt,
            cells: cells
        )
        let move = PromptClickMoveCalculator.calculate(
            cols: cols,
            cursorCol: 2,
            cursorRow: 0,
            cursorCellIsInput: true,
            cursorPageCellIsInput: true,
            clickCol: cols - 1,
            clickRow: 0,
            rowAt: { $0 == 0 ? row : nil }
        )
        XCTAssertNil(move, "arrow count must be bounded")

        // A normal click far below the cap still works.
        let small = PromptClickMoveCalculator.calculate(
            cols: cols,
            cursorCol: 2,
            cursorRow: 0,
            cursorCellIsInput: true,
            cursorPageCellIsInput: true,
            clickCol: 4,
            clickRow: 0,
            rowAt: { $0 == 0 ? row : nil }
        )
        XCTAssertEqual(small, PromptClickMove(left: 0, right: 2))
    }
}

// MARK: - View mouse events

@MainActor
private final class PromptClickViewHarness {
    let pane: TerminalPaneModel
    let view: TerminalNSView
    let window: NSWindow
    let snapshot: TerminalRenderSnapshot
    let pty = PromptClickPTYBox()
    var actions: [String] = []

    init(config: GuiConfig, columns: Int = 20, rows: Int = 5) {
        var snap = TerminalRenderSnapshot()
        snap.cellWidthPx = 10
        snap.cellHeightPx = 20
        snap.paddingLeftPx = 0
        snap.paddingRightPx = 0
        snap.paddingTopPx = 0
        snap.paddingBottomPx = 0
        snap.scale = 1
        snap.cols = columns
        snap.rows = rows
        snapshot = snap

        let theme = TerminalTheme.createDesign(light: false)
        pane = TerminalPaneModel(
            config: config,
            theme: theme,
            command: "/bin/cat",
            workingDirectory: "/tmp"
        )
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        let createdView = TerminalNSView(pane: pane, config: config, tokens: tokens)
        createdView.testSnapshotOverride = snap
        view = createdView
        let size = NSSize(width: CGFloat(columns) * 10, height: CGFloat(rows) * 20)
        let createdWindow = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window = createdWindow
        createdWindow.contentView = createdView
        createdView.frame = NSRect(origin: .zero, size: size)
        createdView.onAction = { [weak self] action in
            self?.actions.append(action)
        }
        pane.session.resize(
            cols: UInt16(columns),
            rows: UInt16(rows),
            cellWidthPx: UInt32(snap.cellWidthPx),
            cellHeightPx: UInt32(snap.cellHeightPx)
        )
        pane.session.ptyWrite = { [pty] data in
            pty.append(data)
        }
    }

    func close() {
        pane.close()
    }

    func feedPromptInput(
        prompt: String = "> ",
        input: String = "hello",
        ownIntegration: Bool = true
    ) {
        pane.session.feedVT("\u{1b}]133;A;cl=line\u{07}\(prompt)\u{1b}]133;B\u{07}\(input)")
        pane.session.setOwnShellIntegrationForTesting(ownIntegration)
    }

    func localPoint(col: Int, row: Int, fx: CGFloat = 0.2, fy: CGFloat = 0.5) -> NSPoint {
        let scale = max(1, snapshot.scale)
        let cw = snapshot.cellWidthPx / scale
        let ch = snapshot.cellHeightPx / scale
        let padL = snapshot.paddingLeftPx / scale
        let padT = snapshot.paddingTopPx / scale
        return NSPoint(
            x: padL + (CGFloat(col) + fx) * cw,
            y: padT + (CGFloat(row) + fy) * ch
        )
    }

    func event(
        _ type: NSEvent.EventType,
        at local: NSPoint,
        timestamp: TimeInterval,
        clickCount: Int = 1,
        modifiers: NSEvent.ModifierFlags = []
    ) -> NSEvent {
        let windowPoint = view.convert(local, to: nil)
        return NSEvent.mouseEvent(
            with: type,
            location: windowPoint,
            modifierFlags: modifiers,
            timestamp: timestamp,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: clickCount,
            pressure: 0
        )!
    }

    func down(at local: NSPoint, timestamp: TimeInterval = 1.0, clickCount: Int = 1, modifiers: NSEvent.ModifierFlags = []) {
        view.mouseDown(with: event(.leftMouseDown, at: local, timestamp: timestamp, clickCount: clickCount, modifiers: modifiers))
    }

    func drag(to local: NSPoint, timestamp: TimeInterval = 1.05, modifiers: NSEvent.ModifierFlags = []) {
        view.mouseDragged(with: event(.leftMouseDragged, at: local, timestamp: timestamp, modifiers: modifiers))
    }

    func up(at local: NSPoint, timestamp: TimeInterval = 1.1, clickCount: Int = 1, modifiers: NSEvent.ModifierFlags = []) {
        view.mouseUp(with: event(.leftMouseUp, at: local, timestamp: timestamp, clickCount: clickCount, modifiers: modifiers))
    }
}

@MainActor
final class CursorClickToMoveViewTests: XCTestCase {
    private func withPasteboardsRestored<T>(_ body: () throws -> T) rethrows -> T {
        try withExtendedLifetime(()) {
            let general = NSPasteboard.general
            let selection = NSPasteboard(name: .init("com.mitchellh.ghostty.selection"))
            let generalBefore = general.string(forType: .string)
            let selectionBefore = selection.string(forType: .string)
            defer {
                general.clearContents()
                if let generalBefore { general.setString(generalBefore, forType: .string) }
                selection.clearContents()
                if let selectionBefore { selection.setString(selectionBefore, forType: .string) }
            }
            return try body()
        }
    }

    func testViewSingleClickMovesWithoutSelectionOrCopyOnSelect() {
        withPasteboardsRestored {
            let general = NSPasteboard.general
            let selection = NSPasteboard(name: .init("com.mitchellh.ghostty.selection"))
            general.clearContents()
            general.setString("G0", forType: .string)
            selection.clearContents()
            selection.setString("S0", forType: .string)

            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = PromptClickViewHarness(config: config)
            defer { harness.close() }
            harness.feedPromptInput()
            harness.pane.session.feedVT("\u{1b}[1;3H") // cursor on 'h' (col 2)

            let point = harness.localPoint(col: 4, row: 0)
            harness.down(at: point, timestamp: 1.0)
            harness.up(at: point, timestamp: 1.0)
            XCTAssertEqual(harness.pty.text, "\u{1b}[C\u{1b}[C")
            XCTAssertFalse(harness.pane.session.hasSelection)
            XCTAssertEqual(general.string(forType: .string), "G0")
            XCTAssertEqual(selection.string(forType: .string), "S0")
            XCTAssertTrue(harness.actions.isEmpty)

            // Clicking the cursor's own cell sends nothing.
            harness.pty.clear()
            let cursorPoint = harness.localPoint(col: 2, row: 0)
            harness.down(at: cursorPoint, timestamp: 2.0)
            harness.up(at: cursorPoint, timestamp: 2.0)
            XCTAssertTrue(harness.pty.snapshot.isEmpty)
            XCTAssertFalse(harness.pane.session.hasSelection)
        }
    }

    func testViewDragDoubleTripleAndExistingSelectionDoNotMove() {
        withPasteboardsRestored {
            // Drag selection: release completes the drag, no click move.
            let dragHarness = PromptClickViewHarness(config: GuiConfig())
            defer { dragHarness.close() }
            dragHarness.feedPromptInput()
            dragHarness.pane.session.feedVT("\u{1b}[1;3H")
            dragHarness.down(at: dragHarness.localPoint(col: 2, row: 0), timestamp: 1.0)
            dragHarness.drag(to: dragHarness.localPoint(col: 5, row: 0))
            dragHarness.up(at: dragHarness.localPoint(col: 5, row: 0), timestamp: 1.1)
            XCTAssertTrue(dragHarness.pane.session.hasSelection)
            XCTAssertTrue(dragHarness.pty.snapshot.isEmpty)

            // Double/triple click: once the gesture selects a word/line, the
            // release with the selection present does not move the cursor.
            let multi = PromptClickViewHarness(config: GuiConfig())
            defer { multi.close() }
            multi.feedPromptInput()
            multi.pane.session.feedVT("\u{1b}[1;3H")
            let wordPoint = multi.localPoint(col: 3, row: 0)
            multi.down(at: wordPoint, timestamp: 1.0)
            multi.up(at: wordPoint, timestamp: 1.0)
            multi.pty.clear()

            multi.down(at: wordPoint, timestamp: 1.1)
            XCTAssertEqual(multi.pane.session.selectionGestureState.clickCount, 2)
            multi.up(at: wordPoint, timestamp: 1.1)
            XCTAssertTrue(multi.pane.session.hasSelection)
            XCTAssertTrue(multi.pty.snapshot.isEmpty, "double-click release must not move")

            multi.pty.clear()
            multi.down(at: wordPoint, timestamp: 1.2)
            XCTAssertEqual(multi.pane.session.selectionGestureState.clickCount, 3)
            multi.up(at: wordPoint, timestamp: 1.2)
            XCTAssertTrue(multi.pane.session.hasSelection)
            XCTAssertTrue(multi.pty.snapshot.isEmpty, "triple-click release must not move")

            // A selection installed while the press is active blocks the move
            // on release.
            let existing = PromptClickViewHarness(config: GuiConfig())
            defer { existing.close() }
            existing.feedPromptInput()
            existing.pane.session.feedVT("\u{1b}[1;3H")
            let point = existing.localPoint(col: 4, row: 0)
            existing.down(at: point, timestamp: 1.0)
            existing.pane.session.setSelection(startCol: 0, startRow: 0, endCol: 1, endRow: 0)
            existing.up(at: point, timestamp: 1.0)
            XCTAssertTrue(existing.pane.session.hasSelection)
            XCTAssertTrue(existing.pty.snapshot.isEmpty)
        }
    }

    func testViewLinkMouseReportingReadOnlyDisabledAndNoOwnIntegration() {
        withPasteboardsRestored {
            // Cmd+link click consumed by mouseDown never reaches prompt click.
            // The URI is deliberately unparseable by URL(string:) so
            // openLink returns without touching NSWorkspace.
            let link = PromptClickViewHarness(config: GuiConfig())
            defer { link.close() }
            link.feedPromptInput(input: "")
            link.pane.session.feedVT(
                "\u{1b}]8;;https://[bad\u{07}hello\u{1b}]8;;\u{07}\u{1b}[1;3H"
            )
            let linkPoint = link.localPoint(col: 4, row: 0)
            link.down(at: linkPoint, timestamp: 1.0, modifiers: [.command])
            link.up(at: linkPoint, timestamp: 1.0, modifiers: [.command])
            XCTAssertEqual(link.pane.hoveredLinkURL, "https://[bad")
            XCTAssertTrue(link.pty.snapshot.isEmpty)

            // Mouse reporting takes over both press and release.
            let reporting = PromptClickViewHarness(config: GuiConfig())
            defer { reporting.close() }
            reporting.feedPromptInput()
            reporting.pane.session.feedVT("\u{1b}[?1000h\u{1b}[1;3H")
            XCTAssertTrue(reporting.pane.session.isMouseTrackingActive)
            let reportPoint = reporting.localPoint(col: 4, row: 0)
            reporting.down(at: reportPoint, timestamp: 1.0)
            reporting.up(at: reportPoint, timestamp: 1.0)
            let reported = reporting.pty.text
            XCTAssertFalse(reported.contains("\u{1b}[C"), reported)
            XCTAssertFalse(reported.contains("\u{1b}[D"), reported)

            // Read-only panes do not move.
            let readOnly = PromptClickViewHarness(config: GuiConfig())
            defer { readOnly.close() }
            readOnly.feedPromptInput()
            readOnly.pane.session.feedVT("\u{1b}[1;3H")
            readOnly.pane.isReadOnly = true
            let roPoint = readOnly.localPoint(col: 4, row: 0)
            readOnly.down(at: roPoint, timestamp: 1.0)
            readOnly.up(at: roPoint, timestamp: 1.0)
            XCTAssertTrue(readOnly.pty.snapshot.isEmpty)

            // Config disabled.
            var disabledConfig = GuiConfig()
            disabledConfig.applyText("cursor-click-to-move = false")
            let disabled = PromptClickViewHarness(config: disabledConfig)
            defer { disabled.close() }
            disabled.feedPromptInput()
            disabled.pane.session.feedVT("\u{1b}[1;3H")
            let dPoint = disabled.localPoint(col: 4, row: 0)
            disabled.down(at: dPoint, timestamp: 1.0)
            disabled.up(at: dPoint, timestamp: 1.0)
            XCTAssertTrue(disabled.pty.snapshot.isEmpty)

            // Own integration missing: manual OSC 133/cl=line is not enough.
            let manual = PromptClickViewHarness(config: GuiConfig())
            defer { manual.close() }
            manual.feedPromptInput(ownIntegration: false)
            manual.pane.session.feedVT("\u{1b}[1;3H")
            let mPoint = manual.localPoint(col: 4, row: 0)
            manual.down(at: mPoint, timestamp: 1.0)
            manual.up(at: mPoint, timestamp: 1.0)
            XCTAssertTrue(manual.pty.snapshot.isEmpty)
        }
    }

    func testViewClickMoveAfterScrollUsesViewportMapping() throws {
        try withPasteboardsRestored {
            let harness = PromptClickViewHarness(config: GuiConfig(), columns: 12, rows: 4)
            defer { harness.close() }
            var text = ""
            for i in 0..<8 {
                text += "row\(i)\r\n"
            }
            harness.pane.session.feedVT(text)
            harness.pane.session.feedVT("\u{1b}[3;1H\u{1b}]133;A;cl=line\u{07}> \u{1b}]133;B\u{07}hello")
            harness.pane.session.setOwnShellIntegrationForTesting(true)
            harness.pane.session.scrollToBottom()
            harness.pane.session.scrollViewport(deltaRows: -1)

            let scrollback = try XCTUnwrap(harness.pane.session.scrollbackRowCount())
            let offset = Int(harness.pane.session.scrollbarState()?.offset ?? 0)
            let promptViewportRow = scrollback + 2 - offset
            XCTAssertEqual(promptViewportRow, 3)

            let point = harness.localPoint(col: 2, row: promptViewportRow)
            harness.down(at: point, timestamp: 1.0)
            harness.up(at: point, timestamp: 1.0)
            XCTAssertEqual(harness.pty.text, String(repeating: "\u{1b}[D", count: 5))
        }
    }
}

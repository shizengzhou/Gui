import AppKit
import Foundation
import GuiCoreFFI
import XCTest
@testable import Gui

private func keyEvent(
    keyCode: UInt16,
    characters: String?,
    unshifted: String?,
    modifiers: NSEvent.ModifierFlags = []
) -> NSEvent {
    NSEvent.keyEvent(
        with: .keyDown,
        location: .zero,
        modifierFlags: modifiers,
        timestamp: 0,
        windowNumber: 0,
        context: nil,
        characters: characters ?? "",
        charactersIgnoringModifiers: unshifted ?? characters ?? "",
        isARepeat: false,
        keyCode: keyCode
    )!
}

private func dispatchEvent(
    key: GhosttyKey,
    mods: KeybindModifiers = [],
    utf8: String? = nil,
    unshifted: UInt32 = 0,
    keyCode: UInt16 = 0
) -> KeybindKeyEvent {
    var state = KeyModifierState()
    state.shift = mods.contains(.shift)
    state.ctrl = mods.contains(.ctrl)
    state.alt = mods.contains(.alt)
    state.superKey = mods.contains(.superKey)
    return KeybindKeyEvent(
        key: key,
        mods: state,
        utf8: utf8,
        unshiftedCodepoint: unshifted,
        keyCode: keyCode
    )
}

private func parseIssues(_ text: String) -> (GuiConfig, [ConfigDiagnostic]) {
    let result = GuiConfig.parseWithDiagnostics(text: text, file: "/tmp/keybind-test.conf")
    return (result.config, result.diagnostics)
}

final class KeybindParsingTests: XCTestCase {
    func testDefaultKeybindsMatchCurrentGuiShortcuts() {
        let config = GuiConfig()
        XCTAssertFalse(config.keybinds.isEmpty)
        for (spec, expected) in [
            ("super+t", "new_tab"),
            ("super+n", "new_window"),
            ("super+w", "close_surface"),
            ("super+shift+w", "close_tab:this"),
            ("super+d", "new_split:right"),
            ("super+shift+d", "new_split:down"),
            ("super+[", "goto_split:previous"),
            ("super+]", "goto_split:next"),
            ("super+c", "copy_to_clipboard"),
            ("super+v", "paste_from_clipboard"),
            ("super+a", "select_all"),
            ("super+k", "clear_screen"),
            ("super+f", "start_search"),
            ("super+q", "quit"),
            ("super+=", "increase_font_size:1"),
            ("super+plus", "increase_font_size:1"),
            ("super+-", "decrease_font_size:1"),
            ("super+0", "reset_font_size"),
            ("super+,", "open_config"),
            ("super+shift+,", "reload_config"),
            ("super+shift+p", "toggle_command_palette"),
            ("super+shift+space", "toggle_quick_terminal"),
            ("super+shift+enter", "toggle_split_zoom"),
            ("super+ctrl+=", "equalize_splits"),
            ("super+1", "goto_tab:1"),
            ("super+8", "goto_tab:8"),
            ("super+g", "navigate_search:next"),
            ("super+shift+g", "navigate_search:previous"),
            ("super+e", "search_selection"),
        ] {
            let leaf = config.keybinds.leaf(at: spec)
            XCTAssertEqual(leaf?.actions.map(\.canonical), [expected], "binding \(spec)")
        }

        // Escape and super+shift+f are performable so they only consume while
        // a search is active.
        XCTAssertEqual(config.keybinds.leaf(at: "escape")?.flags.performable, true)
        XCTAssertEqual(config.keybinds.leaf(at: "super+shift+f")?.flags.performable, true)
    }

    func testTriggerModifierAliasesKeyNamesAndParameters() {
        let (config, diagnostics) = parseIssues("""
        keybind = ctrl+alt+shift+super+a=new_tab
        keybind = control+option+KeyA=new_window
        keybind = cmd+Digit1=goto_tab:1
        keybind = shift+return=new_tab
        keybind = shift+f24=new_window
        keybind = page_up=scroll_page_up
        keybind = page_down=scroll_page_down
        keybind = left=scroll_page_lines:-1
        keybind = right=scroll_page_lines:1
        keybind = home=scroll_to_row:0
        keybind = end=scroll_page_fractional:0.5
        keybind = backspace=text:\\x15
        keybind = delete=esc:d
        keybind = space=csi:A
        keybind = ctrl+shift+1=set_font_size:14.5
        keybind = ctrl+shift+2=search:hello
        keybind = ctrl+shift+3=write_selection_file:copy,vt
        keybind = ctrl+shift+4=resize_split:left,10
        keybind = ctrl+shift+5=close_tab
        keybind = ctrl+shift+6=open_config:os_open
        keybind = ctrl+shift+7=new_split
        keybind = ctrl+shift+8=copy_to_clipboard
        """)
        XCTAssertTrue(diagnostics.isEmpty, "\(diagnostics)")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+alt+shift+super+a")?.actions[0].canonical, "new_tab")
        XCTAssertEqual(config.keybinds.leaf(at: "control+option+key_a")?.actions[0].canonical, "new_window")
        XCTAssertEqual(config.keybinds.leaf(at: "super+digit_1")?.actions[0].canonical, "goto_tab:1")
        XCTAssertEqual(config.keybinds.leaf(at: "shift+enter")?.actions[0].canonical, "new_tab")
        XCTAssertEqual(config.keybinds.leaf(at: "shift+f24")?.actions[0].canonical, "new_window")
        XCTAssertEqual(config.keybinds.leaf(at: "page_up")?.actions[0].canonical, "scroll_page_up")
        XCTAssertEqual(config.keybinds.leaf(at: "left")?.actions[0].canonical, "scroll_page_lines:-1")
        XCTAssertEqual(config.keybinds.leaf(at: "home")?.actions[0].canonical, "scroll_to_row:0")
        XCTAssertEqual(config.keybinds.leaf(at: "end")?.actions[0].canonical, "scroll_page_fractional:0.5")
        let textAction = config.keybinds.leaf(at: "backspace")?.actions[0]
        XCTAssertEqual(textAction?.kind, .text)
        XCTAssertEqual(textAction?.textBytes, Data([0x15]))
        XCTAssertEqual(config.keybinds.leaf(at: "delete")?.actions[0].canonical, "esc:d")
        XCTAssertEqual(config.keybinds.leaf(at: "space")?.actions[0].canonical, "csi:A")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+1")?.actions[0].canonical, "set_font_size:14.5")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+2")?.actions[0].canonical, "search:hello")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+3")?.actions[0].canonical, "write_selection_file:copy,vt")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+4")?.actions[0].canonical, "resize_split:left,10")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+5")?.actions[0].canonical, "close_tab:this")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+6")?.actions[0].canonical, "open_config_file")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+7")?.actions[0].canonical, "new_split:auto")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+shift+8")?.actions[0].canonical, "copy_to_clipboard")
    }

    func testPhysicalPrefixAndLegacyPhysicalNames() {
        let (config, diagnostics) = parseIssues("""
        keybind = physical:a=new_tab
        keybind = physical:KeyB=new_window
        keybind = physical:key_c=ignore
        keybind = physical:zero=goto_tab:1
        keybind = physical:left_shift=csi:A
        keybind = physical:up=scroll_page_up
        """)
        XCTAssertTrue(diagnostics.isEmpty, "\(diagnostics)")
        let a = KeybindTrigger(mods: [], key: .physical(GHOSTTY_KEY_A))
        XCTAssertEqual(config.keybinds.leaf(at: [a])?.actions[0].canonical, "new_tab")
        let b = KeybindTrigger(mods: [], key: .physical(GHOSTTY_KEY_B))
        XCTAssertEqual(config.keybinds.leaf(at: [b])?.actions[0].canonical, "new_window")
        let c = KeybindTrigger(mods: [], key: .physical(GHOSTTY_KEY_C))
        XCTAssertEqual(config.keybinds.leaf(at: [c])?.actions[0].canonical, "ignore")
        let zero = KeybindTrigger(mods: [], key: .physical(GHOSTTY_KEY_DIGIT_0))
        XCTAssertEqual(config.keybinds.leaf(at: [zero])?.actions[0].canonical, "goto_tab:1")
        let lshift = KeybindTrigger(mods: [], key: .physical(GHOSTTY_KEY_SHIFT_LEFT))
        XCTAssertEqual(config.keybinds.leaf(at: [lshift])?.actions[0].canonical, "csi:A")
        let up = KeybindTrigger(mods: [], key: .physical(GHOSTTY_KEY_ARROW_UP))
        XCTAssertEqual(config.keybinds.leaf(at: [up])?.actions[0].canonical, "scroll_page_up")
    }

    func testQuotesCaseAndSpecialKeys() {
        let (config, diagnostics) = parseIssues("""
        keybind = "ctrl+a=csi:A B"
        keybind = KeyA=ignore
        keybind = A=ignore
        keybind = physical:left_shift=new_tab
        keybind = ==text:=
        """)
        XCTAssertTrue(diagnostics.isEmpty, "\(diagnostics)")
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+a")?.actions[0].canonical, "csi:A B")
        // Case-sensitive W3C/name form is physical; lowercase single letter is unicode.
        let physical = KeybindTrigger(mods: [], key: .physical(GHOSTTY_KEY_A))
        let unicode = KeybindTrigger(mods: [], key: .unicode(KeybindKeyNames.fold(65)))
        XCTAssertEqual(config.keybinds.leaf(at: [physical])?.actions[0].canonical, "ignore")
        XCTAssertEqual(config.keybinds.leaf(at: [unicode])?.actions[0].canonical, "ignore")
        // `==text:=` is a literal '=' trigger with a text action of '='.
        let equalsTrigger = KeybindTrigger(mods: [], key: .unicode(61))
        XCTAssertEqual(config.keybinds.leaf(at: [equalsTrigger])?.actions[0].canonical, "text:=")
    }

    func testIgnoreUnbindClearOverrideAndOrder() {
        // Later binding overwrites earlier one.
        let (overridden, _) = parseIssues("""
        keybind = ctrl+a=new_tab
        keybind = ctrl+a=new_window
        """)
        XCTAssertEqual(overridden.keybinds.leaf(at: "ctrl+a")?.actions[0].canonical, "new_window")

        // Unbind removes a binding (including a physical counterpart).
        let (unbound, diag1) = parseIssues("""
        keybind = KeyA=new_tab
        keybind = a=unbind
        """)
        XCTAssertTrue(diag1.isEmpty, "\(diag1)")
        XCTAssertNil(unbound.keybinds.leaf(at: "KeyA"))
        XCTAssertNil(unbound.keybinds.leaf(at: "key_a"))

        // Unbinding a default removes its menu shortcut too.
        let (unbindDefault, _) = parseIssues("keybind = super+t=unbind\n")
        XCTAssertNil(unbindDefault.keybinds.leaf(at: "super+t"))
        XCTAssertNil(unbindDefault.keybinds.menuShortcut(forActionID: "new_tab"))

        // clear removes everything including defaults; an empty value restores defaults.
        let (cleared, diag2) = parseIssues("keybind = clear\n")
        XCTAssertTrue(diag2.isEmpty)
        XCTAssertTrue(cleared.keybinds.isEmpty)
        let (restored, diag3) = parseIssues("keybind = clear\nkeybind =\n")
        XCTAssertTrue(diag3.isEmpty)
        XCTAssertNotNil(restored.keybinds.leaf(at: "super+t"))

        // Sequence prefix overrides an existing single binding; then a later
        // single binding clears the previously bound sequences.
        let (seq, diag4) = parseIssues("""
        keybind = ctrl+a=new_window
        keybind = ctrl+a>n=new_tab
        """)
        XCTAssertTrue(diag4.isEmpty)
        XCTAssertNil(seq.keybinds.leaf(at: "ctrl+a"))
        XCTAssertEqual(seq.keybinds.leaf(at: "ctrl+a>n")?.actions[0].canonical, "new_tab")

        let (seqCleared, diag5) = parseIssues("""
        keybind = ctrl+a>n=new_tab
        keybind = ctrl+a>t=new_window
        keybind = ctrl+a=ignore
        """)
        XCTAssertTrue(diag5.isEmpty)
        XCTAssertNil(seqCleared.keybinds.leaf(at: "ctrl+a>n"))
        XCTAssertNil(seqCleared.keybinds.leaf(at: "ctrl+a>t"))
        XCTAssertEqual(seqCleared.keybinds.leaf(at: "ctrl+a")?.actions[0].canonical, "ignore")

        // Sequence unbind only removes the addressed leaf.
        let (seqUnbind, diag6) = parseIssues("""
        keybind = ctrl+a>n=new_tab
        keybind = ctrl+a>t=new_window
        keybind = ctrl+a>n=unbind
        """)
        XCTAssertTrue(diag6.isEmpty)
        XCTAssertNil(seqUnbind.keybinds.leaf(at: "ctrl+a>n"))
        XCTAssertEqual(seqUnbind.keybinds.leaf(at: "ctrl+a>t")?.actions[0].canonical, "new_window")
    }

    func testChainActionsAndFlags() {
        let (config, diagnostics) = parseIssues("""
        keybind = ctrl+a=new_window
        keybind = chain=goto_split:left
        keybind = chain=toggle_fullscreen
        keybind = ctrl+b>n=new_tab
        keybind = chain=text:hi
        keybind = performable:unconsumed:ctrl+c=copy_to_clipboard
        keybind = all:ctrl+t=text:all
        keybind = ctrl+d>ctrl+d=ignore
        """)
        XCTAssertTrue(diagnostics.isEmpty, "\(diagnostics)")
        XCTAssertEqual(
            config.keybinds.leaf(at: "ctrl+a")?.actions.map(\.canonical),
            ["new_window", "goto_split:left", "toggle_fullscreen"]
        )
        XCTAssertEqual(
            config.keybinds.leaf(at: "ctrl+b>n")?.actions.map(\.canonical),
            ["new_tab", "text:hi"]
        )
        let flags = config.keybinds.leaf(at: "ctrl+c")?.flags
        XCTAssertEqual(flags?.performable, true)
        XCTAssertEqual(flags?.consumed, false)
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+t")?.flags.all, true)
        XCTAssertEqual(config.keybinds.leaf(at: "ctrl+d>ctrl+d")?.actions[0].kind, .ignore)
    }

    func testInvalidKeybindDiagnosticsAndKeybindIsSupported() {
        let text = """
        keybind = ctrl+ctrl+a=new_tab
        keybind = ctrl+a+b=new_tab
        keybind = ctrl+notakey=new_tab
        keybind = ctrl+a=unknown_action
        keybind = ctrl+a=set_font_size
        keybind = ctrl+a=set_font_size:abc
        keybind = ctrl+a=navigate_search:sideways
        keybind = ctrl+a=text:\\q
        keybind = ctrl+a=ignore:param
        keybind = all:all:ctrl+a=new_tab
        keybind = all:ctrl+a>n=new_tab
        keybind = noequals
        keybind = chain=new_tab
        keybind = global:ctrl+g=new_tab
        keybind = foo/ctrl+a=new_tab
        keybind = ctrl+x=undo
        keybind = ctrl+y=activate_key_table:foo
        keybind = ctrl+z=crash:main
        """
        let (config, diagnostics) = parseIssues(text)
        XCTAssertEqual(diagnostics.filter { $0.key == "keybind" }.count, diagnostics.count)
        let errors = diagnostics.filter { $0.severity == .error }
        let warnings = diagnostics.filter { $0.severity == .warning }
        XCTAssertGreaterThanOrEqual(errors.count, 12, "\(diagnostics)")
        XCTAssertGreaterThanOrEqual(warnings.count, 5, "\(diagnostics)")
        for diagnostic in diagnostics {
            XCTAssertFalse(diagnostic.message.contains("unsupported configuration key \"keybind\""), diagnostic.message)
        }
        // Global and table bindings are diagnosed and not silently installed.
        XCTAssertNil(config.keybinds.leaf(at: "ctrl+g"))
        // Unsupported actions are diagnosed and not installed.
        XCTAssertNil(config.keybinds.leaf(at: "ctrl+x"))
        XCTAssertNil(config.keybinds.leaf(at: "ctrl+y"))
        XCTAssertNil(config.keybinds.leaf(at: "ctrl+z"))
        // Default bindings remain present.
        XCTAssertNotNil(config.keybinds.leaf(at: "super+t"))
    }

    func testMacShortcutsParsesGhosttyEnumAndDefaultsToAsk() {
        let defaults = GuiConfig()
        XCTAssertEqual(defaults.macosShortcuts, .ask)

        let allow = GuiConfig.parseWithDiagnostics(text: "macos-shortcuts = allow\n")
        XCTAssertTrue(allow.diagnostics.isEmpty, "\(allow.diagnostics)")
        XCTAssertEqual(allow.config.macosShortcuts, .allow)
        let deny = GuiConfig.parseWithDiagnostics(text: "macos-shortcuts = deny\n")
        XCTAssertTrue(deny.diagnostics.isEmpty)
        XCTAssertEqual(deny.config.macosShortcuts, .deny)
        let ask = GuiConfig.parseWithDiagnostics(text: "macos-shortcuts = ask\n")
        XCTAssertTrue(ask.diagnostics.isEmpty)
        XCTAssertEqual(ask.config.macosShortcuts, .ask)

        // Ghostty 1.4's key is an enum (Shortcuts.app automation permission),
        // not a boolean; false/true are invalid values in the source.
        let invalid = GuiConfig.parseWithDiagnostics(text: "macos-shortcuts = false\n")
        XCTAssertEqual(invalid.diagnostics.count, 1)
        XCTAssertEqual(invalid.diagnostics.first?.severity, .error)
        XCTAssertEqual(invalid.diagnostics.first?.key, "macos-shortcuts")
        XCTAssertEqual(invalid.config.macosShortcuts, .ask)

        // It does not affect menu shortcuts.
        let denyConfig = GuiConfig.parseWithDiagnostics(text: "macos-shortcuts = deny\n")
        XCTAssertEqual(denyConfig.config.keybinds.menuShortcut(forActionID: "new_tab")?.keyEquivalent, "t")
    }
}

final class KeyRemapTests: XCTestCase {
    func testGenericSidedOneWayAndNonTransitiveRemaps() {
        var remaps = KeyRemapSet()
        XCTAssertNil(remaps.applyConfigValue("ctrl=super"))
        // Generic matches both sides.
        let leftCtrl = KeyModifierState(ctrl: true)
        var out = remaps.apply(to: leftCtrl)
        XCTAssertTrue(out.superKey)
        XCTAssertFalse(out.ctrl)
        let rightCtrl = KeyModifierState(ctrl: true, ctrlRight: true)
        out = remaps.apply(to: rightCtrl)
        XCTAssertTrue(out.superKey)
        XCTAssertFalse(out.ctrl)

        // One-way: super stays super.
        out = remaps.apply(to: KeyModifierState(superKey: true))
        XCTAssertTrue(out.superKey)
        XCTAssertFalse(out.ctrl)

        // Sided source only affects that side; destination side defaults left.
        var sided = KeyRemapSet()
        XCTAssertNil(sided.applyConfigValue("left_control=right_alt"))
        out = sided.apply(to: KeyModifierState(ctrl: true))
        XCTAssertTrue(out.alt)
        XCTAssertTrue(out.altRight)
        XCTAssertFalse(out.ctrl)
        out = sided.apply(to: KeyModifierState(ctrl: true, ctrlRight: true))
        XCTAssertTrue(out.ctrl)
        XCTAssertTrue(out.ctrlRight)
        XCTAssertFalse(out.alt)

        // More specific right-side mapping overrides a generic source.
        var specific = KeyRemapSet()
        XCTAssertNil(specific.applyConfigValue("ctrl=super"))
        XCTAssertNil(specific.applyConfigValue("right_ctrl=alt"))
        XCTAssertTrue(specific.apply(to: KeyModifierState(ctrl: true, ctrlRight: true)).alt)
        XCTAssertTrue(specific.apply(to: KeyModifierState(ctrl: true)).superKey)

        // Not transitive: alt -> ctrl (not super).
        var chain = KeyRemapSet()
        XCTAssertNil(chain.applyConfigValue("ctrl=super"))
        XCTAssertNil(chain.applyConfigValue("alt=ctrl"))
        out = chain.apply(to: KeyModifierState(alt: true))
        XCTAssertTrue(out.ctrl)
        XCTAssertFalse(out.superKey)

        // Empty value clears all remaps.
        XCTAssertNil(chain.applyConfigValue(""))
        XCTAssertTrue(chain.isEmpty)
        XCTAssertFalse(chain.apply(to: KeyModifierState(alt: true)).ctrl)
    }

    func testRemapAliasesAndInvalidDiagnostics() {
        var remaps = KeyRemapSet()
        XCTAssertNil(remaps.applyConfigValue("cmd=option"))
        let out = remaps.apply(to: KeyModifierState(superKey: true))
        XCTAssertTrue(out.alt)
        XCTAssertFalse(out.superKey)

        XCTAssertNil(remaps.applyConfigValue("control=command"))
        XCTAssertNil(remaps.applyConfigValue("left_shift=right_alt"))

        XCTAssertNotNil(remaps.applyConfigValue("ctrl"))
        XCTAssertNotNil(remaps.applyConfigValue("ctrl="))
        XCTAssertNotNil(remaps.applyConfigValue("=ctrl"))
        XCTAssertNotNil(remaps.applyConfigValue("foo=ctrl"))
        XCTAssertNotNil(remaps.applyConfigValue("middle_ctrl=alt"))
        // Failed parse preserves earlier entries through the diagnostic entry point.
        let backup = remaps
        let before = remaps.apply(to: KeyModifierState(superKey: true))
        XCTAssertNotNil(remaps.applyConfigValueOrDiagnostic("bogus=ctrl"))
        XCTAssertEqual(remaps, backup)
        XCTAssertEqual(remaps.apply(to: KeyModifierState(superKey: true)), before)

        let (config, diagnostics) = parseIssues("""
        key-remap = ctrl=super
        key-remap = not-a-remap
        """)
        XCTAssertEqual(config.keyRemaps.apply(to: KeyModifierState(ctrl: true)).superKey, true)
        XCTAssertEqual(diagnostics.count, 1)
        XCTAssertEqual(diagnostics.first?.severity, .error)
        XCTAssertEqual(diagnostics.first?.key, "key-remap")
    }

    @MainActor
    func testRemapAffectsKeybindMatchingAndKeyEncoding() {
        var config = GuiConfig()
        config.applyText("""
        key-remap = super=ctrl
        keybind = clear
        keybind = ctrl+a=ignore
        """)
        let event = keyEvent(keyCode: 0, characters: "a", unshifted: "a", modifiers: [.command])
        let key = KeybindKeyEvent.from(event: event, remaps: config.keyRemaps)
        XCTAssertFalse(key.mods.superKey)
        XCTAssertTrue(key.mods.ctrl)
        let dispatcher = KeybindDispatcher()
        let result = dispatcher.dispatch(event: key, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .consumed(let flush) = result {
            XCTAssertTrue(flush.isEmpty)
        } else {
            XCTFail("expected remapped super+a to match ctrl+a binding, got \(result)")
        }

        // Encoding uses the remapped modifiers too: Cmd+A becomes Ctrl+A (0x01).
        let session = GhosttySession(cols: 20, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        var sent = Data()
        session.ptyWrite = { sent.append($0) }
        let sentOK = session.encodeAndSendKey(
            key: key.key,
            mods: key.mods.ghosttyMods,
            utf8: key.utf8,
            unshiftedCodepoint: key.unshiftedCodepoint
        )
        XCTAssertTrue(sentOK)
        XCTAssertEqual(Array(sent), [0x01], "Cmd+A after key-remap super=ctrl must encode Ctrl+A")
    }

    @MainActor
    func testSidedRemapFromDeviceBits() {
        // Device-dependent bit for right-command is 0x10; left-command is 0x08.
        var config = GuiConfig()
        config.applyText("key-remap = left_super=ctrl\nkeybind = clear\nkeybind = ctrl+x=ignore\n")
        let leftEvent = keyEvent(
            keyCode: 7,
            characters: "x",
            unshifted: "x",
            modifiers: NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.command.rawValue | 0x08)
        )
        let rightEvent = keyEvent(
            keyCode: 7,
            characters: "x",
            unshifted: "x",
            modifiers: NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.command.rawValue | 0x10)
        )
        let leftKey = KeybindKeyEvent.from(event: leftEvent, remaps: config.keyRemaps)
        let rightKey = KeybindKeyEvent.from(event: rightEvent, remaps: config.keyRemaps)
        XCTAssertTrue(leftKey.mods.ctrl)
        XCTAssertFalse(leftKey.mods.superKey)
        XCTAssertTrue(rightKey.mods.superKey)
        XCTAssertFalse(rightKey.mods.ctrl)
    }
}

@MainActor
final class KeybindDispatcherTests: XCTestCase {
    private lazy var newWindowLeaf = KeybindAction.named("new_window")

    func testMatchConsumeFallthroughIgnoreAndUnconsumed() {
        var config = GuiConfig()
        config.applyText("""
        keybind = clear
        keybind = ctrl+a=ignore
        keybind = ctrl+b=new_window
        keybind = unconsumed:ctrl+c=new_tab
        keybind = performable:ctrl+d=copy_to_clipboard
        """)
        let dispatcher = KeybindDispatcher()
        let ca = dispatchEvent(key: GHOSTTY_KEY_A, mods: .ctrl, utf8: "a", unshifted: 0x61)
        let ra = dispatcher.dispatch(event: ca, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .consumed(let flush) = ra {
            XCTAssertTrue(flush.isEmpty)
        } else {
            XCTFail("ignore should consume")
        }

        let cb = dispatchEvent(key: GHOSTTY_KEY_B, mods: .ctrl, utf8: "b", unshifted: 0x62)
        let rb = dispatcher.dispatch(event: cb, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .execute(let leaf, let flush, let encode) = rb {
            XCTAssertEqual(leaf.actions[0].canonical, "new_window")
            XCTAssertTrue(flush.isEmpty)
            XCTAssertFalse(encode)
            XCTAssertTrue(leaf.flags.consumed)
        } else {
            XCTFail("expected execute")
        }

        let cc = dispatchEvent(key: GHOSTTY_KEY_C, mods: .ctrl, utf8: "c", unshifted: 0x63)
        let rc = dispatcher.dispatch(event: cc, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .execute(let leaf, let flush, let encode) = rc {
            XCTAssertEqual(leaf.actions[0].canonical, "new_tab")
            XCTAssertTrue(flush.isEmpty)
            XCTAssertTrue(encode, "unconsumed: must encode the key after the action")
        } else {
            XCTFail("expected unconsumed execute")
        }

        let cd = dispatchEvent(key: GHOSTTY_KEY_D, mods: .ctrl, utf8: "d", unshifted: 0x64)
        let denied = dispatcher.dispatch(event: cd, keybinds: config.keybinds, canPerformAction: { _ in false })
        if case .continueWithFlush(let flush) = denied {
            XCTAssertTrue(flush.isEmpty)
        } else {
            XCTFail("unperformable binding must fall through, got \(denied)")
        }
        let allowed = dispatcher.dispatch(event: cd, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .execute = allowed {
        } else {
            XCTFail("performable binding should execute when allowed")
        }

        let unbound = dispatchEvent(key: GHOSTTY_KEY_E, mods: .ctrl, utf8: "e", unshifted: 0x65)
        let none = dispatcher.dispatch(event: unbound, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .notMatched = none {
        } else {
            XCTFail("unbound key must fall through")
        }
    }

    func testSequencePrefixCancelFlushAndEndKeySequence() {
        var config = GuiConfig()
        config.applyText("""
        keybind = clear
        keybind = ctrl+a>n=new_window
        keybind = ctrl+a>escape=end_key_sequence
        """)
        let dispatcher = KeybindDispatcher()
        let ca = dispatchEvent(key: GHOSTTY_KEY_A, mods: .ctrl, utf8: "a", unshifted: 0x61)
        let first = dispatcher.dispatch(event: ca, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .consumed(let flush) = first {
            XCTAssertTrue(flush.isEmpty)
            XCTAssertTrue(dispatcher.hasPendingSequence)
        } else {
            XCTFail("leader should consume and wait")
        }

        let n = dispatchEvent(key: GHOSTTY_KEY_N, utf8: "n", unshifted: 0x6e)
        let second = dispatcher.dispatch(event: n, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .execute(let leaf, let flush, let encode) = second {
            XCTAssertEqual(leaf.actions[0].canonical, "new_window")
            XCTAssertTrue(flush.isEmpty, "consumed sequence prefix is dropped")
            XCTAssertFalse(encode)
            XCTAssertFalse(dispatcher.hasPendingSequence)
        } else {
            XCTFail("expected sequence completion")
        }

        // Cancelled sequence flushes the prefix keys for normal encoding.
        _ = dispatcher.dispatch(event: ca, keybinds: config.keybinds, canPerformAction: { _ in true })
        let z = dispatchEvent(key: GHOSTTY_KEY_Z, utf8: "z", unshifted: 0x7a)
        let cancel = dispatcher.dispatch(event: z, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .continueWithFlush(let flush) = cancel {
            XCTAssertEqual(flush, [ca])
            XCTAssertFalse(dispatcher.hasPendingSequence)
        } else {
            XCTFail("invalid sequence key should flush prefix")
        }

        // end_key_sequence consumes the escape key and flushes only the prefix.
        _ = dispatcher.dispatch(event: ca, keybinds: config.keybinds, canPerformAction: { _ in true })
        let esc = dispatchEvent(key: GHOSTTY_KEY_ESCAPE, unshifted: 0x1b)
        let end = dispatcher.dispatch(event: esc, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .consumed(let flush) = end {
            XCTAssertEqual(flush, [ca])
            XCTAssertFalse(dispatcher.hasPendingSequence)
        } else {
            XCTFail("end_key_sequence should consume and flush prefix")
        }

        // Unconsumed sequence action flushes the prefix and encodes the final key.
        var unconsumed = GuiConfig()
        unconsumed.applyText("""
        keybind = clear
        keybind = unconsumed:ctrl+a>n=new_window
        """)
        _ = dispatcher.dispatch(event: ca, keybinds: unconsumed.keybinds, canPerformAction: { _ in true })
        let un = dispatcher.dispatch(event: n, keybinds: unconsumed.keybinds, canPerformAction: { _ in true })
        if case .execute(let leaf, let flush, let encode) = un {
            XCTAssertEqual(leaf.actions[0].canonical, "new_window")
            XCTAssertEqual(flush, [ca])
            XCTAssertTrue(encode)
        } else {
            XCTFail("expected unconsumed sequence execute")
        }
    }

    func testAllPrefixAndChainedActions() {
        var config = GuiConfig()
        config.applyText("""
        keybind = clear
        keybind = all:ctrl+a=text:hi
        keybind = ctrl+b=new_tab
        keybind = chain=new_window
        """)
        let dispatcher = KeybindDispatcher()
        let ca = dispatchEvent(key: GHOSTTY_KEY_A, mods: .ctrl, utf8: "a", unshifted: 0x61)
        let result = dispatcher.dispatch(event: ca, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .execute(let leaf, let _, let encode) = result {
            XCTAssertTrue(leaf.flags.all)
            XCTAssertFalse(encode, "all: always consumes")
        } else {
            XCTFail("expected all: execute")
        }
        let cb = dispatchEvent(key: GHOSTTY_KEY_B, mods: .ctrl, utf8: "b", unshifted: 0x62)
        let chainResult = dispatcher.dispatch(event: cb, keybinds: config.keybinds, canPerformAction: { _ in true })
        if case .execute(let leaf, _, _) = chainResult {
            XCTAssertEqual(leaf.actions.map(\.canonical), ["new_tab", "new_window"])
        } else {
            XCTFail("expected chained execute")
        }
    }
}

@MainActor
final class KeybindViewAndActionTests: XCTestCase {
    private func makeView(
        _ config: GuiConfig,
        pane: TerminalPaneModel,
        actions: Box<[String]>,
        canPerform: @escaping (String) -> Bool = { _ in true }
    ) -> TerminalNSView {
        let view = TerminalNSView(pane: pane, config: config, tokens: ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false)))
        view.onAction = { actions.value.append($0) }
        view.canPerformAction = canPerform
        return view
    }

    func testKeyDownDispatchesTextUnconsumedPerformableAndReadOnly() {
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.applyText("""
        keybind = clear
        keybind = ctrl+x=text:hi
        keybind = unconsumed:ctrl+y=toggle_mouse_reporting
        keybind = performable:ctrl+z=copy_to_clipboard
        """)
        let theme = TerminalTheme.createDesign(light: false)
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }
        var output = Data()
        pane.session.ptyWrite = { output.append($0) }
        let actions = Box<[String]>([])
        let view = makeView(config, pane: pane, actions: actions, canPerform: { _ in false })

        // text: action writes bytes to the PTY and consumes the key.
        let x = keyEvent(keyCode: 7, characters: "\u{18}", unshifted: "x", modifiers: [.control])
        view.keyDown(with: x)
        XCTAssertEqual(String(decoding: output, as: UTF8.self), "hi")
        XCTAssertTrue(actions.value.isEmpty)

        // unconsumed: runs the action and still encodes the key to the PTY.
        output.removeAll()
        let y = keyEvent(keyCode: 16, characters: "\u{19}", unshifted: "y", modifiers: [.control])
        view.keyDown(with: y)
        XCTAssertEqual(actions.value, ["toggle_mouse_reporting"])
        XCTAssertEqual(Array(output), [0x19])
        actions.value = []

        // performable: not performed means the key falls through and encodes.
        output.removeAll()
        let z = keyEvent(keyCode: 6, characters: "\u{1a}", unshifted: "z", modifiers: [.control])
        view.keyDown(with: z)
        XCTAssertTrue(actions.value.isEmpty)
        XCTAssertEqual(Array(output), [0x1a])

        // A successful performable action consumes the key.
        output.removeAll()
        let view2 = makeView(config, pane: pane, actions: actions, canPerform: { _ in true })
        view2.keyDown(with: z)
        XCTAssertEqual(actions.value, ["copy_to_clipboard"])
        XCTAssertTrue(output.isEmpty)

        // Read-only suppresses text actions and input encoding.
        output.removeAll()
        pane.isReadOnly = true
        let view3 = makeView(config, pane: pane, actions: actions, canPerform: { _ in true })
        view3.keyDown(with: x)
        XCTAssertTrue(output.isEmpty)
        pane.isReadOnly = false
    }

    func testActiveImeCompositionIsNotInterruptedByKeybinds() {
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.applyText("""
        keybind = clear
        keybind = ctrl+x=text:should-not-run
        """)
        let pane = TerminalPaneModel(
            config: config,
            theme: .createDesign(light: false),
            command: "/bin/cat",
            workingDirectory: "/tmp"
        )
        defer { pane.close() }
        let actions = Box<[String]>([])
        var output = Data()
        pane.session.ptyWrite = { output.append($0) }
        let view = makeView(config, pane: pane, actions: actions)
        view.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertTrue(view.hasMarkedText())
        let x = keyEvent(keyCode: 7, characters: "\u{18}", unshifted: "x", modifiers: [.control])
        view.keyDown(with: x)
        XCTAssertTrue(actions.value.isEmpty)
        XCTAssertFalse(String(decoding: output, as: UTF8.self).contains("should-not-run"),
                       "a keybind must not run while an IME composition is active")
    }

    func testAllPrefixWritesEveryPaneAndSequenceReplayEncodesPrefix() {
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.applyText("""
        keybind = clear
        keybind = all:ctrl+x=text:ALL
        """)
        let theme = TerminalTheme.createDesign(light: false)
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }
        var output = Data()
        pane.session.ptyWrite = { output.append($0) }
        let actions = Box<[String]>([])
        let view = makeView(config, pane: pane, actions: actions)
        var allOutput = Data()
        view.writeAllPanes = { allOutput.append($0) }
        view.keyDown(with: keyEvent(keyCode: 7, characters: "\u{18}", unshifted: "x", modifiers: [.control]))
        XCTAssertEqual(String(decoding: allOutput, as: UTF8.self), "ALL")
        XCTAssertTrue(output.isEmpty, "all: action must not also write only the focused pane")
    }

    func testFontSizeSearchScrollHistorySelectionAndTitles() throws {
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.applyText("scrollback-limit = 5000000\n")
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        guard let pane = store.focusedPane else { return XCTFail("missing pane") }

        // set_font_size:<number>
        store.performAction("set_font_size:20")
        XCTAssertEqual(pane.fontSizeOverride ?? 0, 20.0, accuracy: 0.001)
        store.performAction("set_font_size:999")
        XCTAssertEqual(pane.fontSizeOverride, 255.0)
        store.performAction("set_font_size:0")
        XCTAssertEqual(pane.fontSizeOverride, 1.0)
        store.performAction("reset_font_size")
        XCTAssertNil(pane.fontSizeOverride)

        // search:<text>
        pane.session.feedVT("alpha beta gamma\r\ndelta beta\r\n")
        store.performAction("search:beta")
        XCTAssertTrue(pane.searchActive)
        XCTAssertEqual(pane.searchQuery, "beta")
        XCTAssertGreaterThan(pane.searchTotalMatches, 0)
        store.performAction("end_search")
        XCTAssertFalse(pane.searchActive)
        XCTAssertEqual(pane.searchQuery, "")

        // Scroll actions over real scrollback.
        var lines = ""
        for i in 0..<40 { lines += "scroll line \(i)\r\n" }
        pane.session.feedVT(lines)
        let bottom = try XCTUnwrap(pane.session.scrollbarState()).offset
        store.performAction("scroll_to_top")
        let top = try XCTUnwrap(pane.session.scrollbarState()).offset
        XCTAssertLessThan(top, bottom)
        store.performAction("scroll_to_row:0")
        XCTAssertEqual(try XCTUnwrap(pane.session.scrollbarState()).offset, top)
        store.performAction("scroll_page_lines:3")
        let afterLines = try XCTUnwrap(pane.session.scrollbarState()).offset
        XCTAssertEqual(Int(afterLines), Int(top) + 3)
        store.performAction("scroll_page_fractional:-0.5")
        let afterFraction = try XCTUnwrap(pane.session.scrollbarState()).offset
        let rows = Int(pane.session.rows)
        XCTAssertEqual(Int(afterFraction), max(0, Int(afterLines) - rows / 2))

        // Selection write action and formats.
        pane.session.setSelection(startCol: 0, startRow: 0, endCol: 4, endRow: 0)
        let pasteboard = NSPasteboard.general
        let previous = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            if let previous { pasteboard.setString(previous, forType: .string) }
        }
        store.performAction("write_selection_file:copy")
        let selectionPath = try XCTUnwrap(pasteboard.string(forType: .string))
        let selectionText = try String(contentsOfFile: selectionPath, encoding: .utf8)
        XCTAssertTrue(selectionText.lowercased().contains("alpha"), selectionText)

        store.performAction("write_scrollback_file:copy")
        let historyPath = try XCTUnwrap(pasteboard.string(forType: .string))
        let historyText = try String(contentsOfFile: historyPath, encoding: .utf8)
        XCTAssertTrue(historyText.contains("scroll line 0"), "scrollback must include history, not only the screen")
        XCTAssertTrue(historyText.contains("scroll line 10"))

        // write_selection_file with no selection does not overwrite the pasteboard.
        pane.session.clearSelection()
        let before = pasteboard.string(forType: .string)
        store.performAction("write_selection_file:copy")
        XCTAssertEqual(pasteboard.string(forType: .string), before)

        // Title actions.
        store.performAction("set_surface_title:Surface")
        XCTAssertEqual(pane.titleOverride, "Surface")
        store.performAction("set_surface_title:")
        XCTAssertNil(pane.titleOverride)
        guard let tab = store.activeTab else { return XCTFail("missing tab") }
        store.performAction("set_tab_title:Tab")
        XCTAssertEqual(tab.titleOverride, "Tab")
        store.performAction("set_tab_title:")
        XCTAssertNil(tab.titleOverride)
        store.performAction("set_window_title:Window")
        XCTAssertEqual(tab.windowTitleOverride, "Window")
        XCTAssertEqual(store.windowTitle(for: tab), "Window")
        store.performAction("set_window_title:")
        XCTAssertNil(tab.windowTitleOverride)

        // Extra adjustment directions are handled.
        pane.session.feedVT("hello world\r\n")
        pane.session.setSelection(startCol: 0, startRow: 0, endCol: 0, endRow: 0)
        store.performAction("adjust_selection:end_of_line")
        XCTAssertTrue(pane.session.hasSelection)
        store.performAction("adjust_selection:beginning_of_line")
        XCTAssertTrue(pane.session.hasSelection)
        store.performAction("adjust_selection:page_down")
        store.performAction("adjust_selection:page_up")
        store.performAction("adjust_selection:home")
        store.performAction("adjust_selection:end")
    }

    func testGotoWindowCloseWindowAndAllPanesActions() {
        var config = GuiConfig()
        config.command = "/bin/cat"
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let firstId = store.activeTabId
        let manager = FakeKeybindWindowManager()
        store.windowManager = manager
        let second = store.newTab(command: "/bin/cat", workingDirectory: "/tmp")
        XCTAssertEqual(store.activeTabId, second.id)
        store.performAction("goto_window:previous")
        XCTAssertEqual(store.activeTabId, firstId)
        store.performAction("goto_window:next")
        XCTAssertEqual(store.activeTabId, second.id)

        store.performActionOnAllPanes("search:hello")
        XCTAssertTrue(store.tabs.allSatisfy { tab in tab.panes.values.allSatisfy { $0.searchActive && $0.searchQuery == "hello" } })
        store.performActionOnAllPanes("clear_screen")
        store.performActionOnAllPanes("toggle_readonly")
        XCTAssertTrue(store.tabs.allSatisfy { tab in tab.panes.values.allSatisfy { $0.isReadOnly } })
        store.performActionOnAllPanes("toggle_readonly")
        XCTAssertTrue(store.tabs.allSatisfy { tab in tab.panes.values.allSatisfy { !$0.isReadOnly } })

        // close_window really closes the backing window rather than only a tab.
        let window = FakeClosableWindow()
        manager.windows[second.id] = window
        store.performAction("close_window")
        XCTAssertTrue(window.didClose)
        XCTAssertFalse(manager.detached.contains(second.id))
    }

    func testToggleVisibilityCapability() {
        let store = WorkspaceStore(config: GuiConfig())
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        XCTAssertTrue(store.canPerformAction("toggle_visibility"))
    }
}

private final class Box<T> {
    var value: T
    init(_ value: T) { self.value = value }
}

@MainActor
private final class FakeKeybindWindowManager: WorkspaceWindowManaging {
    var windows: [UUID: NSWindow] = [:]
    var detached: [UUID] = []
    func openTabWindow(for tab: TabModel, atIndex index: Int, select: Bool) {}
    func activateTabWindow(_ id: UUID) {}
    func closeTabWindow(_ id: UUID) {}
    func windowForTab(_ id: UUID) -> NSWindow? { windows[id] }
    func detachTabToNewWindow(_ id: UUID) { detached.append(id) }
}

@MainActor
private final class FakeClosableWindow: NSWindow {
    var didClose = false
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 120),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        isReleasedWhenClosed = false
    }
    override func close() {
        didClose = true
    }
}

@MainActor
final class KeybindMenuSyncTests: XCTestCase {
    private func makeMenu() -> (NSMenu, [String: NSMenuItem], NSMenuItem) {
        let menu = NSMenu()
        let items: [(String, String)] = [
            ("new_tab", "New Tab"), ("new_window", "New Window"),
            ("close_tab:this", "Close Tab"), ("close_surface", "Close Pane"),
            ("new_split:right", "Split Right"), ("goto_split:previous", "Focus Prev"),
            ("toggle_split_zoom", "Zoom Split"), ("equalize_splits", "Equalize"),
            ("increase_font_size:1", "Bigger"), ("decrease_font_size:1", "Smaller"),
            ("reset_font_size", "Reset Font"), ("copy_to_clipboard", "Copy"),
            ("paste_from_clipboard", "Paste"), ("select_all", "Select All"),
            ("start_search", "Find"), ("navigate_search:next", "Find Next"),
            ("navigate_search:previous", "Find Prev"), ("search_selection", "Find Selection"),
            ("end_search", "Hide Find"), ("clear_screen", "Clear"),
            ("toggle_quick_terminal", "Quick Terminal"), ("reload_config", "Reload"),
            ("open_config", "Settings"), ("quit", "Quit"),
            ("toggle_command_palette", "Palette"), ("goto_tab:1", "Tab 1"),
            ("resize_split:left", "Resize Left"), ("toggle_fullscreen", "Fullscreen"),
        ]
        var map: [String: NSMenuItem] = [:]
        for (action, title) in items {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menu.addItem(item)
            map[action] = item
        }
        // An unrelated system item that a keybind can override.
        let hide = NSMenuItem(title: "Hide Gui", action: nil, keyEquivalent: "h")
        hide.keyEquivalentModifierMask = [.command]
        menu.addItem(hide)
        return (menu, map, hide)
    }

    private func makeSync(_ menu: NSMenu, _ map: [String: NSMenuItem]) -> MenuShortcutSync {
        let sync = MenuShortcutSync()
        sync.reset()
        sync.attach(rootMenu: menu)
        for (action, item) in map {
            sync.register(item, action: action)
        }
        return sync
    }

    @MainActor
    func testPhysicalBackquoteUsesCurrentKeyboardLayout() {
        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: 50
        )!
        guard let expected = event.characters(byApplyingModifiers: [.command])?.lowercased(), !expected.isEmpty else {
            return XCTFail("no physical backquote layout character")
        }
        var config = GuiConfig()
        config.applyText("keybind = super+backquote=toggle_quick_terminal\n")
        XCTAssertEqual(config.keybinds.menuShortcut(forActionID: "toggle_quick_terminal")?.keyEquivalent, expected)
        XCTAssertEqual(config.keybinds.menuShortcut(forActionID: "toggle_quick_terminal")?.isPhysical, true)
    }

    func testDefaultsReflectCurrentGuiShortcuts() {
        let (menu, map, hide) = makeMenu()
        let sync = makeSync(menu, map)
        sync.sync(keybinds: GuiConfig.defaultKeybinds)

        XCTAssertEqual(map["new_tab"]?.keyEquivalent, "t")
        XCTAssertEqual(map["new_tab"]?.keyEquivalentModifierMask, [.command])
        XCTAssertEqual(map["close_tab:this"]?.keyEquivalent, "w")
        XCTAssertEqual(map["close_tab:this"]?.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertEqual(map["new_split:right"]?.keyEquivalent, "d")
        XCTAssertEqual(map["goto_split:previous"]?.keyEquivalent, "[")
        XCTAssertEqual(map["toggle_split_zoom"]?.keyEquivalent, "\r")
        XCTAssertEqual(map["toggle_split_zoom"]?.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertEqual(map["equalize_splits"]?.keyEquivalent, "=")
        XCTAssertEqual(map["equalize_splits"]?.keyEquivalentModifierMask, [.command, .control])
        XCTAssertEqual(map["increase_font_size:1"]?.keyEquivalent, "+")
        XCTAssertEqual(map["decrease_font_size:1"]?.keyEquivalent, "-")
        XCTAssertEqual(map["reset_font_size"]?.keyEquivalent, "0")
        XCTAssertEqual(map["copy_to_clipboard"]?.keyEquivalent, "c")
        XCTAssertEqual(map["paste_from_clipboard"]?.keyEquivalent, "v")
        XCTAssertEqual(map["select_all"]?.keyEquivalent, "a")
        XCTAssertEqual(map["start_search"]?.keyEquivalent, "f")
        XCTAssertEqual(map["navigate_search:next"]?.keyEquivalent, "g")
        XCTAssertEqual(map["navigate_search:previous"]?.keyEquivalent, "g")
        XCTAssertEqual(map["navigate_search:previous"]?.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertEqual(map["search_selection"]?.keyEquivalent, "e")
        // Performable end_search is not shown in the menu.
        XCTAssertEqual(map["end_search"]?.keyEquivalent, "")
        XCTAssertEqual(map["clear_screen"]?.keyEquivalent, "k")
        XCTAssertEqual(map["toggle_quick_terminal"]?.keyEquivalent, " ")
        XCTAssertEqual(map["toggle_quick_terminal"]?.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertEqual(map["reload_config"]?.keyEquivalent, ",")
        XCTAssertEqual(map["reload_config"]?.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertEqual(map["open_config"]?.keyEquivalent, ",")
        XCTAssertEqual(map["quit"]?.keyEquivalent, "q")
        XCTAssertEqual(map["toggle_command_palette"]?.keyEquivalent, "p")
        XCTAssertEqual(map["toggle_command_palette"]?.keyEquivalentModifierMask, [.command, .shift])
        XCTAssertEqual(map["goto_tab:1"]?.keyEquivalent, "1")
        XCTAssertEqual(map["resize_split:left"]?.keyEquivalent, "\u{F702}")
        XCTAssertEqual(map["resize_split:left"]?.keyEquivalentModifierMask, [.command, .control])
        XCTAssertEqual(map["toggle_fullscreen"]?.keyEquivalent, "f")
        XCTAssertEqual(map["toggle_fullscreen"]?.keyEquivalentModifierMask, [.command, .control])
        XCTAssertEqual(hide.keyEquivalent, "h")
    }

    func testOverrideUnbindPerformableSequenceConflictAndReload() {
        let (menu, map, hide) = makeMenu()
        let sync = makeSync(menu, map)
        var config = GuiConfig()
        config.applyText("""
        keybind = super+y=new_tab
        keybind = super+t=unbind
        keybind = performable:super+k=clear_screen
        keybind = super+c=unbind
        keybind = super+u>x=copy_to_clipboard
        keybind = super+h=move_tab:1
        """)
        sync.sync(keybinds: config.keybinds)
        XCTAssertEqual(map["new_tab"]?.keyEquivalent, "y")
        XCTAssertEqual(map["new_tab"]?.keyEquivalentModifierMask, [.command])
        XCTAssertEqual(map["clear_screen"]?.keyEquivalent, "")
        XCTAssertEqual(map["copy_to_clipboard"]?.keyEquivalent, "", "sequence bindings do not appear in the menu")
        XCTAssertEqual(hide.keyEquivalent, "", "a keybind claiming cmd+h clears Hide's shortcut")

        // Later binding for the same action wins for display.
        config.applyText("keybind = super+shift+y=new_tab\n")
        sync.sync(keybinds: config.keybinds)
        XCTAssertEqual(map["new_tab"]?.keyEquivalent, "y")
        XCTAssertEqual(map["new_tab"]?.keyEquivalentModifierMask, [.command, .shift])

        // Reload to defaults restores shortcuts and un-clobbers system items.
        sync.sync(keybinds: GuiConfig.defaultKeybinds)
        XCTAssertEqual(map["new_tab"]?.keyEquivalent, "t")
        XCTAssertEqual(map["new_tab"]?.keyEquivalentModifierMask, [.command])
        XCTAssertEqual(map["clear_screen"]?.keyEquivalent, "k")
        XCTAssertEqual(map["copy_to_clipboard"]?.keyEquivalent, "c")
        XCTAssertEqual(hide.keyEquivalent, "h")
    }

    func testUnbindAndMacShortcutsDoNotAffectKeyboardUse() {
        let (menu, map, _) = makeMenu()
        let sync = makeSync(menu, map)
        var config = GuiConfig()
        config.applyText("keybind = super+d=unbind\nmacos-shortcuts = deny\n")
        sync.sync(keybinds: config.keybinds)
        XCTAssertEqual(map["new_split:right"]?.keyEquivalent, "")
        XCTAssertTrue(config.keybinds.isEmpty == false)
        // macos-shortcuts only governs Shortcuts.app permission; keyboard
        // shortcuts remain in the keybind table and menu.
        XCTAssertNotNil(config.keybinds.leaf(at: "super+t"))
        XCTAssertEqual(menu.items.first(where: { $0.title == "New Tab" })?.keyEquivalent, "t")
    }
}

import AppKit
import Foundation
import GuiCoreFFI

// MARK: - Modifiers

/// The four bindable modifier keys, without side or lock information.
public struct KeybindModifiers: OptionSet, Hashable, Sendable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let shift = KeybindModifiers(rawValue: 1 << 0)
    public static let ctrl = KeybindModifiers(rawValue: 1 << 1)
    public static let alt = KeybindModifiers(rawValue: 1 << 2)
    public static let superKey = KeybindModifiers(rawValue: 1 << 3)

    public var ghosttyMods: GhosttyMods {
        var m: GhosttyMods = 0
        if contains(.shift) { m |= GhosttyMods(GHOSTTY_MODS_SHIFT) }
        if contains(.ctrl) { m |= GhosttyMods(GHOSTTY_MODS_CTRL) }
        if contains(.alt) { m |= GhosttyMods(GHOSTTY_MODS_ALT) }
        if contains(.superKey) { m |= GhosttyMods(GHOSTTY_MODS_SUPER) }
        return m
    }

    public var nsFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if contains(.shift) { flags.insert(.shift) }
        if contains(.ctrl) { flags.insert(.control) }
        if contains(.alt) { flags.insert(.option) }
        if contains(.superKey) { flags.insert(.command) }
        return flags
    }

    public var formatted: String {
        var out = ""
        if contains(.superKey) { out += "super+" }
        if contains(.ctrl) { out += "ctrl+" }
        if contains(.alt) { out += "alt+" }
        if contains(.shift) { out += "shift+" }
        return out
    }
}

/// A complete modifier state, including lock keys and the side of each
/// modifier. The side is only known when the platform event provides the
/// device-dependent flag bits; otherwise the left side is assumed, matching
/// Ghostty's `Mods.Side` default.
public struct KeyModifierState: Equatable, Hashable, Sendable {
    public var shift: Bool = false
    public var ctrl: Bool = false
    public var alt: Bool = false
    public var superKey: Bool = false
    public var capsLock: Bool = false
    public var numLock: Bool = false
    public var shiftRight: Bool = false
    public var ctrlRight: Bool = false
    public var altRight: Bool = false
    public var superRight: Bool = false

    public init() {}

    public init(
        shift: Bool = false,
        ctrl: Bool = false,
        alt: Bool = false,
        superKey: Bool = false,
        capsLock: Bool = false,
        numLock: Bool = false,
        shiftRight: Bool = false,
        ctrlRight: Bool = false,
        altRight: Bool = false,
        superRight: Bool = false
    ) {
        self.shift = shift
        self.ctrl = ctrl
        self.alt = alt
        self.superKey = superKey
        self.capsLock = capsLock
        self.numLock = numLock
        self.shiftRight = shiftRight
        self.ctrlRight = ctrlRight
        self.altRight = altRight
        self.superRight = superRight
    }

    // Device-dependent modifier bits from IOKit's ev_keymap.h
    // (NX_DEVICEL*KEYMASK / NX_DEVICER*KEYMASK). NSEvent.ModifierFlags raw
    // values carry these on real hardware events.
    private enum DeviceBits {
        static let leftShift: UInt = 0x0000_0002
        static let rightShift: UInt = 0x0000_0004
        static let leftCtrl: UInt = 0x0000_0001
        static let rightCtrl: UInt = 0x0000_2000
        static let leftAlt: UInt = 0x0000_0020
        static let rightAlt: UInt = 0x0000_0040
        static let leftSuper: UInt = 0x0000_0008
        static let rightSuper: UInt = 0x0000_0010
    }

    public static func from(rawFlags: UInt, capsLock: Bool = false, numLock: Bool = false) -> KeyModifierState {
        func has(_ mask: UInt) -> Bool { rawFlags & mask != 0 }
        var state = KeyModifierState()
        state.shift = has(DeviceBits.leftShift) || has(DeviceBits.rightShift) || has(NSEvent.ModifierFlags.shift.rawValue)
        state.ctrl = has(DeviceBits.leftCtrl) || has(DeviceBits.rightCtrl) || has(NSEvent.ModifierFlags.control.rawValue)
        state.alt = has(DeviceBits.leftAlt) || has(DeviceBits.rightAlt) || has(NSEvent.ModifierFlags.option.rawValue)
        state.superKey = has(DeviceBits.leftSuper) || has(DeviceBits.rightSuper) || has(NSEvent.ModifierFlags.command.rawValue)
        state.capsLock = capsLock
        state.numLock = numLock
        state.shiftRight = has(DeviceBits.rightShift)
        state.ctrlRight = has(DeviceBits.rightCtrl)
        state.altRight = has(DeviceBits.rightAlt)
        state.superRight = has(DeviceBits.rightSuper)
        return state
    }

    public static func from(event: NSEvent) -> KeyModifierState {
        let flags = event.modifierFlags
        var raw = flags.rawValue
        // Some synthetic or forwarded keyDown events carry the modifier bits
        // on the underlying CGEvent but not on the NSEvent flags. Merge the
        // device-dependent bits when the NSEvent lacks them.
        if let cgRaw = event.cgEvent?.flags.rawValue {
            raw |= UInt(truncatingIfNeeded: cgRaw)
        }
        return from(
            rawFlags: raw,
            capsLock: flags.contains(.capsLock),
            numLock: flags.contains(.numericPad)
        )
    }

    public var bindingModifiers: KeybindModifiers {
        var mods: KeybindModifiers = []
        if shift { mods.insert(.shift) }
        if ctrl { mods.insert(.ctrl) }
        if alt { mods.insert(.alt) }
        if superKey { mods.insert(.superKey) }
        return mods
    }

    public var nsFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if shift { flags.insert(.shift) }
        if ctrl { flags.insert(.control) }
        if alt { flags.insert(.option) }
        if superKey { flags.insert(.command) }
        if capsLock { flags.insert(.capsLock) }
        if numLock { flags.insert(.numericPad) }
        return flags
    }

    public var ghosttyMods: GhosttyMods {
        var m: GhosttyMods = 0
        if shift {
            m |= GhosttyMods(GHOSTTY_MODS_SHIFT)
            if shiftRight { m |= GhosttyMods(GHOSTTY_MODS_SHIFT_SIDE) }
        }
        if ctrl {
            m |= GhosttyMods(GHOSTTY_MODS_CTRL)
            if ctrlRight { m |= GhosttyMods(GHOSTTY_MODS_CTRL_SIDE) }
        }
        if alt {
            m |= GhosttyMods(GHOSTTY_MODS_ALT)
            if altRight { m |= GhosttyMods(GHOSTTY_MODS_ALT_SIDE) }
        }
        if superKey {
            m |= GhosttyMods(GHOSTTY_MODS_SUPER)
            if superRight { m |= GhosttyMods(GHOSTTY_MODS_SUPER_SIDE) }
        }
        if capsLock { m |= GhosttyMods(GHOSTTY_MODS_CAPS_LOCK) }
        if numLock { m |= GhosttyMods(GHOSTTY_MODS_NUM_LOCK) }
        return m
    }
}

// MARK: - Key remapping (`key-remap`)

/// `key-remap` configuration. One-way, non-transitive modifier remapping that
/// applies to both keybind matching and key encoding.
public struct KeyRemapSet: Equatable, Sendable {
    private var entries: [CoreKeyRemapEntryDTO] = []

    public init() {}

    public var isEmpty: Bool { entries.isEmpty }

    /// Clears all remaps. Equivalent to `key-remap =`.
    public mutating func reset() {
        entries.removeAll()
    }

    /// Parses one `from=to` value. Returns a diagnostic message on failure.
    public mutating func applyConfigValue(_ rawValue: String) -> String? {
        guard let result = CoreKeybindBridge.keyRemapApplyConfig(entries: entries, raw: rawValue) else {
            return "invalid key-remap \"\(rawValue)\": parser unavailable"
        }
        if let error = result.error {
            return error
        }
        entries = result.entries
        return nil
    }

    /// Applies the first matching remap exactly once (remaps are not
    /// transitive).
    public func apply(to state: KeyModifierState) -> KeyModifierState {
        guard !entries.isEmpty else { return state }
        return CoreKeybindBridge.keyRemapApply(entries: entries, state: state)
    }

    /// Parses and applies in one call, preserving the old set on failure.
    public mutating func applyConfigValueOrDiagnostic(_ rawValue: String) -> String? {
        let backup = self
        if let error = applyConfigValue(rawValue) {
            self = backup
            return error
        }
        return nil
    }
}

// MARK: - Keys, triggers, actions

public enum KeybindTriggerKey: Hashable, Sendable {
    case physical(GhosttyKey)
    case unicode(UInt32)
    case catchAll

    public var isPhysical: Bool {
        if case .physical = self { return true }
        return false
    }
}

public struct KeybindTrigger: Hashable, Sendable {
    public var mods: KeybindModifiers
    public var key: KeybindTriggerKey

    public init(mods: KeybindModifiers, key: KeybindTriggerKey) {
        self.mods = mods
        self.key = key
    }

    public var formatted: String {
        let modsPrefix = mods.formatted
        let keyText: String
        switch key {
        case .physical(let k):
            keyText = KeybindKeyNames.ghosttyName(for: k) ?? "unknown_key"
        case .unicode(let cp):
            if let scalar = UnicodeScalar(cp) {
                keyText = String(Character(scalar))
            } else {
                keyText = String(format: "U+%04X", cp)
            }
        case .catchAll:
            keyText = "catch_all"
        }
        return modsPrefix + keyText
    }
}

public struct KeybindFlags: Equatable, Hashable, Sendable {
    public var consumed: Bool = true
    public var all: Bool = false
    public var global: Bool = false
    public var performable: Bool = false

    public init(consumed: Bool = true, all: Bool = false, global: Bool = false, performable: Bool = false) {
        self.consumed = consumed
        self.all = all
        self.global = global
        self.performable = performable
    }
}

public struct KeybindAction: Equatable, Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case ignore
        case unbind
        case text
        case csi
        case esc
        case named
    }

    public let kind: Kind
    /// For `.named`, the action name. For specials, the kind's name.
    public let name: String
    /// Normalized parameter (for `.text`, the raw parameter text; decoded
    /// bytes are in `textBytes`).
    public let parameter: String?
    public let textBytes: Data?

    public init(kind: Kind, name: String, parameter: String?, textBytes: Data? = nil) {
        self.kind = kind
        self.name = name
        self.parameter = parameter
        self.textBytes = textBytes
    }

    public static let ignore = KeybindAction(kind: .ignore, name: "ignore", parameter: nil)
    public static let unbind = KeybindAction(kind: .unbind, name: "unbind", parameter: nil)

    public static func text(_ raw: String, bytes: Data) -> KeybindAction {
        KeybindAction(kind: .text, name: "text", parameter: raw, textBytes: bytes)
    }

    public static func csi(_ param: String) -> KeybindAction {
        KeybindAction(kind: .csi, name: "csi", parameter: param)
    }

    public static func esc(_ param: String) -> KeybindAction {
        KeybindAction(kind: .esc, name: "esc", parameter: param)
    }

    public static func named(_ name: String, parameter: String? = nil) -> KeybindAction {
        KeybindAction(kind: .named, name: name, parameter: parameter)
    }

    public var canonical: String {
        if let parameter {
            return "\(name):\(parameter)"
        }
        return name
    }

    /// Whether this action targets the terminal surface and can be repeated
    /// across all panes by the `all:` prefix.
    public var isPerSurface: Bool {
        guard kind == .named else { return true }
        switch name {
        case "copy_to_clipboard", "paste_from_clipboard", "paste_from_selection",
             "copy_url_to_clipboard", "copy_title_to_clipboard",
             "increase_font_size", "decrease_font_size", "reset_font_size", "set_font_size",
             "search", "search_selection", "navigate_search", "start_search", "end_search",
             "clear_screen", "select_all", "scroll_to_top", "scroll_to_bottom",
             "scroll_to_selection", "scroll_to_row", "scroll_page_up", "scroll_page_down",
             "scroll_page_fractional", "scroll_page_lines", "adjust_selection",
             "jump_to_prompt", "write_scrollback_file", "write_screen_file",
             "write_selection_file", "toggle_readonly", "toggle_mouse_reporting",
             "set_surface_title", "reset":
            return true
        default:
            return false
        }
    }

    /// Menu shortcut lookup compares semantic actions; e.g. `set_font_size:14`
    /// and `set_font_size:14.0` are the same. The Gui catalog also uses some
    /// shorter ids (`resize_split:left`) for the same enum action.
    public func matchesMenuAction(_ actionID: String) -> Bool {
        guard kind == .named else { return false }
        if canonical == actionID { return true }
        let parts = actionID.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard let idName = parts.first.map(String.init) else { return false }
        let idParam: String? = parts.count > 1 ? String(parts[1]) : nil
        guard name == idName else { return false }
        if name == "resize_split", let p = parameter, let idParam {
            return p.split(separator: ",").first.map(String.init) == idParam
        }
        if name.hasPrefix("write_"), let p = parameter {
            let idNormalized = KeybindActionNormalization.writeCanonical(name: name, parameter: idParam)
            let selfNormalized = "\(name):\(p)"
            return idNormalized == selfNormalized
        }
        if let p = parameter, let idParam {
            if let a = Double(p), let b = Double(idParam), a == b {
                return true
            }
        }
        return false
    }
}

public struct KeybindLeaf: Equatable, Sendable {
    public var actions: [KeybindAction]
    public var flags: KeybindFlags
    /// Monotonic insertion order, used for menu shortcut selection (the most
    /// recently added binding for an action wins, like Ghostty's reverse map).
    public var order: UInt64

    public init(actions: [KeybindAction], flags: KeybindFlags = KeybindFlags(), order: UInt64 = 0) {
        self.actions = actions
        self.flags = flags
        self.order = order
    }
}

// MARK: - Diagnostics

public struct KeybindIssue: Equatable, Error, Sendable {
    public var severity: ConfigDiagnosticSeverity
    public var message: String

    public init(severity: ConfigDiagnosticSeverity, message: String) {
        self.severity = severity
        self.message = message
    }

    public static func error(_ message: String) -> KeybindIssue {
        KeybindIssue(severity: .error, message: message)
    }

    public static func warning(_ message: String) -> KeybindIssue {
        KeybindIssue(severity: .warning, message: message)
    }
}

// MARK: - Key names

public enum KeybindKeyNames {
    public static func ghosttyName(for key: GhosttyKey) -> String? {
        CoreKeybindBridge.keyName(for: key)
    }

    public static func parseKey(_ part: String) -> KeybindTriggerKey? {
        CoreKeybindBridge.parseKey(part)
    }

    public static func fold(_ codepoint: UInt32) -> UInt32 {
        CoreKeybindBridge.fold(codepoint)
    }

    public static func w3cName(for key: GhosttyKey) -> String? {
        CoreKeybindBridge.w3cName(for: key)
    }

    /// ASCII character produced by a writing-system key on the US layout.
    public static func usLayoutCharacter(for key: GhosttyKey) -> String? {
        let codepoint = CoreKeybindBridge.usLayoutCodepoint(for: key)
        guard codepoint != 0, let scalar = UnicodeScalar(codepoint) else { return nil }
        return String(Character(scalar))
    }
}

// MARK: - Action normalization

private enum KeybindActionNormalization {
    static func writeCanonical(name: String, parameter: String?) -> String {
        guard let parameter else { return name }
        let parts = parameter.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        let mode = parts.first ?? parameter
        let format = parts.count > 1 ? parts[1] : "plain"
        if format == "plain" {
            return "\(name):\(mode)"
        }
        return "\(name):\(mode),\(format)"
    }
}

// MARK: - Keybind set

public struct KeybindNode: Equatable, Sendable {
    public var children: [KeybindTrigger: KeybindNode] = [:]
    public var leaf: KeybindLeaf?

    public init() {}
}

public enum KeybindMatch {
    case none
    case leaf(KeybindLeaf)
    case leader(KeybindNode, KeybindTrigger)
}

public struct KeybindSet: Equatable, Sendable {
    public var root = KeybindNode()
    private var nextOrder: UInt64 = 1
    private var chainTarget: [KeybindTrigger]?

    public init() {}

    public static func == (lhs: KeybindSet, rhs: KeybindSet) -> Bool {
        lhs.root == rhs.root
    }

    public var isEmpty: Bool {
        root.children.isEmpty && root.leaf == nil
    }

    public mutating func clear() {
        root = KeybindNode()
        chainTarget = nil
    }

    public func leaf(at triggers: [KeybindTrigger]) -> KeybindLeaf? {
        var node = root
        for trigger in triggers {
            guard let child = node.children[trigger] else { return nil }
            node = child
        }
        return node.leaf
    }

    /// Returns a leaf at the exact trigger path, used by tests.
    public func leaf(at string: String, separator: String = ">") -> KeybindLeaf? {
        guard let parsed = Self.parseTriggers(string, separator: separator) else { return nil }
        return leaf(at: parsed)
    }

    private mutating func insert(triggers: [KeybindTrigger], leaf: KeybindLeaf) {
        root.insert(sequence: triggers[...], leaf: leaf)
        chainTarget = triggers
    }

    private func coreStateDTO() -> CoreKeybindStateDTO {
        let leaves = allLeaves().map { path, leaf in
            CoreKeybindLeafDTO(triggers: path, leaf: leaf)
        }
        return CoreKeybindStateDTO(
            leaves: leaves,
            nextOrder: nextOrder,
            chainTarget: chainTarget?.map(CoreKeybindTriggerDTO.init)
        )
    }

    private mutating func load(core state: CoreKeybindStateDTO) {
        root = KeybindNode()
        for leaf in state.leaves {
            let parsedTriggers = leaf.triggers.compactMap(\.trigger)
            guard parsedTriggers.count == leaf.triggers.count, let parsedLeaf = leaf.leaf else { continue }
            root.insert(sequence: parsedTriggers[...], leaf: parsedLeaf)
        }
        nextOrder = state.nextOrder
        chainTarget = state.chainTarget?.compactMap(\.trigger)
    }

    // MARK: Parsing

    public static func parseTriggers(_ input: String, separator: String = ">") -> [KeybindTrigger]? {
        CoreKeybindBridge.parseTriggers(input, separator: separator)
    }

    public static func parseTrigger(_ input: String) -> KeybindTrigger? {
        CoreKeybindBridge.parseTrigger(input)
    }

    /// Applies one `keybind = ...` line, returning diagnostics. The line is
    /// applied to the current set (default keybinds start out installed).
    public mutating func applyConfigValue(_ rawValue: String) -> [KeybindIssue] {
        guard let result = CoreKeybindBridge.applyConfig(state: coreStateDTO(), raw: rawValue) else {
            return []
        }
        load(core: result.state)
        return result.issues.map(\.issue)
    }

    // MARK: Lookup

    /// Looks up an event in the root set (or a sequence's child node).
    public func match(_ event: KeybindKeyEvent, in node: KeybindNode) -> KeybindMatch {
        let mods = event.mods.bindingModifiers
        func trigger(_ mods: KeybindModifiers, _ key: KeybindTriggerKey) -> KeybindTrigger {
            KeybindTrigger(mods: mods, key: key)
        }
        var candidates: [KeybindTrigger] = []
        candidates.append(trigger(mods, .physical(event.key)))
        if let utf8 = event.utf8, let cp = KeybindKeyEvent.singleCodepoint(utf8) {
            candidates.append(trigger(mods, .unicode(KeybindKeyNames.fold(cp))))
        }
        if event.unshiftedCodepoint != 0 {
            candidates.append(trigger(mods, .unicode(KeybindKeyNames.fold(event.unshiftedCodepoint))))
        }
        candidates.append(trigger(mods, .catchAll))
        if !mods.isEmpty {
            candidates.append(trigger([], .catchAll))
        }
        for candidate in candidates {
            guard let child = node.children[candidate] else { continue }
            if let leaf = child.leaf {
                return .leaf(leaf)
            }
            if !child.children.isEmpty {
                return .leader(child, candidate)
            }
        }
        return .none
    }

    // MARK: Menu / reverse lookup

    public struct MenuShortcut: Equatable, Sendable {
        public let keyEquivalent: String
        public let modifiers: KeybindModifiers
        public let isPhysical: Bool
    }

    public func allLeaves() -> [(triggers: [KeybindTrigger], leaf: KeybindLeaf)] {
        var result: [([KeybindTrigger], KeybindLeaf)] = []
        func walk(_ node: KeybindNode, path: [KeybindTrigger]) {
            for (trigger, child) in node.children {
                let nextPath = path + [trigger]
                if let leaf = child.leaf {
                    result.append((nextPath, leaf))
                } else {
                    walk(child, path: nextPath)
                }
            }
        }
        walk(root, path: [])
        return result
    }

    /// Selects the menu shortcut for an action. Following Ghostty's reverse
    /// map, sequences, chained actions, performable bindings and global/all
    /// bindings are excluded; the most recently added remaining binding wins.
    public func menuShortcut(forActionID actionID: String) -> MenuShortcut? {
        let leaves = allLeaves()
        var best: (KeybindTrigger, KeybindLeaf)?
        for (triggers, leaf) in leaves {
            guard triggers.count == 1, let trigger = triggers.first else { continue }
            guard !leaf.flags.performable, !leaf.flags.global, !leaf.flags.all else { continue }
            guard leaf.actions.count == 1 else { continue }
            guard leaf.actions[0].matchesMenuAction(actionID) else { continue }
            if let current = best {
                if leaf.order > current.1.order { best = (trigger, leaf) }
            } else {
                best = (trigger, leaf)
            }
        }
        guard let best else { return nil }
        return Self.menuShortcut(for: best.0, action: best.1.actions[0])
    }

    /// Every menu-displayable shortcut in the set, regardless of whether a
    /// menu item is registered for its action. Used to clear conflicting
    /// system menu shortcuts (e.g. Hide's Cmd+H) when a keybind claims them.
    public func allMenuShortcuts() -> [MenuShortcut] {
        var result: [MenuShortcut] = []
        for (triggers, leaf) in allLeaves() {
            guard triggers.count == 1, let trigger = triggers.first else { continue }
            guard !leaf.flags.performable, !leaf.flags.global, !leaf.flags.all else { continue }
            guard leaf.actions.count == 1 else { continue }
            guard let shortcut = Self.menuShortcut(for: trigger, action: leaf.actions[0]) else { continue }
            result.append(shortcut)
        }
        return result
    }

    public static func menuShortcut(for trigger: KeybindTrigger, action: KeybindAction) -> MenuShortcut? {
        guard let keyEquivalent = menuKeyEquivalent(for: trigger.key, modifiers: trigger.mods) else { return nil }
        return MenuShortcut(
            keyEquivalent: keyEquivalent,
            modifiers: trigger.mods,
            isPhysical: trigger.key.isPhysical
        )
    }

    public static func menuKeyEquivalent(
        for key: KeybindTriggerKey,
        modifiers: KeybindModifiers = []
    ) -> String? {
        switch key {
        case .catchAll:
            return nil
        case .unicode(let cp):
            guard let scalar = UnicodeScalar(cp) else { return nil }
            if scalar.value < 0x20 || scalar.value == 0x7F { return nil }
            if scalar.value >= 0xF700 && scalar.value <= 0xF8FF { return nil }
            return String(Character(scalar))
        case .physical(let k):
            if let special = specialKeyEquivalent(k) { return special }
            guard let fallback = KeybindKeyNames.usLayoutCharacter(for: k) else { return nil }
            // Command selects the layout's ASCII/command table, matching
            // Ghostty's MenuShortcutManager (physical backquote test).
            let layoutMods: NSEvent.ModifierFlags = modifiers.contains(.superKey) ? [.command] : []
            if Thread.isMainThread {
                if let char = MainActor.assumeIsolated({ layoutCharacter(for: k, modifiers: layoutMods) }) {
                    return String(char).lowercased()
                }
            }
            return fallback
        }
    }

    private static func specialKeyEquivalent(_ key: GhosttyKey) -> String? {
        switch key {
        case GHOSTTY_KEY_ARROW_UP: return "\u{F700}"
        case GHOSTTY_KEY_ARROW_DOWN: return "\u{F701}"
        case GHOSTTY_KEY_ARROW_LEFT: return "\u{F702}"
        case GHOSTTY_KEY_ARROW_RIGHT: return "\u{F703}"
        case GHOSTTY_KEY_HOME: return "\u{F729}"
        case GHOSTTY_KEY_END: return "\u{F72B}"
        case GHOSTTY_KEY_DELETE: return "\u{F728}"
        case GHOSTTY_KEY_PAGE_UP: return "\u{F72C}"
        case GHOSTTY_KEY_PAGE_DOWN: return "\u{F72D}"
        case GHOSTTY_KEY_ESCAPE: return "\u{1B}"
        case GHOSTTY_KEY_ENTER: return "\r"
        case GHOSTTY_KEY_TAB: return "\t"
        case GHOSTTY_KEY_BACKSPACE: return "\u{08}"
        case GHOSTTY_KEY_SPACE: return " "
        default: return nil
        }
    }

    private static let macHardwareKeyCodes: [GhosttyKey: UInt16] = [
        GHOSTTY_KEY_BACKQUOTE: 50, GHOSTTY_KEY_BACKSLASH: 42,
        GHOSTTY_KEY_BRACKET_LEFT: 33, GHOSTTY_KEY_BRACKET_RIGHT: 30,
        GHOSTTY_KEY_COMMA: 43, GHOSTTY_KEY_DIGIT_0: 29, GHOSTTY_KEY_DIGIT_1: 18,
        GHOSTTY_KEY_DIGIT_2: 19, GHOSTTY_KEY_DIGIT_3: 20, GHOSTTY_KEY_DIGIT_4: 21,
        GHOSTTY_KEY_DIGIT_5: 23, GHOSTTY_KEY_DIGIT_6: 22, GHOSTTY_KEY_DIGIT_7: 26,
        GHOSTTY_KEY_DIGIT_8: 28, GHOSTTY_KEY_DIGIT_9: 25, GHOSTTY_KEY_EQUAL: 24,
        GHOSTTY_KEY_A: 0, GHOSTTY_KEY_B: 11, GHOSTTY_KEY_C: 8, GHOSTTY_KEY_D: 2,
        GHOSTTY_KEY_E: 14, GHOSTTY_KEY_F: 3, GHOSTTY_KEY_G: 5, GHOSTTY_KEY_H: 4,
        GHOSTTY_KEY_I: 34, GHOSTTY_KEY_J: 38, GHOSTTY_KEY_K: 40, GHOSTTY_KEY_L: 37,
        GHOSTTY_KEY_M: 46, GHOSTTY_KEY_N: 45, GHOSTTY_KEY_O: 31, GHOSTTY_KEY_P: 35,
        GHOSTTY_KEY_Q: 12, GHOSTTY_KEY_R: 15, GHOSTTY_KEY_S: 1, GHOSTTY_KEY_T: 17,
        GHOSTTY_KEY_U: 32, GHOSTTY_KEY_V: 9, GHOSTTY_KEY_W: 13, GHOSTTY_KEY_X: 7,
        GHOSTTY_KEY_Y: 16, GHOSTTY_KEY_Z: 6, GHOSTTY_KEY_MINUS: 27,
        GHOSTTY_KEY_PERIOD: 47, GHOSTTY_KEY_QUOTE: 39, GHOSTTY_KEY_SEMICOLON: 41,
        GHOSTTY_KEY_SLASH: 44,
    ]

    @MainActor
    private static func layoutCharacter(for key: GhosttyKey, modifiers: NSEvent.ModifierFlags) -> Character? {
        guard let keyCode = macHardwareKeyCodes[key] else { return nil }
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: keyCode
        ) else { return nil }
        guard let result = event.characters(byApplyingModifiers: modifiers), result.count == 1 else { return nil }
        return result.first
    }

    public func menuShortcutLabel(forActionID actionID: String) -> String? {
        menuShortcut(forActionID: actionID)?.displayLabel
    }
}

private extension KeybindNode {
    mutating func insert(sequence: ArraySlice<KeybindTrigger>, leaf: KeybindLeaf) {
        guard let first = sequence.first else {
            self.leaf = leaf
            self.children.removeAll()
            return
        }
        var child = children[first] ?? KeybindNode()
        if sequence.count == 1 {
            child.leaf = leaf
            child.children.removeAll()
        } else {
            if child.leaf != nil {
                child.leaf = nil
            }
            child.insert(sequence: sequence.dropFirst(), leaf: leaf)
        }
        children[first] = child
    }

    mutating func remove(sequence: ArraySlice<KeybindTrigger>) -> Bool {
        guard let first = sequence.first else {
            let had = leaf != nil || !children.isEmpty
            leaf = nil
            children.removeAll()
            return had
        }
        guard var child = children[first] else { return false }
        let removed: Bool
        if sequence.count == 1 {
            removed = child.leaf != nil || !child.children.isEmpty
            child.leaf = nil
            child.children.removeAll()
        } else {
            removed = child.remove(sequence: sequence.dropFirst())
        }
        if child.leaf == nil && child.children.isEmpty {
            children.removeValue(forKey: first)
        } else {
            children[first] = child
        }
        return removed
    }

    mutating func updateLeaf(sequence: ArraySlice<KeybindTrigger>, leaf: KeybindLeaf) {
        guard let first = sequence.first else {
            self.leaf = leaf
            return
        }
        guard var child = children[first] else { return }
        if sequence.count == 1 {
            child.leaf = leaf
        } else {
            child.updateLeaf(sequence: sequence.dropFirst(), leaf: leaf)
        }
        children[first] = child
    }
}

public extension KeybindSet.MenuShortcut {
    var displayLabel: String {
        var out = ""
        if modifiers.contains(.superKey) { out += "⌘" }
        if modifiers.contains(.shift) { out += "⇧" }
        if modifiers.contains(.alt) { out += "⌥" }
        if modifiers.contains(.ctrl) { out += "⌃" }
        out += Self.label(for: keyEquivalent)
        return out
    }

    private static func label(for key: String) -> String {
        switch key {
        case "\r": return "↩"
        case "\t": return "⇥"
        case "\u{1B}": return "⎋"
        case "\u{08}": return "⌫"
        case "\u{F728}": return "⌦"
        case "\u{F700}": return "↑"
        case "\u{F701}": return "↓"
        case "\u{F702}": return "←"
        case "\u{F703}": return "→"
        case "\u{F729}": return "↖"
        case "\u{F72B}": return "↘"
        case "\u{F72C}": return "⇞"
        case "\u{F72D}": return "⇟"
        case " ": return "Space"
        default: return key.uppercased()
        }
    }
}

// MARK: - Default keybinds

public extension KeybindSet {
    /// Defaults preserve the Gui menu/keyboard behavior while adding the
    /// standard search/focus bindings that back the new menu items.
    static func defaults() -> KeybindSet {
        var set = KeybindSet()
        guard let result = CoreKeybindBridge.applyConfig(state: nil, raw: "") else { return set }
        set.load(core: result.state)
        return set
    }
}

// MARK: - NSEvent helpers

/// A key press reduced to the data keybind matching and key encoding need.
public struct KeybindKeyEvent: Equatable, Sendable {
    public let key: GhosttyKey
    public let mods: KeyModifierState
    public let utf8: String?
    public let unshiftedCodepoint: UInt32
    public let isRepeat: Bool
    public let keyCode: UInt16
    public let characters: String?

    public init(
        key: GhosttyKey,
        mods: KeyModifierState,
        utf8: String?,
        unshiftedCodepoint: UInt32,
        isRepeat: Bool = false,
        keyCode: UInt16 = 0,
        characters: String? = nil
    ) {
        self.key = key
        self.mods = mods
        self.utf8 = utf8
        self.unshiftedCodepoint = unshiftedCodepoint
        self.isRepeat = isRepeat
        self.keyCode = keyCode
        self.characters = characters
    }

    public static func singleCodepoint(_ string: String) -> UInt32? {
        guard !string.isEmpty else { return nil }
        let scalars = string.unicodeScalars
        guard scalars.count == 1, let first = scalars.first else { return nil }
        return first.value
    }

    /// Builds a key event from an AppKit keyDown event after applying the
    /// configured modifier remaps. This is the single place both keybind
    /// matching and PTY encoding get their modifiers from.
    public static func from(event: NSEvent, remaps: KeyRemapSet) -> KeybindKeyEvent {
        let raw = KeyModifierState.from(event: event)
        let mods = remaps.apply(to: raw)
        let key = KeybindMacKeyMap.ghosttyKey(from: event.keyCode)

        let unshifted: UInt32
        if let chars = event.characters(byApplyingModifiers: []),
           let scalar = chars.unicodeScalars.first
        {
            unshifted = scalar.value
        } else if let chars = event.charactersIgnoringModifiers, let scalar = chars.unicodeScalars.first {
            unshifted = scalar.value
        } else {
            unshifted = 0
        }

        let characters = event.characters
        let utf8: String?
        if let characters, characters.count == 1, let scalar = characters.unicodeScalars.first {
            if scalar.value < 0x20 {
                let flags = mods.nsFlags.subtracting(.control)
                utf8 = event.characters(byApplyingModifiers: flags)
            } else if scalar.value >= 0xF700 && scalar.value <= 0xF8FF {
                utf8 = nil
            } else {
                utf8 = characters
            }
        } else {
            utf8 = characters
        }

        return KeybindKeyEvent(
            key: key,
            mods: mods,
            utf8: utf8,
            unshiftedCodepoint: unshifted,
            isRepeat: event.isARepeat,
            keyCode: event.keyCode,
            characters: characters
        )
    }
}

/// macOS hardware key code -> Ghostty key mapping, shared by the canvas view
/// and the keybind parser/tests.
public enum KeybindMacKeyMap {
    public static func ghosttyKey(from keyCode: UInt16) -> GhosttyKey {
        switch keyCode {
        case 0: return GHOSTTY_KEY_A
        case 1: return GHOSTTY_KEY_S
        case 2: return GHOSTTY_KEY_D
        case 3: return GHOSTTY_KEY_F
        case 4: return GHOSTTY_KEY_H
        case 5: return GHOSTTY_KEY_G
        case 6: return GHOSTTY_KEY_Z
        case 7: return GHOSTTY_KEY_X
        case 8: return GHOSTTY_KEY_C
        case 9: return GHOSTTY_KEY_V
        case 11: return GHOSTTY_KEY_B
        case 12: return GHOSTTY_KEY_Q
        case 13: return GHOSTTY_KEY_W
        case 14: return GHOSTTY_KEY_E
        case 15: return GHOSTTY_KEY_R
        case 16: return GHOSTTY_KEY_Y
        case 17: return GHOSTTY_KEY_T
        case 18: return GHOSTTY_KEY_DIGIT_1
        case 19: return GHOSTTY_KEY_DIGIT_2
        case 20: return GHOSTTY_KEY_DIGIT_3
        case 21: return GHOSTTY_KEY_DIGIT_4
        case 22: return GHOSTTY_KEY_DIGIT_6
        case 23: return GHOSTTY_KEY_DIGIT_5
        case 24: return GHOSTTY_KEY_EQUAL
        case 25: return GHOSTTY_KEY_DIGIT_9
        case 26: return GHOSTTY_KEY_DIGIT_7
        case 27: return GHOSTTY_KEY_MINUS
        case 28: return GHOSTTY_KEY_DIGIT_8
        case 29: return GHOSTTY_KEY_DIGIT_0
        case 30: return GHOSTTY_KEY_BRACKET_RIGHT
        case 31: return GHOSTTY_KEY_O
        case 32: return GHOSTTY_KEY_U
        case 33: return GHOSTTY_KEY_BRACKET_LEFT
        case 34: return GHOSTTY_KEY_I
        case 35: return GHOSTTY_KEY_P
        case 36: return GHOSTTY_KEY_ENTER
        case 37: return GHOSTTY_KEY_L
        case 38: return GHOSTTY_KEY_J
        case 39: return GHOSTTY_KEY_QUOTE
        case 40: return GHOSTTY_KEY_K
        case 41: return GHOSTTY_KEY_SEMICOLON
        case 42: return GHOSTTY_KEY_BACKSLASH
        case 43: return GHOSTTY_KEY_COMMA
        case 44: return GHOSTTY_KEY_SLASH
        case 45: return GHOSTTY_KEY_N
        case 46: return GHOSTTY_KEY_M
        case 47: return GHOSTTY_KEY_PERIOD
        case 48: return GHOSTTY_KEY_TAB
        case 49: return GHOSTTY_KEY_SPACE
        case 50: return GHOSTTY_KEY_BACKQUOTE
        case 51: return GHOSTTY_KEY_BACKSPACE
        case 53: return GHOSTTY_KEY_ESCAPE
        case 76: return GHOSTTY_KEY_NUMPAD_ENTER
        case 96: return GHOSTTY_KEY_F5
        case 97: return GHOSTTY_KEY_F6
        case 98: return GHOSTTY_KEY_F7
        case 99: return GHOSTTY_KEY_F3
        case 100: return GHOSTTY_KEY_F8
        case 101: return GHOSTTY_KEY_F9
        case 103: return GHOSTTY_KEY_F11
        case 109: return GHOSTTY_KEY_F10
        case 111: return GHOSTTY_KEY_F12
        case 115: return GHOSTTY_KEY_HOME
        case 116: return GHOSTTY_KEY_PAGE_UP
        case 117: return GHOSTTY_KEY_DELETE
        case 118: return GHOSTTY_KEY_F4
        case 119: return GHOSTTY_KEY_END
        case 120: return GHOSTTY_KEY_F2
        case 121: return GHOSTTY_KEY_PAGE_DOWN
        case 122: return GHOSTTY_KEY_F1
        case 123: return GHOSTTY_KEY_ARROW_LEFT
        case 124: return GHOSTTY_KEY_ARROW_RIGHT
        case 125: return GHOSTTY_KEY_ARROW_DOWN
        case 126: return GHOSTTY_KEY_ARROW_UP
        default: return GHOSTTY_KEY_UNIDENTIFIED
        }
    }
}

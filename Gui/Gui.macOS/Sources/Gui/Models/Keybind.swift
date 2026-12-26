import AppKit
import Foundation
import GhosttyVt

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

/// A single modifier key plus its side, used by the remap table.
private enum RemapModifier: String, CaseIterable, Hashable {
    case shift
    case ctrl
    case alt
    case superKey = "super"

    static func parse(_ token: String) -> RemapModifier? {
        switch token {
        case "shift": return .shift
        case "ctrl", "control": return .ctrl
        case "alt", "opt", "option": return .alt
        case "super", "cmd", "command": return .superKey
        default: return nil
        }
    }
}

private enum RemapSide: String, Hashable {
    case left
    case right
}

private struct RemapSlot: Hashable {
    var modifier: RemapModifier
    var side: RemapSide

    var stateBitPath: WritableKeyPath<KeyModifierState, Bool> {
        switch modifier {
        case .shift: return \.shift
        case .ctrl: return \.ctrl
        case .alt: return \.alt
        case .superKey: return \.superKey
        }
    }

    var sideBitPath: WritableKeyPath<KeyModifierState, Bool> {
        switch modifier {
        case .shift: return \.shiftRight
        case .ctrl: return \.ctrlRight
        case .alt: return \.altRight
        case .superKey: return \.superRight
        }
    }
}

/// `key-remap` configuration. One-way, non-transitive modifier remapping that
/// applies to both keybind matching and key encoding.
public struct KeyRemapSet: Equatable, Sendable {
    private struct Entry: Equatable, Sendable {
        var from: RemapSlot
        var to: RemapSlot
    }

    private var entries: [Entry] = []

    public init() {}

    public var isEmpty: Bool { entries.isEmpty }

    /// Clears all remaps. Equivalent to `key-remap =`.
    public mutating func reset() {
        entries.removeAll()
    }

    /// Parses one `from=to` value. Returns a diagnostic message on failure.
    public mutating func applyConfigValue(_ rawValue: String) -> String? {
        if rawValue.isEmpty {
            reset()
            return nil
        }
        guard let eq = rawValue.firstIndex(of: "=") else {
            return "invalid key-remap \"\(rawValue)\": expected \"from=to\""
        }
        let fromRaw = String(rawValue[..<eq])
        let toRaw = String(rawValue[rawValue.index(after: eq)...])
        guard let from = Self.parseSlot(fromRaw) else {
            return "invalid key-remap \"\(rawValue)\": unknown modifier \"\(fromRaw)\""
        }
        guard let to = Self.parseSlot(toRaw) else {
            return "invalid key-remap \"\(rawValue)\": unknown modifier \"\(toRaw)\""
        }
        let toSlot = RemapSlot(modifier: to.modifier, side: to.side ?? .left)

        // A generic source applies to both sides; a sided source only to the
        // named side. The destination side defaults to left (Ghostty's Mods
        // default), or the explicit side if one was given.
        if let side = from.side {
            put(Entry(from: RemapSlot(modifier: from.modifier, side: side), to: toSlot))
        } else {
            put(Entry(from: RemapSlot(modifier: from.modifier, side: .left), to: toSlot))
            put(Entry(from: RemapSlot(modifier: from.modifier, side: .right), to: toSlot))
        }
        return nil
    }

    private mutating func put(_ entry: Entry) {
        if let index = entries.firstIndex(where: { $0.from == entry.from }) {
            entries[index] = entry
        } else {
            entries.append(entry)
        }
        sortEntries()
    }

    /// Right-sided sources must be attempted before generic/left ones,
    /// mirroring `RemapSet.finalize` in Ghostty.
    private mutating func sortEntries() {
        let right = entries.filter { $0.from.side == .right }
        let other = entries.filter { $0.from.side != .right }
        entries = right + other
    }

    private static func parseSlot(_ token: String) -> (modifier: RemapModifier, side: RemapSide?)? {
        var side: RemapSide?
        var modToken = token
        if let underscore = token.firstIndex(of: "_") {
            let sideToken = String(token[..<underscore])
            let rest = String(token[token.index(after: underscore)...])
            guard let parsedSide = RemapSide(rawValue: sideToken) else { return nil }
            side = parsedSide
            modToken = rest
        }
        guard let modifier = RemapModifier.parse(modToken) else { return nil }
        return (modifier, side)
    }

    /// Applies the first matching remap exactly once (remaps are not
    /// transitive).
    public func apply(to state: KeyModifierState) -> KeyModifierState {
        guard !entries.isEmpty else { return state }
        for entry in entries {
            guard state[keyPath: entry.from.stateBitPath] else { continue }
            let fromRight = state[keyPath: entry.from.sideBitPath]
            guard (entry.from.side == .right) == fromRight else { continue }
            var result = state
            // Clear the source modifier and its side, then set the target.
            result[keyPath: entry.from.stateBitPath] = false
            result[keyPath: entry.from.sideBitPath] = false
            result[keyPath: entry.to.stateBitPath] = true
            result[keyPath: entry.to.sideBitPath] = entry.to.side == .right
            return result
        }
        return state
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
    public static let table: [String: GhosttyKey] = [
        "backquote": GHOSTTY_KEY_BACKQUOTE,
        "backslash": GHOSTTY_KEY_BACKSLASH,
        "bracket_left": GHOSTTY_KEY_BRACKET_LEFT,
        "bracket_right": GHOSTTY_KEY_BRACKET_RIGHT,
        "comma": GHOSTTY_KEY_COMMA,
        "digit_0": GHOSTTY_KEY_DIGIT_0,
        "digit_1": GHOSTTY_KEY_DIGIT_1,
        "digit_2": GHOSTTY_KEY_DIGIT_2,
        "digit_3": GHOSTTY_KEY_DIGIT_3,
        "digit_4": GHOSTTY_KEY_DIGIT_4,
        "digit_5": GHOSTTY_KEY_DIGIT_5,
        "digit_6": GHOSTTY_KEY_DIGIT_6,
        "digit_7": GHOSTTY_KEY_DIGIT_7,
        "digit_8": GHOSTTY_KEY_DIGIT_8,
        "digit_9": GHOSTTY_KEY_DIGIT_9,
        "equal": GHOSTTY_KEY_EQUAL,
        "intl_backslash": GHOSTTY_KEY_INTL_BACKSLASH,
        "intl_ro": GHOSTTY_KEY_INTL_RO,
        "intl_yen": GHOSTTY_KEY_INTL_YEN,
        "key_a": GHOSTTY_KEY_A,
        "key_b": GHOSTTY_KEY_B,
        "key_c": GHOSTTY_KEY_C,
        "key_d": GHOSTTY_KEY_D,
        "key_e": GHOSTTY_KEY_E,
        "key_f": GHOSTTY_KEY_F,
        "key_g": GHOSTTY_KEY_G,
        "key_h": GHOSTTY_KEY_H,
        "key_i": GHOSTTY_KEY_I,
        "key_j": GHOSTTY_KEY_J,
        "key_k": GHOSTTY_KEY_K,
        "key_l": GHOSTTY_KEY_L,
        "key_m": GHOSTTY_KEY_M,
        "key_n": GHOSTTY_KEY_N,
        "key_o": GHOSTTY_KEY_O,
        "key_p": GHOSTTY_KEY_P,
        "key_q": GHOSTTY_KEY_Q,
        "key_r": GHOSTTY_KEY_R,
        "key_s": GHOSTTY_KEY_S,
        "key_t": GHOSTTY_KEY_T,
        "key_u": GHOSTTY_KEY_U,
        "key_v": GHOSTTY_KEY_V,
        "key_w": GHOSTTY_KEY_W,
        "key_x": GHOSTTY_KEY_X,
        "key_y": GHOSTTY_KEY_Y,
        "key_z": GHOSTTY_KEY_Z,
        "minus": GHOSTTY_KEY_MINUS,
        "period": GHOSTTY_KEY_PERIOD,
        "quote": GHOSTTY_KEY_QUOTE,
        "semicolon": GHOSTTY_KEY_SEMICOLON,
        "slash": GHOSTTY_KEY_SLASH,
        "alt_left": GHOSTTY_KEY_ALT_LEFT,
        "alt_right": GHOSTTY_KEY_ALT_RIGHT,
        "backspace": GHOSTTY_KEY_BACKSPACE,
        "caps_lock": GHOSTTY_KEY_CAPS_LOCK,
        "context_menu": GHOSTTY_KEY_CONTEXT_MENU,
        "control_left": GHOSTTY_KEY_CONTROL_LEFT,
        "control_right": GHOSTTY_KEY_CONTROL_RIGHT,
        "enter": GHOSTTY_KEY_ENTER,
        "meta_left": GHOSTTY_KEY_META_LEFT,
        "meta_right": GHOSTTY_KEY_META_RIGHT,
        "shift_left": GHOSTTY_KEY_SHIFT_LEFT,
        "shift_right": GHOSTTY_KEY_SHIFT_RIGHT,
        "space": GHOSTTY_KEY_SPACE,
        "tab": GHOSTTY_KEY_TAB,
        "convert": GHOSTTY_KEY_CONVERT,
        "kana_mode": GHOSTTY_KEY_KANA_MODE,
        "non_convert": GHOSTTY_KEY_NON_CONVERT,
        "delete": GHOSTTY_KEY_DELETE,
        "end": GHOSTTY_KEY_END,
        "help": GHOSTTY_KEY_HELP,
        "home": GHOSTTY_KEY_HOME,
        "insert": GHOSTTY_KEY_INSERT,
        "page_down": GHOSTTY_KEY_PAGE_DOWN,
        "page_up": GHOSTTY_KEY_PAGE_UP,
        "arrow_down": GHOSTTY_KEY_ARROW_DOWN,
        "arrow_left": GHOSTTY_KEY_ARROW_LEFT,
        "arrow_right": GHOSTTY_KEY_ARROW_RIGHT,
        "arrow_up": GHOSTTY_KEY_ARROW_UP,
        "num_lock": GHOSTTY_KEY_NUM_LOCK,
        "numpad_0": GHOSTTY_KEY_NUMPAD_0,
        "numpad_1": GHOSTTY_KEY_NUMPAD_1,
        "numpad_2": GHOSTTY_KEY_NUMPAD_2,
        "numpad_3": GHOSTTY_KEY_NUMPAD_3,
        "numpad_4": GHOSTTY_KEY_NUMPAD_4,
        "numpad_5": GHOSTTY_KEY_NUMPAD_5,
        "numpad_6": GHOSTTY_KEY_NUMPAD_6,
        "numpad_7": GHOSTTY_KEY_NUMPAD_7,
        "numpad_8": GHOSTTY_KEY_NUMPAD_8,
        "numpad_9": GHOSTTY_KEY_NUMPAD_9,
        "numpad_add": GHOSTTY_KEY_NUMPAD_ADD,
        "numpad_backspace": GHOSTTY_KEY_NUMPAD_BACKSPACE,
        "numpad_clear": GHOSTTY_KEY_NUMPAD_CLEAR,
        "numpad_clear_entry": GHOSTTY_KEY_NUMPAD_CLEAR_ENTRY,
        "numpad_comma": GHOSTTY_KEY_NUMPAD_COMMA,
        "numpad_decimal": GHOSTTY_KEY_NUMPAD_DECIMAL,
        "numpad_divide": GHOSTTY_KEY_NUMPAD_DIVIDE,
        "numpad_enter": GHOSTTY_KEY_NUMPAD_ENTER,
        "numpad_equal": GHOSTTY_KEY_NUMPAD_EQUAL,
        "numpad_memory_add": GHOSTTY_KEY_NUMPAD_MEMORY_ADD,
        "numpad_memory_clear": GHOSTTY_KEY_NUMPAD_MEMORY_CLEAR,
        "numpad_memory_recall": GHOSTTY_KEY_NUMPAD_MEMORY_RECALL,
        "numpad_memory_store": GHOSTTY_KEY_NUMPAD_MEMORY_STORE,
        "numpad_memory_subtract": GHOSTTY_KEY_NUMPAD_MEMORY_SUBTRACT,
        "numpad_multiply": GHOSTTY_KEY_NUMPAD_MULTIPLY,
        "numpad_paren_left": GHOSTTY_KEY_NUMPAD_PAREN_LEFT,
        "numpad_paren_right": GHOSTTY_KEY_NUMPAD_PAREN_RIGHT,
        "numpad_subtract": GHOSTTY_KEY_NUMPAD_SUBTRACT,
        "numpad_separator": GHOSTTY_KEY_NUMPAD_SEPARATOR,
        "numpad_up": GHOSTTY_KEY_NUMPAD_UP,
        "numpad_down": GHOSTTY_KEY_NUMPAD_DOWN,
        "numpad_right": GHOSTTY_KEY_NUMPAD_RIGHT,
        "numpad_left": GHOSTTY_KEY_NUMPAD_LEFT,
        "numpad_begin": GHOSTTY_KEY_NUMPAD_BEGIN,
        "numpad_home": GHOSTTY_KEY_NUMPAD_HOME,
        "numpad_end": GHOSTTY_KEY_NUMPAD_END,
        "numpad_insert": GHOSTTY_KEY_NUMPAD_INSERT,
        "numpad_delete": GHOSTTY_KEY_NUMPAD_DELETE,
        "numpad_page_up": GHOSTTY_KEY_NUMPAD_PAGE_UP,
        "numpad_page_down": GHOSTTY_KEY_NUMPAD_PAGE_DOWN,
        "escape": GHOSTTY_KEY_ESCAPE,
        "f1": GHOSTTY_KEY_F1,
        "f2": GHOSTTY_KEY_F2,
        "f3": GHOSTTY_KEY_F3,
        "f4": GHOSTTY_KEY_F4,
        "f5": GHOSTTY_KEY_F5,
        "f6": GHOSTTY_KEY_F6,
        "f7": GHOSTTY_KEY_F7,
        "f8": GHOSTTY_KEY_F8,
        "f9": GHOSTTY_KEY_F9,
        "f10": GHOSTTY_KEY_F10,
        "f11": GHOSTTY_KEY_F11,
        "f12": GHOSTTY_KEY_F12,
        "f13": GHOSTTY_KEY_F13,
        "f14": GHOSTTY_KEY_F14,
        "f15": GHOSTTY_KEY_F15,
        "f16": GHOSTTY_KEY_F16,
        "f17": GHOSTTY_KEY_F17,
        "f18": GHOSTTY_KEY_F18,
        "f19": GHOSTTY_KEY_F19,
        "f20": GHOSTTY_KEY_F20,
        "f21": GHOSTTY_KEY_F21,
        "f22": GHOSTTY_KEY_F22,
        "f23": GHOSTTY_KEY_F23,
        "f24": GHOSTTY_KEY_F24,
        "f25": GHOSTTY_KEY_F25,
        "fn": GHOSTTY_KEY_FN,
        "fn_lock": GHOSTTY_KEY_FN_LOCK,
        "print_screen": GHOSTTY_KEY_PRINT_SCREEN,
        "scroll_lock": GHOSTTY_KEY_SCROLL_LOCK,
        "pause": GHOSTTY_KEY_PAUSE,
        "browser_back": GHOSTTY_KEY_BROWSER_BACK,
        "browser_favorites": GHOSTTY_KEY_BROWSER_FAVORITES,
        "browser_forward": GHOSTTY_KEY_BROWSER_FORWARD,
        "browser_home": GHOSTTY_KEY_BROWSER_HOME,
        "browser_refresh": GHOSTTY_KEY_BROWSER_REFRESH,
        "browser_search": GHOSTTY_KEY_BROWSER_SEARCH,
        "browser_stop": GHOSTTY_KEY_BROWSER_STOP,
        "eject": GHOSTTY_KEY_EJECT,
        "launch_app_1": GHOSTTY_KEY_LAUNCH_APP_1,
        "launch_app_2": GHOSTTY_KEY_LAUNCH_APP_2,
        "launch_mail": GHOSTTY_KEY_LAUNCH_MAIL,
        "media_play_pause": GHOSTTY_KEY_MEDIA_PLAY_PAUSE,
        "media_select": GHOSTTY_KEY_MEDIA_SELECT,
        "media_stop": GHOSTTY_KEY_MEDIA_STOP,
        "media_track_next": GHOSTTY_KEY_MEDIA_TRACK_NEXT,
        "media_track_previous": GHOSTTY_KEY_MEDIA_TRACK_PREVIOUS,
        "power": GHOSTTY_KEY_POWER,
        "sleep": GHOSTTY_KEY_SLEEP,
        "audio_volume_down": GHOSTTY_KEY_AUDIO_VOLUME_DOWN,
        "audio_volume_mute": GHOSTTY_KEY_AUDIO_VOLUME_MUTE,
        "audio_volume_up": GHOSTTY_KEY_AUDIO_VOLUME_UP,
        "wake_up": GHOSTTY_KEY_WAKE_UP,
        "copy": GHOSTTY_KEY_COPY,
        "cut": GHOSTTY_KEY_CUT,
        "paste": GHOSTTY_KEY_PASTE,
    ]

    private static let ghosttyKeyToName: [GhosttyKey: String] = {
        var result: [GhosttyKey: String] = [:]
        for (name, key) in table {
            result[key] = name
        }
        return result
    }()

    private static let aliases: [String: GhosttyKey] = [
        "return": GHOSTTY_KEY_ENTER,
        "esc": GHOSTTY_KEY_ESCAPE,
    ]

    /// Ghostty 1.1 backward-compatible key names.
    private static let legacy: [String: KeybindTriggerKey] = {
        var map: [String: KeybindTriggerKey] = [
            "zero": .unicode(48), "one": .unicode(49), "two": .unicode(50),
            "three": .unicode(51), "four": .unicode(52), "five": .unicode(53),
            "six": .unicode(54), "seven": .unicode(55), "eight": .unicode(56),
            "nine": .unicode(57), "plus": .unicode(43), "apostrophe": .unicode(39),
            "grave_accent": .physical(GHOSTTY_KEY_BACKQUOTE),
            "left_bracket": .physical(GHOSTTY_KEY_BRACKET_LEFT),
            "right_bracket": .physical(GHOSTTY_KEY_BRACKET_RIGHT),
            "up": .physical(GHOSTTY_KEY_ARROW_UP),
            "down": .physical(GHOSTTY_KEY_ARROW_DOWN),
            "left": .physical(GHOSTTY_KEY_ARROW_LEFT),
            "right": .physical(GHOSTTY_KEY_ARROW_RIGHT),
            "kp_0": .physical(GHOSTTY_KEY_NUMPAD_0),
            "kp_1": .physical(GHOSTTY_KEY_NUMPAD_1),
            "kp_2": .physical(GHOSTTY_KEY_NUMPAD_2),
            "kp_3": .physical(GHOSTTY_KEY_NUMPAD_3),
            "kp_4": .physical(GHOSTTY_KEY_NUMPAD_4),
            "kp_5": .physical(GHOSTTY_KEY_NUMPAD_5),
            "kp_6": .physical(GHOSTTY_KEY_NUMPAD_6),
            "kp_7": .physical(GHOSTTY_KEY_NUMPAD_7),
            "kp_8": .physical(GHOSTTY_KEY_NUMPAD_8),
            "kp_9": .physical(GHOSTTY_KEY_NUMPAD_9),
            "kp_add": .physical(GHOSTTY_KEY_NUMPAD_ADD),
            "kp_subtract": .physical(GHOSTTY_KEY_NUMPAD_SUBTRACT),
            "kp_multiply": .physical(GHOSTTY_KEY_NUMPAD_MULTIPLY),
            "kp_divide": .physical(GHOSTTY_KEY_NUMPAD_DIVIDE),
            "kp_decimal": .physical(GHOSTTY_KEY_NUMPAD_DECIMAL),
            "kp_enter": .physical(GHOSTTY_KEY_NUMPAD_ENTER),
            "kp_equal": .physical(GHOSTTY_KEY_NUMPAD_EQUAL),
            "kp_separator": .physical(GHOSTTY_KEY_NUMPAD_SEPARATOR),
            "kp_left": .physical(GHOSTTY_KEY_NUMPAD_LEFT),
            "kp_right": .physical(GHOSTTY_KEY_NUMPAD_RIGHT),
            "kp_up": .physical(GHOSTTY_KEY_NUMPAD_UP),
            "kp_down": .physical(GHOSTTY_KEY_NUMPAD_DOWN),
            "kp_page_up": .physical(GHOSTTY_KEY_NUMPAD_PAGE_UP),
            "kp_page_down": .physical(GHOSTTY_KEY_NUMPAD_PAGE_DOWN),
            "kp_home": .physical(GHOSTTY_KEY_NUMPAD_HOME),
            "kp_end": .physical(GHOSTTY_KEY_NUMPAD_END),
            "kp_insert": .physical(GHOSTTY_KEY_NUMPAD_INSERT),
            "kp_delete": .physical(GHOSTTY_KEY_NUMPAD_DELETE),
            "kp_begin": .physical(GHOSTTY_KEY_NUMPAD_BEGIN),
            "left_shift": .physical(GHOSTTY_KEY_SHIFT_LEFT),
            "right_shift": .physical(GHOSTTY_KEY_SHIFT_RIGHT),
            "left_control": .physical(GHOSTTY_KEY_CONTROL_LEFT),
            "right_control": .physical(GHOSTTY_KEY_CONTROL_RIGHT),
            "left_alt": .physical(GHOSTTY_KEY_ALT_LEFT),
            "right_alt": .physical(GHOSTTY_KEY_ALT_RIGHT),
            "left_super": .physical(GHOSTTY_KEY_META_LEFT),
            "right_super": .physical(GHOSTTY_KEY_META_RIGHT),
        ]
        return map
    }()

    /// Ghostty 1.1 `physical:` legacy aliases. `physical:zero` is the physical
    /// digit key, not the Unicode character.
    private static let physicalLegacy: [String: GhosttyKey] = {
        var map: [String: GhosttyKey] = [
            "zero": GHOSTTY_KEY_DIGIT_0, "one": GHOSTTY_KEY_DIGIT_1,
            "two": GHOSTTY_KEY_DIGIT_2, "three": GHOSTTY_KEY_DIGIT_3,
            "four": GHOSTTY_KEY_DIGIT_4, "five": GHOSTTY_KEY_DIGIT_5,
            "six": GHOSTTY_KEY_DIGIT_6, "seven": GHOSTTY_KEY_DIGIT_7,
            "eight": GHOSTTY_KEY_DIGIT_8, "nine": GHOSTTY_KEY_DIGIT_9,
            "apostrophe": GHOSTTY_KEY_QUOTE,
            "grave_accent": GHOSTTY_KEY_BACKQUOTE,
            "left_bracket": GHOSTTY_KEY_BRACKET_LEFT,
            "right_bracket": GHOSTTY_KEY_BRACKET_RIGHT,
            "up": GHOSTTY_KEY_ARROW_UP, "down": GHOSTTY_KEY_ARROW_DOWN,
            "left": GHOSTTY_KEY_ARROW_LEFT, "right": GHOSTTY_KEY_ARROW_RIGHT,
            "kp_0": GHOSTTY_KEY_NUMPAD_0, "kp_1": GHOSTTY_KEY_NUMPAD_1,
            "kp_2": GHOSTTY_KEY_NUMPAD_2, "kp_3": GHOSTTY_KEY_NUMPAD_3,
            "kp_4": GHOSTTY_KEY_NUMPAD_4, "kp_5": GHOSTTY_KEY_NUMPAD_5,
            "kp_6": GHOSTTY_KEY_NUMPAD_6, "kp_7": GHOSTTY_KEY_NUMPAD_7,
            "kp_8": GHOSTTY_KEY_NUMPAD_8, "kp_9": GHOSTTY_KEY_NUMPAD_9,
            "kp_add": GHOSTTY_KEY_NUMPAD_ADD,
            "kp_subtract": GHOSTTY_KEY_NUMPAD_SUBTRACT,
            "kp_multiply": GHOSTTY_KEY_NUMPAD_MULTIPLY,
            "kp_divide": GHOSTTY_KEY_NUMPAD_DIVIDE,
            "kp_decimal": GHOSTTY_KEY_NUMPAD_DECIMAL,
            "kp_enter": GHOSTTY_KEY_NUMPAD_ENTER,
            "kp_equal": GHOSTTY_KEY_NUMPAD_EQUAL,
            "kp_separator": GHOSTTY_KEY_NUMPAD_SEPARATOR,
            "kp_left": GHOSTTY_KEY_NUMPAD_LEFT, "kp_right": GHOSTTY_KEY_NUMPAD_RIGHT,
            "kp_up": GHOSTTY_KEY_NUMPAD_UP, "kp_down": GHOSTTY_KEY_NUMPAD_DOWN,
            "kp_page_up": GHOSTTY_KEY_NUMPAD_PAGE_UP,
            "kp_page_down": GHOSTTY_KEY_NUMPAD_PAGE_DOWN,
            "kp_home": GHOSTTY_KEY_NUMPAD_HOME, "kp_end": GHOSTTY_KEY_NUMPAD_END,
            "kp_insert": GHOSTTY_KEY_NUMPAD_INSERT, "kp_delete": GHOSTTY_KEY_NUMPAD_DELETE,
            "kp_begin": GHOSTTY_KEY_NUMPAD_BEGIN,
            "left_shift": GHOSTTY_KEY_SHIFT_LEFT, "right_shift": GHOSTTY_KEY_SHIFT_RIGHT,
            "left_control": GHOSTTY_KEY_CONTROL_LEFT, "right_control": GHOSTTY_KEY_CONTROL_RIGHT,
            "left_alt": GHOSTTY_KEY_ALT_LEFT, "right_alt": GHOSTTY_KEY_ALT_RIGHT,
            "left_super": GHOSTTY_KEY_META_LEFT, "right_super": GHOSTTY_KEY_META_RIGHT,
        ]
        return map
    }()

    private static let characterToPhysicalKey: [String: GhosttyKey] = {
        var result: [String: GhosttyKey] = [:]
        for (key, char) in usLayoutCharacters {
            result[char.lowercased()] = key
        }
        return result
    }()

    public static func ghosttyName(for key: GhosttyKey) -> String? {
        ghosttyKeyToName[key]
    }

    /// Resolves a key token the way `Binding.Trigger.parse` does:
    /// enum name, one Unicode scalar, W3C code, catch_all, legacy alias.
    public static func parseKey(_ part: String) -> KeybindTriggerKey? {
        if part.isEmpty {
            return .unicode(43) // literal '+'
        }
        if part.hasPrefix("physical:") {
            let rest = String(part.dropFirst("physical:".count))
            if let key = physicalLegacy[rest] { return .physical(key) }
            if let key = table[rest] ?? aliases[rest] { return .physical(key) }
            if let key = fromW3C(rest) { return .physical(key) }
            if let key = characterToPhysicalKey[rest.lowercased()] { return .physical(key) }
            return nil
        }
        let lower = part.lowercased()
        if let key = table[part] ?? aliases[part] {
            return .physical(key)
        }
        if let key = fromW3C(part) {
            return .physical(key)
        }
        if let legacyKey = legacy[part] {
            return legacyKey
        }
        if part == "catch_all" {
            return .catchAll
        }
        // A single Unicode scalar is a unicode trigger. Do this after named
        // keys/W3C lookups so `A` is Unicode but `KeyA`/`key_a` are physical.
        let scalars = part.unicodeScalars
        if scalars.count == 1, let scalar = scalars.first {
            return .unicode(fold(scalar.value))
        }
        // Some W3C all-lowercase names are valid when lowercased directly.
        if let key = table[lower] {
            return .physical(key)
        }
        return nil
    }

    private static func fromW3C(_ code: String) -> GhosttyKey? {
        if let key = table[code.lowercased()] { return key }
        // Convert FooBar -> foo_bar; capitals and digits after the first
        // character trigger underscores.
        var out = ""
        for (index, scalar) in code.unicodeScalars.enumerated() {
            let v = scalar.value
            if v >= 97 && v <= 122 { // a-z
                out.unicodeScalars.append(scalar)
            } else if (v >= 65 && v <= 90) || (v >= 48 && v <= 57) { // A-Z, 0-9
                if index > 0 { out.append("_") }
                let lower = v >= 65 && v <= 90 ? v + 32 : v
                if let s = UnicodeScalar(lower) { out.unicodeScalars.append(s) }
            } else {
                return nil
            }
        }
        return table[out]
    }

    public static func fold(_ codepoint: UInt32) -> UInt32 {
        if codepoint >= 65 && codepoint <= 90 { return codepoint + 32 }
        guard let scalar = UnicodeScalar(codepoint) else { return codepoint }
        let lower = String(Character(scalar)).lowercased()
        let scalars = lower.unicodeScalars
        if scalars.count == 1, let first = scalars.first {
            return first.value
        }
        return codepoint
    }

    /// W3C physical key names for GhosttyKey values, used for diagnostics
    /// and for testing round-trips.
    public static func w3cName(for key: GhosttyKey) -> String? {
        guard let snake = ghosttyKeyToName[key] else { return nil }
        var out = ""
        var uppercaseNext = true
        for ch in snake {
            if ch == "_" {
                uppercaseNext = true
                continue
            }
            if uppercaseNext {
                out += String(ch).uppercased()
                uppercaseNext = false
            } else {
                out += String(ch)
            }
        }
        return out
    }

    /// The ASCII character produced by a writing-system physical key on a
    /// standard US layout. Used as a fallback when the keyboard layout API
    /// is unavailable or called off the main thread.
    public static let usLayoutCharacters: [GhosttyKey: String] = [
        GHOSTTY_KEY_BACKQUOTE: "`", GHOSTTY_KEY_BACKSLASH: "\\",
        GHOSTTY_KEY_BRACKET_LEFT: "[", GHOSTTY_KEY_BRACKET_RIGHT: "]",
        GHOSTTY_KEY_COMMA: ",", GHOSTTY_KEY_DIGIT_0: "0", GHOSTTY_KEY_DIGIT_1: "1",
        GHOSTTY_KEY_DIGIT_2: "2", GHOSTTY_KEY_DIGIT_3: "3", GHOSTTY_KEY_DIGIT_4: "4",
        GHOSTTY_KEY_DIGIT_5: "5", GHOSTTY_KEY_DIGIT_6: "6", GHOSTTY_KEY_DIGIT_7: "7",
        GHOSTTY_KEY_DIGIT_8: "8", GHOSTTY_KEY_DIGIT_9: "9", GHOSTTY_KEY_EQUAL: "=",
        GHOSTTY_KEY_A: "a", GHOSTTY_KEY_B: "b", GHOSTTY_KEY_C: "c", GHOSTTY_KEY_D: "d",
        GHOSTTY_KEY_E: "e", GHOSTTY_KEY_F: "f", GHOSTTY_KEY_G: "g", GHOSTTY_KEY_H: "h",
        GHOSTTY_KEY_I: "i", GHOSTTY_KEY_J: "j", GHOSTTY_KEY_K: "k", GHOSTTY_KEY_L: "l",
        GHOSTTY_KEY_M: "m", GHOSTTY_KEY_N: "n", GHOSTTY_KEY_O: "o", GHOSTTY_KEY_P: "p",
        GHOSTTY_KEY_Q: "q", GHOSTTY_KEY_R: "r", GHOSTTY_KEY_S: "s", GHOSTTY_KEY_T: "t",
        GHOSTTY_KEY_U: "u", GHOSTTY_KEY_V: "v", GHOSTTY_KEY_W: "w", GHOSTTY_KEY_X: "x",
        GHOSTTY_KEY_Y: "y", GHOSTTY_KEY_Z: "z", GHOSTTY_KEY_MINUS: "-",
        GHOSTTY_KEY_PERIOD: ".", GHOSTTY_KEY_QUOTE: "'", GHOSTTY_KEY_SEMICOLON: ";",
        GHOSTTY_KEY_SLASH: "/",
    ]

    public static let writingSystemKeys: Set<GhosttyKey> = Set(usLayoutCharacters.keys)
}

// MARK: - Action normalization / parsing

private enum KeybindActionNormalization {
    static func f32(_ value: Float) -> String {
        var s = String(value)
        if s.hasSuffix(".0") { s.removeLast(2) }
        return s
    }

    static func double(_ value: Double) -> String {
        if value == value.rounded(), abs(value) < 1e15 {
            return String(Int64(value))
        }
        return String(value)
    }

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

private struct KeybindActionParser {
    static let supportedVoidActions: Set<String> = [
        "reset", "paste_from_clipboard", "paste_from_selection", "copy_url_to_clipboard",
        "copy_title_to_clipboard", "reset_font_size", "search_selection", "start_search",
        "end_search", "clear_screen", "select_all", "scroll_to_top", "scroll_to_bottom",
        "scroll_to_selection", "scroll_page_up", "scroll_page_down", "new_window",
        "new_tab", "previous_tab", "next_tab", "last_tab", "move_tab_to_new_window",
        "prompt_surface_title", "prompt_tab_title", "prompt_window_title",
        "toggle_split_zoom", "toggle_readonly",
        "equalize_splits", "reset_window_size", "reload_config", "close_surface",
        "close_window", "close_all_windows", "toggle_maximize", "toggle_fullscreen",
        "toggle_window_float_on_top", "toggle_mouse_reporting", "toggle_command_palette",
        "toggle_quick_terminal", "toggle_visibility", "end_key_sequence", "quit",
        // Gui extensions (present in ActionCatalog / Windows app ids).
        "toggle_sidebar", "change_theme", "toggle_compact", "toggle_pane_header",
        "open_config_file",
    ]

    static let recognizedButUnsupported: Set<String> = [
        "undo", "redo", "inspector", "show_gtk_inspector", "show_on_screen_keyboard",
        "set_window_theme", "toggle_window_decorations", "toggle_secure_input",
        "toggle_background_opacity", "check_for_updates", "crash", "toggle_tab_overview",
        "activate_key_table", "activate_key_table_once", "deactivate_key_table",
        "deactivate_all_key_tables",
    ]

    static let voidDefaultable: [String: (invalid: String?, defaultParam: String, canonical: String)] = [
        "copy_to_clipboard": ("expected plain, vt, html, or mixed", "mixed", "copy_to_clipboard"),
        "open_config": ("expected os_open or new_window", "os_open", "open_config"),
        "close_tab": ("expected this, other, or right", "this", "close_tab:this"),
        "new_split": ("expected right, down, left, up, or auto", "auto", "new_split:auto"),
    ]

    static let enumActions: [String: (values: Set<String>, defaultValue: String?, canonicalPrefix: String?)] = [
        "navigate_search": (["previous", "next"], nil, nil),
        "goto_split": (["previous", "next", "up", "left", "down", "right", "top", "bottom"], nil, nil),
        "goto_window": (["previous", "next"], nil, nil),
        "adjust_selection": (["left", "right", "up", "down", "page_up", "page_down", "home", "end", "beginning_of_line", "end_of_line"], nil, nil),
    ]

    static let intActions: [String: (min: Int64, max: Int64, signed: Bool)] = [
        "jump_to_prompt": (-32768, 32767, true),
        "scroll_page_lines": (-32768, 32767, true),
        "move_tab": (Int64(Int.min), Int64(Int.max), true),
        "scroll_to_row": (0, Int64(Int.max), false),
        "goto_tab": (0, Int64(Int.max), false),
    ]

    static let floatActions: Set<String> = [
        "increase_font_size", "decrease_font_size", "set_font_size", "scroll_page_fractional",
    ]

    static let stringActions: Set<String> = [
        "search", "set_surface_title", "set_tab_title", "set_window_title",
    ]

    static let writeActions: Set<String> = [
        "write_screen_file", "write_scrollback_file", "write_selection_file",
    ]

    static func parse(_ input: String) -> Result<KeybindAction, KeybindIssue> {
        let colon = input.firstIndex(of: ":")
        let name = String(colon.map { input[..<$0] } ?? input[...])
        let hasParam = colon != nil
        let rawParam: String? = colon.map { String(input[input.index(after: $0)...]) }

        if name.isEmpty {
            return .failure(.error("invalid keybind action \"\(input)\": missing action name"))
        }

        switch name {
        case "ignore":
            guard !hasParam else { return .failure(.error("invalid action \"\(input)\": ignore takes no parameter")) }
            return .success(.ignore)
        case "unbind":
            guard !hasParam else { return .failure(.error("invalid action \"\(input)\": unbind takes no parameter")) }
            return .success(.unbind)
        case "text":
            guard let param = rawParam else {
                return .failure(.error("invalid action \"\(input)\": text requires a parameter"))
            }
            switch GhosttyConfigString.parseBytes(param) {
            case .success(let data):
                return .success(.text(param, bytes: data))
            case .failure:
                return .failure(.error("invalid action \"\(input)\": invalid string escape in text action"))
            }
        case "csi":
            guard let param = rawParam else {
                return .failure(.error("invalid action \"\(input)\": csi requires a parameter"))
            }
            return .success(.csi(param))
        case "esc":
            guard let param = rawParam else {
                return .failure(.error("invalid action \"\(input)\": esc requires a parameter"))
            }
            return .success(.esc(param))
        case "cursor_key":
            return .failure(.error("invalid action \"cursor_key\": cursor_key cannot be set"))
        default:
            break
        }

        if recognizedButUnsupported.contains(name) {
            if name.hasPrefix("activate_key_table") || name.hasPrefix("deactivate_") {
                return .failure(.warning("unsupported keybind action \"\(name)\": key tables are not implemented by Gui"))
            }
            return .failure(.warning("unsupported keybind action \"\(name)\": not implemented by Gui"))
        }

        if supportedVoidActions.contains(name) {
            if hasParam {
                return .failure(.error("invalid action \"\(input)\": \(name) takes no parameter"))
            }
            return .success(.named(name))
        }

        if let spec = voidDefaultable[name] {
            if let param = rawParam {
                let allowed: Set<String>
                switch name {
                case "copy_to_clipboard": allowed = ["plain", "vt", "html", "mixed"]
                case "open_config": allowed = ["os_open", "new_window"]
                case "close_tab": allowed = ["this", "other", "right"]
                case "new_split": allowed = ["right", "down", "left", "up", "auto"]
                default: allowed = []
                }
                guard allowed.contains(param) else {
                    return .failure(.error("invalid action \"\(input)\": \(spec.invalid ?? "invalid parameter")"))
                }
                if name == "copy_to_clipboard" && param == "mixed" {
                    return .success(.named(name))
                }
                if name == "open_config" && param == "os_open" {
                    // Gui's legacy `open_config` opens Settings; the explicit
                    // Ghostty `os_open` opens the config file.
                    return .success(.named("open_config_file"))
                }
                if name == "new_split" {
                    return .success(.named(name, parameter: param))
                }
                return .success(.named(name, parameter: param))
            }
            if name == "open_config" {
                return .success(.named("open_config"))
            }
            return .success(.named(spec.canonical))
        }

        if let spec = enumActions[name], let param = rawParam {
            guard spec.values.contains(param) else {
                return .failure(.error("invalid action \"\(input)\": invalid value \"\(param)\" for \(name)"))
            }
            var canonical = param
            if name == "goto_split" {
                if param == "top" { canonical = "up" }
                if param == "bottom" { canonical = "down" }
            }
            return .success(.named(name, parameter: canonical))
        }
        if enumActions[name] != nil {
            return .failure(.error("invalid action \"\(input)\": \(name) requires a parameter"))
        }

        if let spec = intActions[name], let param = rawParam {
            guard spec.signed || !param.hasPrefix("-") else {
                return .failure(.error("invalid action \"\(input)\": invalid integer \"\(param)\" for \(name)"))
            }
            guard let value = Int64(param), value >= spec.min, value <= spec.max else {
                return .failure(.error("invalid action \"\(input)\": invalid integer \"\(param)\" for \(name)"))
            }
            return .success(.named(name, parameter: String(value)))
        }
        if intActions[name] != nil {
            return .failure(.error("invalid action \"\(input)\": \(name) requires an integer parameter"))
        }

        if floatActions.contains(name), let param = rawParam {
            guard let value = Double(param), value.isFinite else {
                return .failure(.error("invalid action \"\(input)\": invalid number \"\(param)\" for \(name)"))
            }
            return .success(.named(name, parameter: KeybindActionNormalization.double(value)))
        }
        if floatActions.contains(name) {
            return .failure(.error("invalid action \"\(input)\": \(name) requires a number parameter"))
        }

        if stringActions.contains(name) {
            guard let param = rawParam else {
                return .failure(.error("invalid action \"\(input)\": \(name) requires a parameter"))
            }
            return .success(.named(name, parameter: param))
        }

        if writeActions.contains(name) {
            guard let param = rawParam else {
                return .failure(.error("invalid action \"\(input)\": \(name) requires copy, paste, or open"))
            }
            let parts = param.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 1 || parts.count == 2 else {
                return .failure(.error("invalid action \"\(input)\": too many parameters for \(name)"))
            }
            let mode = parts[0]
            let format = parts.count > 1 ? parts[1] : "plain"
            guard ["copy", "paste", "open"].contains(mode) else {
                return .failure(.error("invalid action \"\(input)\": expected copy, paste, or open"))
            }
            guard ["plain", "vt", "html"].contains(format) else {
                return .failure(.error("invalid action \"\(input)\": expected plain, vt, or html format"))
            }
            let canonical = KeybindActionNormalization.writeCanonical(name: name, parameter: param)
            let components = canonical.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            let parameterPart = components.count > 1 ? String(components[1]) : nil
            return .success(.named(name, parameter: parameterPart))
        }

        if name == "resize_split" {
            guard let param = rawParam else {
                return .failure(.error("invalid action \"\(input)\": resize_split requires a direction and amount"))
            }
            let parts = param.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            let direction = parts.first ?? ""
            guard ["up", "down", "left", "right"].contains(direction) else {
                return .failure(.error("invalid action \"\(input)\": expected up, down, left, or right"))
            }
            if parts.count == 1 {
                // Gui's ActionCatalog uses the shorter form; accept it while
                // preferring the Ghostty `direction,amount` tuple.
                return .success(.named("resize_split", parameter: direction))
            }
            guard parts.count == 2, let amount = UInt16(parts[1]) else {
                return .failure(.error("invalid action \"\(input)\": invalid resize_split amount"))
            }
            return .success(.named("resize_split", parameter: "\(direction),\(amount)"))
        }

        if name == "close_all_windows" {
            return .success(.named(name))
        }

        return .failure(.error("unknown action \"\(name)\" in keybind"))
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
    private var pendingPhysicalUnbind: Bool = false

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

    private mutating func remove(triggers: [KeybindTrigger]) -> Bool {
        root.remove(sequence: triggers[...])
    }

    // MARK: Parsing

    public static func parseTriggers(_ input: String, separator: String = ">") -> [KeybindTrigger]? {
        if input.isEmpty { return nil }
        var parts: [String] = []
        var current = ""
        for ch in input {
            if String(ch) == separator {
                parts.append(current)
                current = ""
            } else {
                current.append(ch)
            }
        }
        parts.append(current)
        var triggers: [KeybindTrigger] = []
        for part in parts {
            guard let trigger = parseTrigger(part) else { return nil }
            triggers.append(trigger)
        }
        return triggers.isEmpty ? nil : triggers
    }

    public static func parseTrigger(_ input: String) -> KeybindTrigger? {
        if input.isEmpty { return nil }
        var mods: KeybindModifiers = []
        var key: KeybindTriggerKey?
        var rem = input
        while !rem.isEmpty {
            let idx = rem.firstIndex(of: "+") ?? rem.endIndex
            let part = String(rem[..<idx])
            if idx == rem.endIndex {
                rem = ""
            } else {
                rem = String(rem[rem.index(after: idx)...])
            }
            if let mod = parseModifier(part) {
                guard !mods.contains(mod) else { return nil }
                mods.insert(mod)
                continue
            }
            guard key == nil else { return nil }
            guard let parsedKey = KeybindKeyNames.parseKey(part) else { return nil }
            key = parsedKey
        }
        guard let key else { return nil }
        return KeybindTrigger(mods: mods, key: key)
    }

    private static func parseModifier(_ token: String) -> KeybindModifiers? {
        switch token {
        case "shift": return .shift
        case "ctrl", "control": return .ctrl
        case "alt", "opt", "option": return .alt
        case "super", "cmd", "command": return .superKey
        default: return nil
        }
    }

    /// Applies one `keybind = ...` line, returning diagnostics. The line is
    /// applied to the current set (default keybinds start out installed).
    public mutating func applyConfigValue(_ rawValue: String) -> [KeybindIssue] {
        var value = rawValue.trimmingCharacters(in: .whitespaces)
        if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
            value = String(value.dropFirst().dropLast())
        }
        if value.isEmpty {
            // Ghostty: an empty value restores the default keybinds.
            self = .defaults()
            return []
        }
        if value == "clear" {
            clear()
            return []
        }

        // Key table syntax: <name>/<binding>, where '/' occurs before '=' and
        // the name has no trigger characters.
        let firstEq = value.firstIndex(of: "=") ?? value.endIndex
        let beforeEq = value[..<firstEq]
        if let slash = beforeEq.firstIndex(of: "/") {
            let tableName = String(beforeEq[..<slash])
            if !tableName.isEmpty && !tableName.contains("+") && !tableName.contains(">") {
                return [.warning("unsupported keybind key table \"\(tableName)\": key tables are not implemented by Gui")]
            }
        }

        if value.hasPrefix("chain=") {
            return applyChain(value)
        }

        var issues: [KeybindIssue] = []
        let flags: KeybindFlags
        let startIndex: Int
        switch Self.parseFlags(value) {
        case .success(let parsed):
            (flags, startIndex) = parsed
        case .failure(let issue):
            chainTarget = nil
            return [issue]
        }
        let input = String(value.dropFirst(startIndex))
        let isChainAfterFlags = input.hasPrefix("chain=")
        if isChainAfterFlags {
            return [.error("invalid keybind \"\(value)\": chain cannot be combined with prefixes")]
        }

        // Find the real '=' (ignore '=' followed by '+' or '=' which belong
        // to a trigger such as `=+ctrl` or `==text:=`).
        let inputChars = Array(input)
        var eqIndex: Int?
        var i = 0
        while i < inputChars.count {
            if inputChars[i] == "=" {
                let next: Character? = i + 1 < inputChars.count ? inputChars[i + 1] : nil
                if next == "+" || next == "=" {
                    i += 1
                    continue
                }
                eqIndex = i
                break
            }
            i += 1
        }
        guard let eqIndex else {
            return [.error("invalid keybind \"\(value)\": expected \"trigger=action\"")]
        }
        let triggerPart = String(inputChars[..<eqIndex])
        let actionPart = String(inputChars[(eqIndex + 1)...])
        guard !triggerPart.isEmpty else {
            return [.error("invalid keybind \"\(value)\": missing trigger before \"=\"")]
        }
        guard let triggers = Self.parseTriggers(triggerPart) else {
            return [.error("invalid keybind \"\(value)\": invalid trigger \"\(triggerPart)\"")]
        }
        if (flags.global || flags.all) && triggers.count > 1 {
            return [.error("invalid keybind \"\(value)\": global:/all: bindings cannot be key sequences")]
        }

        let action: KeybindAction
        switch KeybindActionParser.parse(actionPart) {
        case .success(let parsed): action = parsed
        case .failure(let issue):
            chainTarget = nil
            return [issue]
        }

        if action.kind == KeybindAction.Kind.unbind {
            removeWithPhysicalCounterpart(triggers)
            chainTarget = nil
            return []
        }

        if action.kind == .ignore && triggers.count > 1 {
            // allowed; ignore in a sequence behaves like a consuming bind
        }

        if flags.global {
            chainTarget = nil
            return [.warning("unsupported keybind \"\(value)\": global: bindings require global event monitoring, which is not implemented by Gui")]
        }
        if action.kind == .named && KeybindActionParser.recognizedButUnsupported.contains(action.name) {
            chainTarget = nil
            return [.warning("unsupported keybind action \"\(action.name)\": not implemented by Gui")]
        }

        let order = nextOrder
        nextOrder &+= 1
        let leaf = KeybindLeaf(actions: [action], flags: flags, order: order)
        insert(triggers: triggers, leaf: leaf)
        issues.append(contentsOf: [])
        return issues
    }

    private mutating func applyChain(_ value: String) -> [KeybindIssue] {
        guard let eq = value.firstIndex(of: "=") else {
            chainTarget = nil
            return [.error("invalid keybind \"\(value)\": expected \"chain=action\"")]
        }
        let actionPart = String(value[value.index(after: eq)...])
        switch KeybindActionParser.parse(actionPart) {
        case .failure(let issue):
            chainTarget = nil
            return [issue]
        case .success(let action):
            if action.kind == KeybindAction.Kind.unbind {
                chainTarget = nil
                return [.error("invalid keybind \"\(value)\": unbind cannot be chained")]
            }
            if action.kind == .named && KeybindActionParser.recognizedButUnsupported.contains(action.name) {
                chainTarget = nil
                return [.warning("unsupported keybind action \"\(action.name)\": not implemented by Gui")]
            }
            guard let target = chainTarget, var leaf = leaf(at: target) else {
                chainTarget = nil
                return [.error("invalid keybind \"\(value)\": chain has no preceding keybind")]
            }
            leaf.actions.append(action)
            let order = nextOrder
            nextOrder &+= 1
            leaf.order = order
            root.updateLeaf(sequence: target[...], leaf: leaf)
            chainTarget = target
            return []
        }
    }

    private static func parseFlags(_ raw: String) -> Result<(KeybindFlags, Int), KeybindIssue> {
        var flags = KeybindFlags()
        var consumedCount = 0
        var rest = raw
        while let colon = rest.firstIndex(of: ":") {
            let prefix = String(rest[..<colon])
            switch prefix {
            case "all":
                if flags.all { return .failure(.error("invalid keybind \"\(raw)\": duplicate all: prefix")) }
                flags.all = true
            case "global":
                if flags.global { return .failure(.error("invalid keybind \"\(raw)\": duplicate global: prefix")) }
                flags.global = true
            case "unconsumed":
                if !flags.consumed { return .failure(.error("invalid keybind \"\(raw)\": duplicate unconsumed: prefix")) }
                flags.consumed = false
            case "performable":
                if flags.performable { return .failure(.error("invalid keybind \"\(raw)\": duplicate performable: prefix")) }
                flags.performable = true
            default:
                return .success((flags, consumedCount))
            }
            consumedCount += rest[..<colon].count + 1
            rest = String(rest[rest.index(after: colon)...])
        }
        return .success((flags, consumedCount))
    }

    /// `unbind` removes both the exact trigger and its physical/unicode
    /// counterpart so `a=unbind` also unbinds `physical:KeyA`-style bindings.
    private mutating func removeWithPhysicalCounterpart(_ triggers: [KeybindTrigger]) {
        _ = remove(triggers: triggers)
        guard let last = triggers.last else { return }
        var alternate: KeybindTrigger?
        switch last.key {
        case .unicode(let cp):
            if let key = Self.physicalKey(forFoldedCodepoint: cp) {
                alternate = KeybindTrigger(mods: last.mods, key: .physical(key))
            }
        case .physical(let key):
            if let char = KeybindKeyNames.usLayoutCharacters[key], let scalar = char.unicodeScalars.first {
                alternate = KeybindTrigger(mods: last.mods, key: .unicode(KeybindKeyNames.fold(scalar.value)))
            }
        case .catchAll:
            break
        }
        if let alternate {
            var altTriggers = triggers
            altTriggers[altTriggers.count - 1] = alternate
            _ = remove(triggers: altTriggers)
        }
    }

    private static func physicalKey(forFoldedCodepoint cp: UInt32) -> GhosttyKey? {
        guard let scalar = UnicodeScalar(cp) else { return nil }
        let ch = String(Character(scalar))
        for (key, value) in KeybindKeyNames.usLayoutCharacters where value == ch {
            return key
        }
        return nil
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
            guard KeybindKeyNames.writingSystemKeys.contains(k) else { return nil }
            // Command selects the layout's ASCII/command table, matching
            // Ghostty's MenuShortcutManager (physical backquote test).
            let layoutMods: NSEvent.ModifierFlags = modifiers.contains(.superKey) ? [.command] : []
            if Thread.isMainThread {
                if let char = MainActor.assumeIsolated({ layoutCharacter(for: k, modifiers: layoutMods) }) {
                    return String(char).lowercased()
                }
            }
            return KeybindKeyNames.usLayoutCharacters[k]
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
        func bind(_ spec: String) {
            let issues = set.applyConfigValue(spec)
            assert(issues.isEmpty, "default keybind failed: \(spec) -> \(issues)")
        }

        // Current Gui menu shortcuts.
        bind("super+n=new_window")
        bind("super+t=new_tab")
        bind("super+shift+w=close_tab:this")
        bind("super+w=close_surface")
        bind("super+d=new_split:right")
        bind("super+shift+d=new_split:down")
        bind("super+[=goto_split:previous")
        bind("super+]=goto_split:next")
        bind("super+shift+enter=toggle_split_zoom")
        bind("super+ctrl+==equalize_splits")
        bind("super+==increase_font_size:1")
        bind("super+plus=increase_font_size:1")
        bind("super+-=decrease_font_size:1")
        bind("super+0=reset_font_size")
        bind("super+c=copy_to_clipboard")
        bind("super+v=paste_from_clipboard")
        bind("super+a=select_all")
        bind("super+k=clear_screen")
        bind("super+f=start_search")
        bind("super+,=open_config")
        bind("super+shift+,=reload_config")
        bind("super+shift+p=toggle_command_palette")
        bind("super+shift+space=toggle_quick_terminal")
        bind("super+q=quit")

        // Go to tab: register the physical digit as well as the unicode
        // character so non-US layouts still work; the unicode entry is last
        // so it is what the tab menu displays (matching Ghostty).
        for slot in 1...8 {
            bind("super+digit_\(slot)=goto_tab:\(slot)")
            bind("super+\(slot)=goto_tab:\(slot)")
        }

        // Search extras used by the menu.
        bind("super+g=navigate_search:next")
        bind("super+shift+g=navigate_search:previous")
        bind("super+e=search_selection")
        bind("performable:super+shift+f=end_search")
        bind("performable:escape=end_search")
        bind("performable:super+j=scroll_to_selection")

        // Viewport scrolling (Ghostty macOS defaults).
        bind("shift+home=scroll_to_top")
        bind("shift+end=scroll_to_bottom")
        bind("shift+page_up=scroll_page_up")
        bind("shift+page_down=scroll_page_down")
        bind("super+home=scroll_to_top")
        bind("super+end=scroll_to_bottom")
        bind("super+page_up=scroll_page_up")
        bind("super+page_down=scroll_page_down")
        bind("super+shift+arrow_up=jump_to_prompt:-1")
        bind("super+shift+arrow_down=jump_to_prompt:1")

        // Focus/resize directions (Ghostty macOS defaults).
        bind("super+alt+arrow_up=goto_split:up")
        bind("super+alt+arrow_down=goto_split:down")
        bind("super+alt+arrow_left=goto_split:left")
        bind("super+alt+arrow_right=goto_split:right")
        bind("super+ctrl+arrow_up=resize_split:up,10")
        bind("super+ctrl+arrow_down=resize_split:down,10")
        bind("super+ctrl+arrow_left=resize_split:left,10")
        bind("super+ctrl+arrow_right=resize_split:right,10")

        // Fullscreen (Ghostty's alternate macOS binding).
        bind("super+ctrl+f=toggle_fullscreen")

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

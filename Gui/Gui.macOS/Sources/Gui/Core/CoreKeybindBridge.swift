import Foundation
import GhosttyVt
import GuiCoreFFI

struct CoreKeybindTriggerKeyDTO: Codable {
    var kind: String
    var value: UInt32

    init(kind: String, value: UInt32) {
        self.kind = kind
        self.value = value
    }

    init(_ key: KeybindTriggerKey) {
        switch key {
        case .physical(let physical):
            kind = "physical"
            value = physical.rawValue
        case .unicode(let codepoint):
            kind = "unicode"
            value = codepoint
        case .catchAll:
            kind = "catchAll"
            value = 0
        }
    }

    var triggerKey: KeybindTriggerKey? {
        switch kind {
        case "physical": return .physical(GhosttyKey(rawValue: value))
        case "unicode": return .unicode(value)
        case "catchAll": return .catchAll
        default: return nil
        }
    }
}

struct CoreKeybindTriggerDTO: Codable {
    var mods: UInt8
    var key: CoreKeybindTriggerKeyDTO

    init(_ trigger: KeybindTrigger) {
        mods = trigger.mods.rawValue
        key = CoreKeybindTriggerKeyDTO(trigger.key)
    }

    var trigger: KeybindTrigger? {
        guard let parsed = key.triggerKey else { return nil }
        return KeybindTrigger(mods: KeybindModifiers(rawValue: mods), key: parsed)
    }
}

struct CoreKeybindActionDTO: Codable {
    var kind: String
    var name: String
    var parameter: String?
    var textBase64: String?

    init(_ action: KeybindAction) {
        kind = action.kind.rawValue
        name = action.name
        parameter = action.parameter
        textBase64 = action.textBytes?.base64EncodedString()
    }

    var action: KeybindAction? {
        guard let parsedKind = KeybindAction.Kind(rawValue: kind) else { return nil }
        let bytes = textBase64.flatMap { Data(base64Encoded: $0) }
        return KeybindAction(kind: parsedKind, name: name, parameter: parameter, textBytes: bytes)
    }
}

struct CoreKeybindFlagsDTO: Codable {
    var consumed: Bool
    var all: Bool
    var global: Bool
    var performable: Bool

    init(_ flags: KeybindFlags) {
        consumed = flags.consumed
        all = flags.all
        global = flags.global
        performable = flags.performable
    }

    var flags: KeybindFlags {
        KeybindFlags(consumed: consumed, all: all, global: global, performable: performable)
    }
}

struct CoreKeybindLeafDTO: Codable {
    var triggers: [CoreKeybindTriggerDTO]
    var actions: [CoreKeybindActionDTO]
    var flags: CoreKeybindFlagsDTO
    var order: UInt64

    init(triggers: [KeybindTrigger], leaf: KeybindLeaf) {
        self.triggers = triggers.map(CoreKeybindTriggerDTO.init)
        actions = leaf.actions.map(CoreKeybindActionDTO.init)
        flags = CoreKeybindFlagsDTO(leaf.flags)
        order = leaf.order
    }

    var leaf: KeybindLeaf? {
        let parsedTriggers = triggers.compactMap(\.trigger)
        guard parsedTriggers.count == triggers.count else { return nil }
        let parsedActions = actions.compactMap(\.action)
        guard parsedActions.count == actions.count else { return nil }
        return KeybindLeaf(actions: parsedActions, flags: flags.flags, order: order)
    }
}

struct CoreKeybindStateDTO: Codable {
    var leaves: [CoreKeybindLeafDTO]
    var nextOrder: UInt64
    var chainTarget: [CoreKeybindTriggerDTO]?
}

struct CoreKeybindIssueDTO: Codable {
    var severity: String
    var message: String

    var issue: KeybindIssue {
        KeybindIssue(severity: severity == "warning" ? .warning : .error, message: message)
    }
}

struct CoreKeybindResultDTO: Codable {
    var state: CoreKeybindStateDTO
    var issues: [CoreKeybindIssueDTO]
}

struct CoreKeybindTriggersResultDTO: Codable {
    var triggers: [CoreKeybindTriggerDTO]?
}

struct CoreKeybindKeyResultDTO: Codable {
    var key: CoreKeybindTriggerKeyDTO?
}

struct CoreKeybindTriggerResultDTO: Codable {
    var trigger: CoreKeybindTriggerDTO?
}

struct CoreKeyRemapEntryDTO: Codable, Equatable {
    var from: Int
    var fromRight: Bool
    var to: Int
    var toRight: Bool
}

struct CoreKeyRemapParseResultDTO: Codable {
    var entries: [CoreKeyRemapEntryDTO]
    var error: String?
}

enum CoreKeybindBridge {
    private static func data(
        _ body: (UnsafeMutablePointer<CChar>?, Int, UnsafeMutablePointer<Int>?) -> Int32
    ) -> Data {
        var needed = 0
        guard body(nil, 0, &needed) == 0, needed > 0 else { return Data() }
        var buffer = [CChar](repeating: 0, count: needed)
        var written = 0
        let status = buffer.withUnsafeMutableBufferPointer { out in
            body(out.baseAddress, out.count, &written)
        }
        guard status == 0 else { return Data() }
        return Data(buffer.prefix(min(written, buffer.count)).map { UInt8(bitPattern: $0) })
    }

    private static func withUtf8<T>(_ value: String?, _ body: (UnsafePointer<CChar>?, Int) -> T) -> T {
        guard let value else { return body(nil, 0) }
        let bytes = Array(value.utf8)
        if bytes.isEmpty { return body(nil, 0) }
        return bytes.withUnsafeBufferPointer { buffer in
            body(UnsafeRawPointer(buffer.baseAddress)?.assumingMemoryBound(to: CChar.self), buffer.count)
        }
    }

    static func applyConfig(state: CoreKeybindStateDTO?, raw: String) -> CoreKeybindResultDTO? {
        let stateJSON = state
            .flatMap { try? JSONEncoder().encode($0) }
            .flatMap { String(data: $0, encoding: .utf8) }
        let output = data { dst, cap, outLen in
            withUtf8(stateJSON) { statePtr, stateLen in
                withUtf8(raw) { rawPtr, rawLen in
                    gui_keybind_apply_config(statePtr, stateLen, rawPtr, rawLen, dst, cap, outLen)
                }
            }
        }
        guard !output.isEmpty else { return nil }
        return try? JSONDecoder().decode(CoreKeybindResultDTO.self, from: output)
    }

    static func parseTriggers(_ input: String, separator: String = ">") -> [KeybindTrigger]? {
        let output = data { dst, cap, outLen in
            withUtf8(input) { inputPtr, inputLen in
                withUtf8(separator) { sepPtr, sepLen in
                    gui_keybind_parse_triggers_json(inputPtr, inputLen, sepPtr, sepLen, dst, cap, outLen)
                }
            }
        }
        guard !output.isEmpty,
              let result = try? JSONDecoder().decode(CoreKeybindTriggersResultDTO.self, from: output),
              let triggers = result.triggers
        else { return nil }
        let parsed = triggers.compactMap(\.trigger)
        return parsed.count == triggers.count ? parsed : nil
    }

    static func parseTrigger(_ input: String) -> KeybindTrigger? {
        let output = data { dst, cap, outLen in
            withUtf8(input) { ptr, len in
                gui_keybind_parse_trigger_json(ptr, len, dst, cap, outLen)
            }
        }
        guard !output.isEmpty,
              let result = try? JSONDecoder().decode(CoreKeybindTriggerResultDTO.self, from: output)
        else { return nil }
        return result.trigger?.trigger
    }

    static func parseKey(_ part: String) -> KeybindTriggerKey? {
        let output = data { dst, cap, outLen in
            withUtf8(part) { ptr, len in
                gui_keybind_parse_key_json(ptr, len, dst, cap, outLen)
            }
        }
        guard !output.isEmpty,
              let result = try? JSONDecoder().decode(CoreKeybindKeyResultDTO.self, from: output)
        else { return nil }
        return result.key?.triggerKey
    }

    static func fold(_ codepoint: UInt32) -> UInt32 {
        gui_keybind_fold(codepoint)
    }

    static func keyName(for key: GhosttyKey) -> String? {
        let bytes = data { dst, cap, outLen in
            gui_keybind_key_name(Int32(truncatingIfNeeded: key.rawValue), dst, cap, outLen)
        }
        return bytes.isEmpty ? nil : String(decoding: bytes, as: UTF8.self)
    }

    static func w3cName(for key: GhosttyKey) -> String? {
        let bytes = data { dst, cap, outLen in
            gui_keybind_w3c_name(Int32(truncatingIfNeeded: key.rawValue), dst, cap, outLen)
        }
        return bytes.isEmpty ? nil : String(decoding: bytes, as: UTF8.self)
    }

    static func usLayoutCodepoint(for key: GhosttyKey) -> UInt32 {
        gui_keybind_us_layout_codepoint(Int32(truncatingIfNeeded: key.rawValue))
    }

    static func keyRemapApplyConfig(
        entries: [CoreKeyRemapEntryDTO],
        raw: String
    ) -> CoreKeyRemapParseResultDTO? {
        let entriesJSON = (try? JSONEncoder().encode(entries))
            .flatMap { String(data: $0, encoding: .utf8) }
        let output = data { dst, cap, outLen in
            withUtf8(entriesJSON) { entriesPtr, entriesLen in
                withUtf8(raw) { rawPtr, rawLen in
                    gui_keyremap_apply_config(entriesPtr, entriesLen, rawPtr, rawLen, dst, cap, outLen)
                }
            }
        }
        guard !output.isEmpty else { return nil }
        return try? JSONDecoder().decode(CoreKeyRemapParseResultDTO.self, from: output)
    }

    static func keyRemapApply(entries: [CoreKeyRemapEntryDTO], state: KeyModifierState) -> KeyModifierState {
        guard !entries.isEmpty else { return state }
        let cEntries = entries.map { entry in
            GuiKeyRemapEntry(
                from: Int32(entry.from),
                to: Int32(entry.to),
                from_right: entry.fromRight ? 1 : 0,
                to_right: entry.toRight ? 1 : 0
            )
        }
        var input = GuiKeyModState(
            shift: state.shift ? 1 : 0,
            ctrl: state.ctrl ? 1 : 0,
            alt: state.alt ? 1 : 0,
            super_key: state.superKey ? 1 : 0,
            caps_lock: state.capsLock ? 1 : 0,
            num_lock: state.numLock ? 1 : 0,
            shift_right: state.shiftRight ? 1 : 0,
            ctrl_right: state.ctrlRight ? 1 : 0,
            alt_right: state.altRight ? 1 : 0,
            super_right: state.superRight ? 1 : 0
        )
        var output = input
        cEntries.withUnsafeBufferPointer { buffer in
            gui_keyremap_apply_state(buffer.baseAddress, buffer.count, &input, &output)
        }
        return KeyModifierState(
            shift: output.shift != 0,
            ctrl: output.ctrl != 0,
            alt: output.alt != 0,
            superKey: output.super_key != 0,
            capsLock: output.caps_lock != 0,
            numLock: output.num_lock != 0,
            shiftRight: output.shift_right != 0,
            ctrlRight: output.ctrl_right != 0,
            altRight: output.alt_right != 0,
            superRight: output.super_right != 0
        )
    }
}

import Foundation

/// Outcome of feeding a key event to the keybind state machine.
public enum KeybindDispatchResult {
    /// No binding matched and no sequence was active; let the normal input
    /// path handle the event.
    case notMatched

    /// The event was consumed. `flush` holds earlier sequence keys that must
    /// be encoded to the PTY (used by `end_key_sequence`).
    case consumed(flush: [KeybindKeyEvent])

    /// A binding matched and its actions should be executed. When
    /// `encodeCurrent` is true the current key (and any `flush` prefix keys)
    /// must also be encoded after the actions run (`unconsumed:`).
    case execute(leaf: KeybindLeaf, flush: [KeybindKeyEvent], encodeCurrent: Bool)

    /// A sequence was cancelled or a `performable:` binding could not run:
    /// encode `flush` (the queued prefix keys) and then process the current
    /// event through the normal path.
    case continueWithFlush([KeybindKeyEvent])
}

/// Per-surface keybind state machine: sequence prefix tracking, `performable:`
/// checks and sequence cancellation.
@MainActor
public final class KeybindDispatcher {
    private var pendingEvents: [KeybindKeyEvent] = []
    private var pendingNode: KeybindNode?

    public init() {}

    public var hasPendingSequence: Bool {
        pendingNode != nil
    }

    public var pendingSequenceEvents: [KeybindKeyEvent] {
        pendingEvents
    }

    /// Cancels any active sequence without flushing its keys (used when the
    /// surface changes or the config reloads).
    public func reset() {
        pendingEvents.removeAll()
        pendingNode = nil
    }

    public func dispatch(
        event: KeybindKeyEvent,
        keybinds: KeybindSet,
        canPerformAction: (String) -> Bool
    ) -> KeybindDispatchResult {
        if let node = pendingNode {
            return dispatchInSequence(
                event: event,
                node: node,
                keybinds: keybinds,
                canPerformAction: canPerformAction
            )
        }

        switch keybinds.match(event, in: keybinds.root) {
        case .none:
            return .notMatched
        case .leader(let child, _):
            pendingEvents = [event]
            pendingNode = child
            return .consumed(flush: [])
        case .leaf(let leaf):
            return handleLeaf(
                leaf,
                event: event,
                pending: [],
                keybinds: keybinds,
                canPerformAction: canPerformAction
            )
        }
    }

    private func dispatchInSequence(
        event: KeybindKeyEvent,
        node: KeybindNode,
        keybinds: KeybindSet,
        canPerformAction: (String) -> Bool
    ) -> KeybindDispatchResult {
        switch keybinds.match(event, in: node) {
        case .leaf(let leaf):
            let prefix = pendingEvents
            pendingEvents.removeAll()
            pendingNode = nil
            return handleLeaf(
                leaf,
                event: event,
                pending: prefix,
                keybinds: keybinds,
                canPerformAction: canPerformAction
            )
        case .leader(let child, _):
            pendingEvents.append(event)
            pendingNode = child
            return .consumed(flush: [])
        case .none:
            let prefix = pendingEvents
            pendingEvents.removeAll()
            pendingNode = nil
            // Ghostty: if a catch_all=ignore binding exists and an unbound key
            // is pressed mid-sequence, drop the whole sequence.
            if keybinds.catchAllIsIgnore {
                return .consumed(flush: [])
            }
            return .continueWithFlush(prefix)
        }
    }

    private func handleLeaf(
        _ leaf: KeybindLeaf,
        event: KeybindKeyEvent,
        pending: [KeybindKeyEvent],
        keybinds: KeybindSet,
        canPerformAction: (String) -> Bool
    ) -> KeybindDispatchResult {
        // `ignore` black-holes the input; queued sequence keys are dropped.
        if leaf.actions.contains(where: { $0.kind == .ignore }) {
            return .consumed(flush: [])
        }

        // `performable:` acts as if the binding did not exist when the action
        // cannot be performed; queued prefix keys are flushed and the current
        // key then follows the normal encoding path.
        if leaf.flags.performable {
            let performable = leaf.actions.contains { action in
                switch action.kind {
                case .ignore, .unbind, .text, .csi, .esc:
                    return true
                case .named:
                    if action.name == "end_key_sequence" { return true }
                    return canPerformAction(action.canonical)
                }
            }
            if !performable {
                return .continueWithFlush(pending)
            }
        }

        // `end_key_sequence` flushes the prefix keys and consumes the key
        // that triggered the action, without encoding it.
        if leaf.actions.count == 1, leaf.actions[0].kind == .named,
           leaf.actions[0].name == "end_key_sequence"
        {
            return .consumed(flush: pending)
        }

        let alwaysConsume = leaf.flags.all || leaf.flags.global
        let encodeCurrent = !(leaf.flags.consumed || alwaysConsume)
        return .execute(
            leaf: leaf,
            flush: encodeCurrent ? pending : [],
            encodeCurrent: encodeCurrent
        )
    }
}

private extension KeybindSet {
    var catchAllIsIgnore: Bool {
        let node = root
        let trigger = KeybindTrigger(mods: [], key: .catchAll)
        guard let child = node.children[trigger], let leaf = child.leaf else { return false }
        return leaf.actions.contains(where: { $0.kind == .ignore })
    }
}

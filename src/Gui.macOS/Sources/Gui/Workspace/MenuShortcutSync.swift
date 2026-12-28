import AppKit
import Foundation

/// Keeps the app's main menu shortcuts in sync with the active keybind table.
/// Mirrors Ghostty's `MenuShortcutManager`: each mapped menu item receives the
/// most recent eligible binding for its action, `unbind` clears the old
/// shortcut, and a shortcut claimed by a keybind is removed from other menu
/// items that would otherwise steal the key before the terminal sees it.
@MainActor
public final class MenuShortcutSync {
    private struct Registration {
        let item: NSMenuItem
        let action: String
    }

    private struct MenuShortcutKey: Hashable {
        let key: String
        let modifiers: UInt

        init?(key: String, modifiers: NSEvent.ModifierFlags) {
            let normalized = key.lowercased()
            guard !normalized.isEmpty else { return nil }
            self.key = normalized
            let relevant: NSEvent.ModifierFlags = [.shift, .control, .option, .command]
            self.modifiers = modifiers.intersection(relevant).rawValue
        }
    }

    private var registrations: [Registration] = []
    private var rootMenu: NSMenu?
    private var nonMappedBaselines: [ObjectIdentifier: (item: NSMenuItem, key: String, modifiers: NSEvent.ModifierFlags)] = [:]

    public init() {}

    public func reset() {
        registrations.removeAll()
        rootMenu = nil
        nonMappedBaselines.removeAll()
    }

    public func attach(rootMenu: NSMenu) {
        self.rootMenu = rootMenu
    }

    public func register(_ item: NSMenuItem?, action: String) {
        guard let item else { return }
        registrations.append(Registration(item: item, action: action))
    }

    /// Applies `keybinds` to every registered menu item and clears conflicts
    /// from the rest of the menu.
    public func sync(keybinds: KeybindSet) {
        var mappedKeys: [MenuShortcutKey: String] = [:]

        for registration in registrations {
            let item = registration.item
            if let shortcut = keybinds.menuShortcut(forActionID: registration.action) {
                item.keyEquivalent = shortcut.keyEquivalent
                item.keyEquivalentModifierMask = shortcut.modifiers.nsFlags
                item.allowsAutomaticKeyEquivalentLocalization = !shortcut.isPhysical
                item.allowsAutomaticKeyEquivalentMirroring = !shortcut.isPhysical
                if let key = MenuShortcutKey(key: shortcut.keyEquivalent, modifiers: shortcut.modifiers.nsFlags) {
                    mappedKeys[key] = registration.action
                }
            } else {
                item.keyEquivalent = ""
                item.keyEquivalentModifierMask = []
                item.allowsAutomaticKeyEquivalentLocalization = true
                item.allowsAutomaticKeyEquivalentMirroring = true
            }
        }

        // Also claim shortcuts for keybind actions that have no menu item in
        // this app (e.g. move_tab) so they still clear a conflicting system
        // menu item such as Hide's Cmd+H.
        for shortcut in keybinds.allMenuShortcuts() {
            if let key = MenuShortcutKey(key: shortcut.keyEquivalent, modifiers: shortcut.modifiers.nsFlags) {
                if mappedKeys[key] == nil { mappedKeys[key] = "" }
            }
        }

        guard let rootMenu else { return }
        let registeredItems = Set(registrations.map { ObjectIdentifier($0.item) })
        let allItems = Self.flatten(rootMenu)

        // Remember the original shortcut of non-keybind items (Hide, Minimize,
        // system Edit items, ...) so a conflict clears it without permanently
        // losing it when the conflict goes away on a later reload.
        for item in allItems where !registeredItems.contains(ObjectIdentifier(item)) {
            let id = ObjectIdentifier(item)
            if nonMappedBaselines[id] == nil {
                nonMappedBaselines[id] = (item, item.keyEquivalent, item.keyEquivalentModifierMask)
            }
        }

        for item in allItems where !registeredItems.contains(ObjectIdentifier(item)) {
            let id = ObjectIdentifier(item)
            if let baseline = nonMappedBaselines[id] {
                item.keyEquivalent = baseline.key
                item.keyEquivalentModifierMask = baseline.modifiers
            }
            guard !item.keyEquivalent.isEmpty,
                  let key = MenuShortcutKey(key: item.keyEquivalent, modifiers: item.keyEquivalentModifierMask)
            else { continue }
            if mappedKeys[key] != nil {
                item.keyEquivalent = ""
                item.keyEquivalentModifierMask = []
            }
        }
    }

    public static func flatten(_ menu: NSMenu) -> [NSMenuItem] {
        var result: [NSMenuItem] = []
        func walk(_ menu: NSMenu) {
            for item in menu.items {
                if let submenu = item.submenu {
                    walk(submenu)
                } else {
                    result.append(item)
                }
            }
        }
        walk(menu)
        return result
    }
}

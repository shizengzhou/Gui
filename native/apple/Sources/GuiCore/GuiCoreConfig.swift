import Foundation
import GuiCoreFFI

/// Swift wrapper around a Rust `RawConfig` table handle.
public final class GuiCoreConfig {
    private let lock = NSLock()
    private var handle: UInt64

    public init(text: String = "") throws {
        var out: UInt64 = 0
        let status: Int32
        if text.isEmpty {
            status = gui_config_create(&out)
        } else {
            status = Array(text.utf8).withUnsafeBufferPointer { ptr in
                gui_config_parse(ptr.baseAddress, ptr.count, &out)
            }
        }
        try checkStatus(status)
        self.handle = out
    }

    public static func create() throws -> GuiCoreConfig {
        try GuiCoreConfig(text: "")
    }

    /// Borrowed handle for passing into session creation. Only valid while config is alive.
    var rawHandle: UInt64 {
        lock.lock(); defer { lock.unlock() }
        return handle
    }

    private func withHandle<T>(_ body: (UInt64) throws -> T) throws -> T {
        lock.lock()
        let h = handle
        lock.unlock()
        guard h != 0 else { throw GuiCoreError.invalidHandle }
        return try body(h)
    }

    public func set(key: String, value: String) throws {
        try withHandle { h in
            let kb = Array(key.utf8)
            let vb = Array(value.utf8)
            let status = kb.withUnsafeBufferPointer { kbuf in
                vb.withUnsafeBufferPointer { vbuf in
                    gui_config_set(h, kbuf.baseAddress, kbuf.count, vbuf.baseAddress, vbuf.count)
                }
            }
            try checkStatus(status)
        }
    }

    public func set(_ key: String, _ value: String) throws {
        try set(key: key, value: value)
    }

    public func add(key: String, value: String) throws {
        try withHandle { h in
            let kb = Array(key.utf8)
            let vb = Array(value.utf8)
            let status = kb.withUnsafeBufferPointer { kbuf in
                vb.withUnsafeBufferPointer { vbuf in
                    gui_config_add(h, kbuf.baseAddress, kbuf.count, vbuf.baseAddress, vbuf.count)
                }
            }
            try checkStatus(status)
        }
    }

    public func add(_ key: String, _ value: String) throws {
        try add(key: key, value: value)
    }

    public func remove(key: String) throws {
        try withHandle { h in
            let kb = Array(key.utf8)
            let status = kb.withUnsafeBufferPointer { kbuf in
                gui_config_remove(h, kbuf.baseAddress, kbuf.count)
            }
            try checkStatus(status)
        }
    }

    /// Returns the last value for `key` (or nil when absent).
    public func get(key: String) throws -> String? {
        try getAt(key: key, index: -1)
    }

    /// `index` is 0-based; pass a negative value (or `.max`) to select the last value.
    public func getAt(key: String, index: Int) throws -> String? {
        let resolvedIndex: Int = (index < 0 || index == Int.max) ? -1 : index
        do {
            return try withHandle { h -> String in
                let kb = Array(key.utf8)
                return try readGuiString { dst, cap, outLen in
                    kb.withUnsafeBufferPointer { kbuf in
                        gui_config_get(h, kbuf.baseAddress, kbuf.count, resolvedIndex, dst, cap, outLen)
                    }
                }
            }
        } catch GuiCoreError.empty {
            return nil
        }
    }

    public func getAt(_ key: String, index: Int) throws -> String? {
        try getAt(key: key, index: index)
    }

    public func encode() throws -> String {
        try withHandle { h in
            try readGuiString { dst, cap, outLen in
                gui_config_encode(h, dst, cap, outLen)
            }
        }
    }

    public func applyOverrides(_ overrides: [String]) throws {
        let joined = overrides.joined(separator: "\n")
        let bytes = Array(joined.utf8)
        try withHandle { h in
            let status = bytes.withUnsafeBufferPointer { ptr in
                gui_config_apply_overrides(h, ptr.baseAddress, ptr.count)
            }
            try checkStatus(status)
        }
    }

    deinit {
        lock.lock()
        let h = handle
        handle = 0
        lock.unlock()
        if h != 0 { gui_config_release(h) }
    }
}

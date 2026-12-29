import Foundation
import GuiCoreFFI

public struct GuiCoreEvent: Equatable, Sendable {
    public var kind: UInt32
    public var flags: UInt32
    public var a: Int64
    public var b: Int64
    public var title: String
    public var body: String

    public init(kind: UInt32, flags: UInt32, a: Int64, b: Int64, title: String, body: String) {
        self.kind = kind
        self.flags = flags
        self.a = a
        self.b = b
        self.title = title
        self.body = body
    }
}

public struct GuiSelectionGestureResult: Equatable, Sendable {
    public var producedSelection: Bool
    public var clearedSelection: Bool
    public var clickCount: Int
    public var dragged: Bool
    public var autoscroll: Int32
    public var behavior: Int32

    public init(
        producedSelection: Bool = false,
        clearedSelection: Bool = false,
        clickCount: Int = 0,
        dragged: Bool = false,
        autoscroll: Int32 = 0,
        behavior: Int32 = 0
    ) {
        self.producedSelection = producedSelection
        self.clearedSelection = clearedSelection
        self.clickCount = clickCount
        self.dragged = dragged
        self.autoscroll = autoscroll
        self.behavior = behavior
    }
}

private func convertGestureOutcome(_ raw: GuiSelectionGestureOutcome) -> GuiSelectionGestureResult {
    GuiSelectionGestureResult(
        producedSelection: raw.produced_selection != 0,
        clearedSelection: raw.cleared_selection != 0,
        clickCount: Int(raw.click_count),
        dragged: raw.dragged != 0,
        autoscroll: raw.autoscroll,
        behavior: raw.behavior
    )
}

extension GuiTheme {
    /// Convenience builder taking Swift packed `0xRRGGBB` colors and a 256-entry palette.
    public init(
        fg: UInt32,
        bg: UInt32,
        cursor: UInt32 = 0,
        flags: UInt32 = 0,
        selectionBg: UInt32 = 0,
        selectionFg: UInt32 = 0,
        palette: [UInt32] = []
    ) {
        self.init()
        self.struct_size = UInt32(MemoryLayout<GuiTheme>.size)
        self.fg = fg
        self.bg = bg
        self.cursor = cursor
        var resolvedFlags = flags
        if selectionBg != 0 || selectionFg != 0 {
            resolvedFlags |= UInt32(GUI_THEME_FLAG_SELECTION_BG) | UInt32(GUI_THEME_FLAG_SELECTION_FG)
        }
        if !palette.isEmpty {
            resolvedFlags |= UInt32(GUI_THEME_FLAG_PALETTE)
        }
        self.flags = resolvedFlags
        self.selection_bg = selectionBg
        self.selection_fg = selectionFg
        withUnsafeMutableBytes(of: &self.palette) { raw in
            guard let base = raw.baseAddress else { return }
            let dest = base.assumingMemoryBound(to: UInt32.self)
            let count = min(palette.count, raw.count / MemoryLayout<UInt32>.size)
            for i in 0..<count {
                dest[i] = palette[i]
            }
        }
    }
}

/// Holds the Swift closures referenced from C through an unretained opaque pointer.
/// `GuiCoreSession` retains the box strongly until `clearCallbacks`/`close` has
/// completed and Rust guarantees no callback is in flight after
/// `gui_session_clear_callbacks` returns. A close requested from inside a
/// callback is deferred until the callback wrapper returns, so the box and its
/// reply storage cannot be released while still in use.
private final class CallbackBox {
    let onWake: ((UInt64) -> Void)?
    let onWriteOutput: ((Data) -> Void)?
    let onClipboardRead: ((GuiClipboardReadReq, UnsafeMutablePointer<GuiClipboardReadReply>) -> Int32)?
    let onClipboardWrite: ((GuiClipboardWriteReq, UnsafeMutablePointer<GuiClipboardWriteReply>) -> Int32)?

    private let lock = NSLock()
    private var closing = false
    private var activeCallbacks = 0

    private static let threadStackKey = "GuiCoreSession.CallbackBoxStack"

    init(
        onWake: ((UInt64) -> Void)?,
        onWriteOutput: ((Data) -> Void)?,
        onClipboardRead: ((GuiClipboardReadReq, UnsafeMutablePointer<GuiClipboardReadReply>) -> Int32)?,
        onClipboardWrite: ((GuiClipboardWriteReq, UnsafeMutablePointer<GuiClipboardWriteReply>) -> Int32)?
    ) {
        self.onWake = onWake
        self.onWriteOutput = onWriteOutput
        self.onClipboardRead = onClipboardRead
        self.onClipboardWrite = onClipboardWrite
    }

    private var token: NSNumber {
        NSNumber(value: UInt(bitPattern: Unmanaged.passUnretained(self).toOpaque()))
    }

    private static func pushThreadCallback(_ token: NSNumber) {
        let dictionary = Thread.current.threadDictionary
        var stack = dictionary[threadStackKey] as? [NSNumber] ?? []
        stack.append(token)
        dictionary[threadStackKey] = stack
    }

    private static func popThreadCallback(_ token: NSNumber) {
        let dictionary = Thread.current.threadDictionary
        var stack = dictionary[threadStackKey] as? [NSNumber] ?? []
        if let index = stack.lastIndex(of: token) {
            stack.remove(at: index)
        }
        if stack.isEmpty {
            dictionary.removeObject(forKey: threadStackKey)
        } else {
            dictionary[threadStackKey] = stack
        }
    }

    private static func isCurrentThreadInCallback(_ token: NSNumber) -> Bool {
        let stack = Thread.current.threadDictionary[threadStackKey] as? [NSNumber] ?? []
        return stack.contains(token)
    }

    func beginClosing() {
        lock.lock()
        closing = true
        lock.unlock()
    }

    var activeCallbackCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return activeCallbacks
    }

    var isCurrentThreadInCallback: Bool {
        Self.isCurrentThreadInCallback(token)
    }

    func enterCallback() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if closing { return false }
        activeCallbacks += 1
        Self.pushThreadCallback(token)
        return true
    }

    func leaveCallback() {
        Self.popThreadCallback(token)
        lock.lock()
        activeCallbacks = max(0, activeCallbacks - 1)
        lock.unlock()
    }
}

private let onWakeCCallback: GuiOnWakeFn = { userdata, revision in
    guard let userdata else { return }
    let box = Unmanaged<CallbackBox>.fromOpaque(userdata).takeUnretainedValue()
    guard box.enterCallback() else { return }
    defer { box.leaveCallback() }
    box.onWake?(revision)
}

private let writeOutputCCallback: GuiWriteOutputFn = { userdata, data, len in
    guard let userdata else { return }
    let box = Unmanaged<CallbackBox>.fromOpaque(userdata).takeUnretainedValue()
    guard box.enterCallback() else { return }
    defer { box.leaveCallback() }
    if let data, len > 0 {
        box.onWriteOutput?(Data(bytes: data, count: len))
    } else {
        box.onWriteOutput?(Data())
    }
}

private let clipboardReadCCallback: GuiClipboardReadFn = { userdata, reqPtr, replyPtr in
    guard let userdata, let reqPtr, let replyPtr else { return 0 }
    let box = Unmanaged<CallbackBox>.fromOpaque(userdata).takeUnretainedValue()
    guard box.enterCallback() else { return 0 }
    defer { box.leaveCallback() }
    guard let handler = box.onClipboardRead else { return 0 }
    return handler(reqPtr.pointee, replyPtr)
}

private let clipboardWriteCCallback: GuiClipboardWriteFn = { userdata, reqPtr, replyPtr in
    guard let userdata, let reqPtr, let replyPtr else { return 0 }
    let box = Unmanaged<CallbackBox>.fromOpaque(userdata).takeUnretainedValue()
    guard box.enterCallback() else { return 0 }
    defer { box.leaveCallback() }
    guard let handler = box.onClipboardWrite else { return 0 }
    return handler(reqPtr.pointee, replyPtr)
}

public enum GuiCoreCleanupResult: Equatable, Sendable {
    case completed
    case deferred
}

private final class CallbackBoxRetainer {
    var box: CallbackBox?

    init(_ box: CallbackBox?) {
        self.box = box
    }
}

public final class GuiCoreSession {
    private let lock = NSCondition()
    private var handle: UInt64
    private var activeCalls = 0
    private var pendingCleanupCount = 0
    private var cleanupCompletions: [() -> Void] = []
    private var callbackBox: CallbackBox?
    private let callbackCleanupQueue = DispatchQueue(
        label: "com.gui.core.callback-cleanup",
        qos: .userInitiated
    )

    public init(
        config: GuiCoreConfig? = nil,
        snapshot: Data? = nil,
        cols: UInt16 = 80,
        rows: UInt16 = 24,
        onWake: ((UInt64) -> Void)? = nil,
        onWriteOutput: ((Data) -> Void)? = nil,
        onClipboardRead: ((GuiClipboardReadReq, UnsafeMutablePointer<GuiClipboardReadReply>) -> Int32)? = nil,
        onClipboardWrite: ((GuiClipboardWriteReq, UnsafeMutablePointer<GuiClipboardWriteReply>) -> Int32)? = nil
    ) throws {
        var out: UInt64 = 0
        var cbs = GuiCallbacks()
        let hasCallbacks = onWake != nil || onWriteOutput != nil
            || onClipboardRead != nil || onClipboardWrite != nil

        if hasCallbacks {
            let box = CallbackBox(
                onWake: onWake,
                onWriteOutput: onWriteOutput,
                onClipboardRead: onClipboardRead,
                onClipboardWrite: onClipboardWrite
            )
            self.callbackBox = box
            cbs.struct_size = UInt32(MemoryLayout<GuiCallbacks>.size)
            cbs.version = 1
            cbs.userdata = Unmanaged.passUnretained(box).toOpaque()
            if onWake != nil {
                cbs.on_wake = onWakeCCallback
            }
            if onWriteOutput != nil {
                cbs.write_output = writeOutputCCallback
            }
            if onClipboardRead != nil {
                cbs.clipboard_read = clipboardReadCCallback
            }
            if onClipboardWrite != nil {
                cbs.clipboard_write = clipboardWriteCCallback
            }
        }

        let status: Int32
        if let snapshot {
            status = snapshot.withUnsafeBytes { raw -> Int32 in
                let ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self)
                if hasCallbacks {
                    return gui_session_create(config?.rawHandle ?? 0, ptr, snapshot.count, cols, rows, &cbs, &out)
                } else {
                    return gui_session_create(config?.rawHandle ?? 0, ptr, snapshot.count, cols, rows, nil, &out)
                }
            }
        } else {
            if hasCallbacks {
                status = gui_session_create(config?.rawHandle ?? 0, nil, 0, cols, rows, &cbs, &out)
            } else {
                status = gui_session_create(config?.rawHandle ?? 0, nil, 0, cols, rows, nil, &out)
            }
        }

        if status != 0 {
            self.callbackBox = nil
            throw makeGuiError(status)
        }
        self.handle = out
    }

    deinit {
        close()
    }

    private func currentHandle() throws -> UInt64 {
        lock.lock(); defer { lock.unlock() }
        guard handle != 0 else { throw GuiCoreError.invalidHandle }
        activeCalls += 1
        return handle
    }

    private func endCall() {
        lock.lock()
        activeCalls = max(0, activeCalls - 1)
        if activeCalls == 0 {
            lock.broadcast()
        }
        lock.unlock()
    }

    private func finishPendingCleanup() {
        var completions: [() -> Void] = []
        lock.lock()
        pendingCleanupCount = max(0, pendingCleanupCount - 1)
        if pendingCleanupCount == 0 {
            completions = cleanupCompletions
            cleanupCompletions.removeAll()
            lock.broadcast()
        }
        lock.unlock()
        for completion in completions {
            completion()
        }
    }

    public var isClosed: Bool {
        lock.lock(); defer { lock.unlock() }
        return handle == 0
    }

    public func feedVT(_ data: Data) throws {
        let h = try currentHandle()
        defer { endCall() }
        let status = data.withUnsafeBytes { raw -> Int32 in
            gui_session_feed_vt(h, raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count)
        }
        try checkStatus(status)
    }

    public func feedVT(_ string: String) throws {
        try feedVT(Data(string.utf8))
    }

    public func startPty(
        command: String,
        cwd: String? = nil,
        term: String? = nil,
        cols: UInt16 = 80,
        rows: UInt16 = 24,
        cellWidthPx: UInt32 = 8,
        cellHeightPx: UInt32 = 16,
        integrationMode: Int32 = 0
    ) throws {
        let h = try currentHandle()
        defer { endCall() }
        let cmdBytes = Array(command.utf8)
        let cwdBytes = Array((cwd ?? "").utf8)
        let termBytes = Array((term ?? "").utf8)
        let status = cmdBytes.withUnsafeBufferPointer { cbuf in
            cwdBytes.withUnsafeBufferPointer { wbuf in
                termBytes.withUnsafeBufferPointer { tbuf in
                    gui_session_start_pty(
                        h,
                        cbuf.baseAddress, cbuf.count,
                        wbuf.baseAddress, wbuf.count,
                        tbuf.baseAddress, tbuf.count,
                        cols, rows, cellWidthPx, cellHeightPx,
                        integrationMode,
                        nil, 0
                    )
                }
            }
        }
        try checkStatus(status)
    }

    public func writeInput(_ data: Data) throws {
        let h = try currentHandle()
        defer { endCall() }
        let status = data.withUnsafeBytes { raw -> Int32 in
            gui_session_write_input(h, raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count)
        }
        try checkStatus(status)
    }

    public func writeInput(_ string: String) throws {
        try writeInput(Data(string.utf8))
    }

    public func resize(cols: UInt16, rows: UInt16, cellWidthPx: UInt32 = 8, cellHeightPx: UInt32 = 16) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_resize(h, cols, rows, cellWidthPx, cellHeightPx))
    }

    public func isRunning() throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var value: Int32 = 0
        try checkStatus(gui_session_is_running(h, &value))
        return value != 0
    }

    public func exitCode() throws -> Int32? {
        let h = try currentHandle()
        defer { endCall() }
        var value: Int32 = 0
        let status = gui_session_exit_code(h, &value)
        if status == 1 { return nil }
        try checkStatus(status)
        return value
    }

    public func revision() throws -> UInt64 {
        let h = try currentHandle()
        defer { endCall() }
        var value: UInt64 = 0
        try checkStatus(gui_session_revision(h, &value))
        return value
    }

    public func workingDirectory() throws -> String? {
        let h = try currentHandle()
        defer { endCall() }
        do {
            return try readGuiString { dst, cap, outLen in
                gui_session_working_directory(h, dst, cap, outLen)
            }
        } catch GuiCoreError.empty {
            return nil
        }
    }

    public func commandRunning() throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var value: Int32 = 0
        try checkStatus(gui_session_command_running(h, &value))
        return value != 0
    }

    public func atPrompt() throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var value: Int32 = 0
        try checkStatus(gui_session_at_prompt(h, &value))
        return value != 0
    }

    /// `rawMode` is the packed `GhosttyMode` (value | ansi<<15), as returned by `ghostty_mode_new`.
    public func mode(_ rawMode: UInt16) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var value: Int32 = 0
        try checkStatus(gui_session_mode(h, rawMode, &value))
        return value != 0
    }

    /// Convenience mode query using numeric DEC/ANSI mode number and `ansi` flag.
    public func modeEnabled(_ mode: Int, ansi: Bool = false) throws -> Bool {
        let raw = UInt16((mode & 0x7FFF) | (ansi ? 0x8000 : 0))
        return try self.mode(raw)
    }

    public func sendKey(key: Int32, mods: UInt32, utf8: Data, action: UInt32 = 1, unshifted: UInt32 = 0) throws {
        let h = try currentHandle()
        defer { endCall() }
        let status = utf8.withUnsafeBytes { raw -> Int32 in
            gui_session_send_key(h, key, mods, action, raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count, unshifted)
        }
        try checkStatus(status)
    }

    public func sendKeyEx(
        key: Int32,
        mods: UInt32,
        utf8: Data,
        action: UInt32 = 1,
        unshifted: UInt32 = 0,
        consumedMods: UInt32 = 0
    ) throws {
        let h = try currentHandle()
        defer { endCall() }
        let status = utf8.withUnsafeBytes { raw -> Int32 in
            gui_session_send_key_ex(
                h,
                key,
                mods,
                action,
                raw.baseAddress?.assumingMemoryBound(to: UInt8.self),
                raw.count,
                unshifted,
                consumedMods
            )
        }
        try checkStatus(status)
    }

    public func encodeMouseEx(
        action: Int32,
        button: Int32,
        mods: UInt32,
        positionX: Float,
        positionY: Float,
        screenWidth: UInt32,
        screenHeight: UInt32,
        cellWidth: UInt32,
        cellHeight: UInt32,
        paddingLeft: UInt32,
        paddingTop: UInt32,
        paddingRight: UInt32,
        paddingBottom: UInt32,
        anyButtonPressed: Bool
    ) throws -> Data? {
        let h = try currentHandle()
        defer { endCall() }
        var attempt = 0
        while true {
            attempt += 1
            var needed = 0
            var encoded: Int32 = 0
            let probe = gui_session_encode_mouse_ex(
                h, action, button, mods, positionX, positionY,
                screenWidth, screenHeight, cellWidth, cellHeight,
                paddingLeft, paddingTop, paddingRight, paddingBottom,
                anyButtonPressed ? 1 : 0, nil, 0, &needed, &encoded
            )
            if probe == 1 { return nil }
            guard probe == 0 || probe == 2 else { throw makeGuiError(probe) }
            if encoded == 0 || needed <= 0 { return nil }
            var buffer = [UInt8](repeating: 0, count: needed)
            var written = 0
            var encoded2: Int32 = 0
            let status = buffer.withUnsafeMutableBytes { raw -> Int32 in
                gui_session_encode_mouse_ex(
                    h, action, button, mods, positionX, positionY,
                    screenWidth, screenHeight, cellWidth, cellHeight,
                    paddingLeft, paddingTop, paddingRight, paddingBottom,
                    anyButtonPressed ? 1 : 0,
                    raw.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    raw.count, &written, &encoded2
                )
            }
            if status == 2 && attempt < 4 { continue }
            if status == 1 { return nil }
            guard status == 0 else { throw makeGuiError(status) }
            if encoded2 == 0 { return nil }
            return Data(buffer.prefix(min(written, buffer.count)))
        }
    }

    public func drainOutput() throws -> Data {
        let h = try currentHandle()
        defer { endCall() }
        do {
            return try readGuiBuffer { dst, cap, outLen in
                gui_session_drain_output_bytes(h, dst, cap, outLen)
            }
        } catch GuiCoreError.empty {
            return Data()
        }
    }

    public func mouseTrackingActive() throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var active: Int32 = 0
        try checkStatus(gui_session_mouse_tracking_active(h, &active))
        return active != 0
    }

    public func paste(_ text: String) throws {
        let h = try currentHandle()
        defer { endCall() }
        let bytes = Array(text.utf8)
        let status = bytes.withUnsafeBufferPointer { ptr in
            gui_session_paste_text(h, ptr.baseAddress, ptr.count)
        }
        try checkStatus(status)
    }

    public func setSelection(startX: UInt16, startY: UInt16, endX: UInt16, endY: UInt16) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_set_selection(h, startX, startY, endX, endY))
    }

    public func setSelection(_ startX: UInt16, _ startY: UInt16, _ endX: UInt16, _ endY: UInt16) throws {
        try setSelection(startX: startX, startY: startY, endX: endX, endY: endY)
    }

    public func clearSelection() throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_clear_selection(h))
    }

    public func hasSelection() throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var value: Int32 = 0
        try checkStatus(gui_session_has_selection(h, &value))
        return value != 0
    }

    public func setSelectionRect(
        startCol: Int,
        startRow: Int,
        endCol: Int,
        endRow: Int,
        rectangle: Bool
    ) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        try checkStatus(gui_session_set_selection_rect(
            h,
            UInt16(clamping: max(0, startCol)),
            UInt16(clamping: max(0, startRow)),
            UInt16(clamping: max(0, endCol)),
            UInt16(clamping: max(0, endRow)),
            rectangle ? 1 : 0,
            &applied
        ))
        return applied != 0
    }

    public func setSelectionScreenRect(
        startCol: Int,
        startRow: Int,
        endCol: Int,
        endRow: Int,
        rectangle: Bool
    ) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        try checkStatus(gui_session_set_selection_screen_rect(
            h,
            UInt16(clamping: max(0, startCol)),
            UInt32(clamping: max(0, startRow)),
            UInt16(clamping: max(0, endCol)),
            UInt32(clamping: max(0, endRow)),
            rectangle ? 1 : 0,
            &applied
        ))
        return applied != 0
    }

    public func selectWord(col: Int, row: Int, boundaries: [UInt32]) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        let status = boundaries.withUnsafeBufferPointer { buffer in
            gui_session_select_word(
                h,
                UInt16(clamping: max(0, col)),
                UInt32(clamping: max(0, row)),
                buffer.baseAddress,
                buffer.count,
                &applied
            )
        }
        try checkStatus(status)
        return applied != 0
    }

    public func selectWordBetween(
        startCol: Int,
        startRow: Int,
        endCol: Int,
        endRow: Int,
        boundaries: [UInt32]
    ) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        let status = boundaries.withUnsafeBufferPointer { buffer in
            gui_session_select_word_between(
                h,
                UInt16(clamping: max(0, startCol)),
                UInt32(clamping: max(0, startRow)),
                UInt16(clamping: max(0, endCol)),
                UInt32(clamping: max(0, endRow)),
                buffer.baseAddress,
                buffer.count,
                &applied
            )
        }
        try checkStatus(status)
        return applied != 0
    }

    public func selectWordsBetween(
        startCol: Int,
        startRow: Int,
        endCol: Int,
        endRow: Int,
        boundaries: [UInt32]
    ) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        let status = boundaries.withUnsafeBufferPointer { buffer in
            gui_session_select_words_between(
                h,
                UInt16(clamping: max(0, startCol)),
                UInt32(clamping: max(0, startRow)),
                UInt16(clamping: max(0, endCol)),
                UInt32(clamping: max(0, endRow)),
                buffer.baseAddress,
                buffer.count,
                &applied
            )
        }
        try checkStatus(status)
        return applied != 0
    }

    public func selectLine(row: Int, col: Int, semanticPromptBoundary: Bool) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        try checkStatus(gui_session_select_line(
            h,
            UInt16(clamping: max(0, row)),
            UInt16(clamping: max(0, col)),
            semanticPromptBoundary ? 1 : 0,
            &applied
        ))
        return applied != 0
    }

    public func selectAll() throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        try checkStatus(gui_session_select_all(h, &applied))
        return applied != 0
    }

    public func selectOutput(col: Int, row: Int) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        try checkStatus(gui_session_select_output(
            h,
            UInt16(clamping: max(0, col)),
            UInt32(clamping: max(0, row)),
            &applied
        ))
        return applied != 0
    }

    public func adjustSelection(adjustment: Int32) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var applied: Int32 = 0
        try checkStatus(gui_session_adjust_selection(h, adjustment, &applied))
        return applied != 0
    }

    public func selectionViewportRange(cols: UInt16, rows: UInt16) throws -> (location: UInt32, length: UInt32) {
        let h = try currentHandle()
        defer { endCall() }
        var location: UInt32 = 0
        var length: UInt32 = 0
        try checkStatus(gui_session_selection_viewport_range(h, cols, rows, &location, &length))
        return (location, length)
    }

    public func selectionTopLeftViewportCell() throws -> (col: Int, row: Int)? {
        let h = try currentHandle()
        defer { endCall() }
        var col: UInt16 = 0
        var row: UInt32 = 0
        let status = gui_session_selection_top_left_cell(h, &col, &row)
        if status == 1 { return nil }
        try checkStatus(status)
        return (Int(col), Int(row))
    }

    public func scrollToSelection() throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_scroll_to_selection(h))
    }

    public func setTerminfoName(_ name: String) throws {
        let h = try currentHandle()
        defer { endCall() }
        let bytes = Array(name.utf8)
        let status = bytes.withUnsafeBufferPointer { ptr in
            gui_session_set_terminfo_name(h, ptr.baseAddress, ptr.count)
        }
        try checkStatus(status)
    }

    public func setXtversion(_ text: String) throws {
        let h = try currentHandle()
        defer { endCall() }
        let bytes = Array(text.utf8)
        let status = bytes.withUnsafeBufferPointer { ptr in
            gui_session_set_xtversion(h, ptr.baseAddress, ptr.count)
        }
        try checkStatus(status)
    }

    public func scrollbackRowCount() -> Int? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var value = 0
        guard gui_session_scrollback_rows(h, &value) == 0 else { return nil }
        return value
    }

    public func totalRowCount() -> Int? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var value = 0
        guard gui_session_total_rows(h, &value) == 0 else { return nil }
        return value
    }

    public func reportedScrollbackMaxBytes() -> UInt64? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var value: UInt64 = 0
        guard gui_session_scrollback_max_bytes(h, &value) == 0 else { return nil }
        return value >= UInt64(Int.max) ? nil : value
    }

    public func reportedScrollbackMaxLines() -> UInt64? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var value: UInt64 = 0
        guard gui_session_scrollback_max_lines(h, &value) == 0 else { return nil }
        return value >= UInt64(Int.max) ? nil : value
    }

    public func reportedClipboardWriteLimitBytes() -> UInt64? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var value: UInt64 = 0
        guard gui_session_clipboard_write_limit(h, &value) == 0 else { return nil }
        return value
    }

    public func memoryUsage() -> GuiMemoryUsage? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var usage = GuiMemoryUsage()
        guard gui_session_memory_usage(h, &usage) == 0 else { return nil }
        return usage
    }

    public func compressionActivityToken() -> UInt64? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var token: UInt64 = 0
        guard gui_session_compression_activity_token(h, &token) == 0 else { return nil }
        return token
    }

    public func compressScrollback(mode: Int32) -> (status: Int32, result: Int32)? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var status: Int32 = 0
        var result: Int32 = 0
        guard gui_session_compress_scrollback(h, mode, &status, &result) == 0 else { return nil }
        return (status, result)
    }

    public func kittyImageOptions() -> (storageLimit: UInt64, fileEnabled: Bool, tempFileDirectory: String, sharedMemoryEnabled: Bool)? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var storage: UInt64 = 0
        var fileEnabled: Int32 = 0
        var shared: Int32 = 0
        var attempt = 0
        while true {
            attempt += 1
            var needed = 0
            let probe = gui_session_kitty_image_options(h, &storage, &fileEnabled, nil, 0, &needed, &shared)
            guard probe == 0 || probe == 2 else { return nil }
            if needed <= 0 {
                return (storage, fileEnabled != 0, "", shared != 0)
            }
            var buffer = [UInt8](repeating: 0, count: needed)
            var written = 0
            let status = buffer.withUnsafeMutableBytes { raw in
                gui_session_kitty_image_options(
                    h, &storage, &fileEnabled,
                    raw.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    raw.count, &written, &shared
                )
            }
            if status == 2 && attempt < 4 { continue }
            guard status == 0 else { return nil }
            return (storage, fileEnabled != 0, String(decoding: buffer.prefix(min(written, buffer.count)), as: UTF8.self), shared != 0)
        }
    }

    public func mouseShape() -> Int32? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var shape: Int32 = 0
        guard gui_session_mouse_shape(h, &shape) == 0 else { return nil }
        return shape
    }

    public func activeScreen() -> Int32? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var screen: Int32 = 0
        guard gui_session_active_screen(h, &screen) == 0 else { return nil }
        return screen
    }

    public func cursorAtPrompt() -> Bool {
        guard let h = try? currentHandle() else { return false }
        defer { endCall() }
        var prompt: Int32 = 0
        guard gui_session_cursor_at_prompt(h, &prompt) == 0 else { return false }
        return prompt != 0
    }

    public func cursorScreenCell() -> (col: Int, row: Int)? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var col: UInt16 = 0
        var row: UInt32 = 0
        guard gui_session_cursor_screen_cell(h, &col, &row) == 0 else { return nil }
        return (Int(col), Int(row))
    }

    public func viewportToScreen(col: Int, row: Int) -> (col: Int, row: Int)? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var outCol: UInt16 = 0
        var outRow: UInt32 = 0
        let status = gui_session_viewport_to_screen(
            h,
            UInt16(clamping: max(0, col)),
            UInt32(clamping: max(0, row)),
            &outCol,
            &outRow
        )
        guard status == 0 else { return nil }
        return (Int(outCol), Int(outRow))
    }

    public func outputBottomPin(cols: UInt16, rows: UInt16) -> (node: UInt64, x: Int, y: Int)? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var node: UInt64 = 0
        var x: UInt32 = 0
        var y: UInt32 = 0
        guard gui_session_output_bottom_pin(h, cols, rows, &node, &x, &y) == 0 else { return nil }
        return (node, Int(x), Int(y))
    }

    public func promptRowInfo(screenY: Int, cols: Int) -> (wrap: Bool, wrapContinuation: Bool, semanticPrompt: Int32, cells: [GuiPromptCell])? {
        guard cols > 0, let h = try? currentHandle() else { return nil }
        defer { endCall() }
        var wrap: Int32 = 0
        var continuation: Int32 = 0
        var semanticPrompt: Int32 = 0
        var cells = [GuiPromptCell](repeating: GuiPromptCell(), count: cols)
        let status = cells.withUnsafeMutableBufferPointer { buffer in
            gui_session_prompt_row_info(
                h,
                UInt32(clamping: max(0, screenY)),
                UInt16(clamping: cols),
                &wrap,
                &continuation,
                &semanticPrompt,
                buffer.baseAddress,
                buffer.count
            )
        }
        guard status == 0 else { return nil }
        return (wrap != 0, continuation != 0, semanticPrompt, cells)
    }

    public func colorSchemeReport(light: Bool) -> Data? {
        guard let h = try? currentHandle() else { return nil }
        defer { endCall() }
        do {
            let data = try readGuiBuffer { dst, cap, outLen in
                gui_session_color_scheme_report(h, light ? 1 : 0, dst, cap, outLen)
            }
            return data.isEmpty ? nil : data
        } catch {
            return nil
        }
    }

    public func programStatusText(which: Int32) -> String {
        guard let h = try? currentHandle() else { return "" }
        defer { endCall() }
        return (try? readGuiString { dst, cap, outLen in
            gui_session_program_status_text(h, which, dst, cap, outLen)
        }) ?? ""
    }

    public func selectionGesturePress(
        positionX: Double,
        positionY: Double,
        timeNs: UInt64,
        ctrlOrSuper: Bool,
        columns: UInt32,
        rows: UInt32,
        cellWidth: UInt32,
        cellHeight: UInt32,
        paddingLeft: UInt32,
        paddingTop: UInt32,
        screenHeight: UInt32,
        repeatIntervalNs: UInt64,
        boundaries: [UInt32]
    ) throws -> GuiSelectionGestureResult {
        let h = try currentHandle()
        defer { endCall() }
        var raw = GuiSelectionGestureOutcome()
        let status = boundaries.withUnsafeBufferPointer { buffer in
            gui_session_selection_gesture_press(
                h, positionX, positionY, timeNs, ctrlOrSuper ? 1 : 0,
                columns, rows, cellWidth, cellHeight, paddingLeft, paddingTop, screenHeight,
                repeatIntervalNs, buffer.baseAddress, buffer.count, &raw
            )
        }
        try checkStatus(status)
        return convertGestureOutcome(raw)
    }

    public func selectionGestureDrag(
        positionX: Double,
        positionY: Double,
        rectangle: Bool,
        columns: UInt32,
        rows: UInt32,
        cellWidth: UInt32,
        cellHeight: UInt32,
        paddingLeft: UInt32,
        paddingTop: UInt32,
        screenHeight: UInt32,
        boundaries: [UInt32]
    ) throws -> GuiSelectionGestureResult {
        let h = try currentHandle()
        defer { endCall() }
        var raw = GuiSelectionGestureOutcome()
        let status = boundaries.withUnsafeBufferPointer { buffer in
            gui_session_selection_gesture_drag(
                h, positionX, positionY, rectangle ? 1 : 0,
                columns, rows, cellWidth, cellHeight, paddingLeft, paddingTop, screenHeight,
                buffer.baseAddress, buffer.count, &raw
            )
        }
        try checkStatus(status)
        return convertGestureOutcome(raw)
    }

    public func selectionGestureAutoscrollTick(
        positionX: Double,
        positionY: Double,
        rectangle: Bool,
        columns: UInt32,
        rows: UInt32,
        cellWidth: UInt32,
        cellHeight: UInt32,
        paddingLeft: UInt32,
        paddingTop: UInt32,
        screenHeight: UInt32,
        boundaries: [UInt32]
    ) throws -> GuiSelectionGestureResult {
        let h = try currentHandle()
        defer { endCall() }
        var raw = GuiSelectionGestureOutcome()
        let status = boundaries.withUnsafeBufferPointer { buffer in
            gui_session_selection_gesture_autoscroll_tick(
                h, positionX, positionY, rectangle ? 1 : 0,
                columns, rows, cellWidth, cellHeight, paddingLeft, paddingTop, screenHeight,
                buffer.baseAddress, buffer.count, &raw
            )
        }
        try checkStatus(status)
        return convertGestureOutcome(raw)
    }

    public func selectionGestureRelease(
        hasPosition: Bool,
        positionX: Double,
        positionY: Double,
        columns: UInt32,
        rows: UInt32,
        cellWidth: UInt32,
        cellHeight: UInt32,
        paddingLeft: UInt32,
        paddingTop: UInt32,
        screenHeight: UInt32
    ) throws -> GuiSelectionGestureResult {
        let h = try currentHandle()
        defer { endCall() }
        var raw = GuiSelectionGestureOutcome()
        try checkStatus(gui_session_selection_gesture_release(
            h, hasPosition ? 1 : 0, positionX, positionY,
            columns, rows, cellWidth, cellHeight, paddingLeft, paddingTop, screenHeight, &raw
        ))
        return convertGestureOutcome(raw)
    }

    public func selectionGestureDeepPress(boundaries: [UInt32]) throws -> GuiSelectionGestureResult {
        let h = try currentHandle()
        defer { endCall() }
        var raw = GuiSelectionGestureOutcome()
        let status = boundaries.withUnsafeBufferPointer { buffer in
            gui_session_selection_gesture_deep_press(h, buffer.baseAddress, buffer.count, &raw)
        }
        try checkStatus(status)
        return convertGestureOutcome(raw)
    }

    public func resetSelectionGesture() throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_selection_gesture_reset(h))
    }

    public func selectionGestureState() throws -> GuiSelectionGestureResult {
        let h = try currentHandle()
        defer { endCall() }
        var raw = GuiSelectionGestureOutcome()
        try checkStatus(gui_session_selection_gesture_state(h, &raw))
        return convertGestureOutcome(raw)
    }

    public func copySelection() throws -> String {
        let h = try currentHandle()
        defer { endCall() }
        return try readGuiString { dst, cap, outLen in
            gui_session_copy_selection(h, dst, cap, outLen)
        }
    }

    /// `emit`: 0 = plain, 1 = VT, 2 = HTML (`GhosttyFormatterFormat` values).
    public func format(emit: UInt32 = 0, selectionOnly: Bool = false) throws -> Data {
        let h = try currentHandle()
        defer { endCall() }
        return try readGuiBuffer { dst, cap, outLen in
            gui_session_format(h, emit, selectionOnly ? 1 : 0, dst, cap, outLen)
        }
    }

    public func formatFull(
        emit: UInt32,
        selectionOnly: Bool,
        historyOnly: Bool,
        trim: Bool,
        unwrap: Bool
    ) throws -> Data? {
        let h = try currentHandle()
        defer { endCall() }
        do {
            return try readGuiBuffer { dst, cap, outLen in
                gui_session_format_full(
                    h,
                    emit,
                    selectionOnly ? 1 : 0,
                    historyOnly ? 1 : 0,
                    trim ? 1 : 0,
                    unwrap ? 1 : 0,
                    dst,
                    cap,
                    outLen
                )
            }
        } catch GuiCoreError.empty {
            return nil
        }
    }

    public func hyperlink(col: UInt16, row: UInt16) throws -> String? {
        let h = try currentHandle()
        defer { endCall() }
        do {
            return try readGuiString { dst, cap, outLen in
                gui_session_hyperlink_at(h, col, row, dst, cap, outLen)
            }
        } catch GuiCoreError.empty {
            return nil
        }
    }

    public func scroll(delta: Int64) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_scroll_delta(h, delta))
    }

    public func scrollTo(_ row: UInt64) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_scroll_to(h, row))
    }

    public func scrollToBottom() throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_scroll_to_bottom(h))
    }

    public func scrollbar() throws -> (total: UInt64, offset: UInt64, len: UInt64) {
        let h = try currentHandle()
        defer { endCall() }
        var sb = GuiScrollbar()
        try checkStatus(gui_session_scrollbar(h, &sb))
        return (sb.total, sb.offset, sb.len)
    }

    public func searchSet(_ needle: String?) throws {
        let h = try currentHandle()
        defer { endCall() }
        let bytes = Array((needle ?? "").utf8)
        let status = bytes.withUnsafeBufferPointer { ptr in
            gui_session_search_set(h, ptr.baseAddress, ptr.count)
        }
        try checkStatus(status)
    }

    public func searchStep(forward: Bool = true) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_search_step(h, forward ? 1 : 0))
    }

    public func searchStats() throws -> (total: UInt64, selected: UInt64?) {
        let h = try currentHandle()
        defer { endCall() }
        var total: UInt64 = 0
        var selected: UInt64 = 0
        try checkStatus(gui_session_search_stats(h, &total, &selected))
        return (total, selected == UInt64.max ? nil : selected)
    }

    public func searchTick(budgetMs: Int64) throws -> Bool {
        let h = try currentHandle()
        defer { endCall() }
        var complete: Int32 = 0
        try checkStatus(gui_session_search_tick(h, budgetMs, &complete))
        return complete != 0
    }

    public func applyTheme(_ theme: GuiTheme) throws {
        let h = try currentHandle()
        defer { endCall() }
        var copy = theme
        if copy.struct_size == 0 {
            copy.struct_size = UInt32(MemoryLayout<GuiTheme>.size)
        }
        try checkStatus(withUnsafePointer(to: &copy) { gui_session_apply_theme(h, $0) })
    }

    public func setKittyImageOptions(
        storageLimit: UInt64,
        fileEnabled: Bool,
        tempFileDirectory: String?,
        sharedMemoryEnabled: Bool
    ) throws {
        let h = try currentHandle()
        defer { endCall() }
        let dirBytes = Array((tempFileDirectory ?? "").utf8)
        let status = dirBytes.withUnsafeBufferPointer { ptr in
            gui_session_set_kitty_image_options(
                h,
                storageLimit,
                fileEnabled ? 1 : 0,
                ptr.baseAddress,
                ptr.count,
                sharedMemoryEnabled ? 1 : 0
            )
        }
        try checkStatus(status)
    }

    public func setClipboardPolicies(
        readAllowed: Bool,
        writeAllowed: Bool,
        writeLimitBytes: UInt64
    ) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_set_clipboard_policies(
            h,
            readAllowed ? 1 : 0,
            writeAllowed ? 1 : 0,
            writeLimitBytes
        ))
    }

    public func setModeDefault(_ mode: UInt16, enabled: Bool) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_set_mode_default(h, mode, enabled ? 1 : 0))
    }

    public func scrollToTop() throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_scroll_to_top(h))
    }

    public func scrollPrompt(delta: Int64) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_scroll_prompt(h, delta))
    }

    public func setMinimumContrast(_ ratio: Float) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_set_minimum_contrast(h, ratio))
    }

    public func setTitleReport(_ enabled: Bool) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_set_title_report(h, enabled ? 1 : 0))
    }

    public func setEnquiryResponse(_ text: String) throws {
        let h = try currentHandle()
        defer { endCall() }
        let bytes = Array(text.utf8)
        let status = bytes.withUnsafeBufferPointer { ptr in
            gui_session_set_enquiry_response(h, ptr.baseAddress, ptr.count)
        }
        try checkStatus(status)
    }

    public func setOscColorReportFormat(_ format: String) throws {
        let h = try currentHandle()
        defer { endCall() }
        let bytes = Array(format.utf8)
        let status = bytes.withUnsafeBufferPointer { ptr in
            gui_session_set_osc_color_report_format(h, ptr.baseAddress, ptr.count)
        }
        try checkStatus(status)
    }

    public func setScrollbackLimits(maxBytes: Int, maxLines: Int) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_set_scrollback_limits(h, maxBytes, maxLines))
    }

    public func setKittyImageLimit(_ bytes: Int) throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_set_kitty_image_limit(h, bytes))
    }

    public func snapshotEncode() throws -> Data {
        let h = try currentHandle()
        defer { endCall() }
        return try readGuiBuffer { dst, cap, outLen in
            gui_session_snapshot_encode(h, dst, cap, outLen)
        }
    }

    public static func snapshotToVt(_ snapshot: Data) throws -> Data {
        try readGuiBuffer { dst, cap, outLen in
            snapshot.withUnsafeBytes { raw in
                gui_snapshot_to_vt(raw.baseAddress?.assumingMemoryBound(to: UInt8.self), raw.count, dst, cap, outLen)
            }
        }
    }

    public func acquireFrame() throws -> GuiCoreFrame {
        let h = try currentHandle()
        defer { endCall() }
        var frameHandle: UInt64 = 0
        try checkStatus(gui_session_acquire_frame(h, &frameHandle))
        return try GuiCoreFrame(acquiredHandle: frameHandle)
    }

    public func kittyImageInfo(_ id: UInt64) throws -> (w: UInt32, h: UInt32, format: UInt32, generation: UInt64, pixelLen: Int)? {
        let h = try currentHandle()
        defer { endCall() }
        var w: UInt32 = 0
        var hgt: UInt32 = 0
        var fmt: UInt32 = 0
        var gen: UInt64 = 0
        var pixelLen = 0
        let status = gui_session_kitty_image_info(h, id, &w, &hgt, &fmt, &gen, &pixelLen)
        if status == 1 { return nil }
        try checkStatus(status)
        return (w, hgt, fmt, gen, pixelLen)
    }

    public func kittyAnimationTick(nowMs: UInt64) throws -> UInt64? {
        let h = try currentHandle()
        defer { endCall() }
        var next: UInt64 = 0
        var playing: Int32 = 0
        try checkStatus(gui_session_kitty_animation_tick(h, nowMs, &next, &playing))
        return playing != 0 ? next : nil
    }

    public func kittyImagePixels(_ id: UInt64) throws -> Data {
        let h = try currentHandle()
        defer { endCall() }
        do {
            return try readGuiBuffer { dst, cap, outLen in
                gui_session_copy_kitty_image_pixels(h, id, dst, cap, outLen)
            }
        } catch GuiCoreError.empty {
            return Data()
        }
    }

    public func pollEvents() throws -> [GuiCoreEvent] {
        let h = try currentHandle()
        defer { endCall() }
        var eventsHandle: UInt64 = 0
        let status = gui_session_poll_events(h, &eventsHandle)
        if status == 1 { return [] }
        try checkStatus(status)
        defer { gui_events_release(eventsHandle) }

        var view = GuiEventsView()
        try checkStatus(gui_events_view(eventsHandle, &view))

        var result: [GuiCoreEvent] = []
        result.reserveCapacity(Int(view.count))
        guard view.count > 0, let eventsPtr = view.events else { return result }

        for i in 0..<Int(view.count) {
            let e = eventsPtr[i]
            result.append(GuiCoreEvent(
                kind: e.kind,
                flags: e.flags,
                a: e.a,
                b: e.b,
                title: Self.eventString(view: view, offset: e.title_offset, len: e.title_len),
                body: Self.eventString(view: view, offset: e.body_offset, len: e.body_len)
            ))
        }
        return result
    }

    private static func eventString(view: GuiEventsView, offset: UInt32, len: UInt32) -> String {
        let start = Int(offset)
        let count = Int(len)
        guard count > 0, start >= 0, start + count <= view.strings_len, let base = view.strings else {
            return ""
        }
        return String(decoding: UnsafeBufferPointer(start: base + start, count: count), as: UTF8.self)
    }

    public func waitChange(timeoutMs: UInt32) throws -> UInt64 {
        let h = try currentHandle()
        defer { endCall() }
        var rev: UInt64 = 0
        try checkStatus(gui_session_wait_change(h, timeoutMs, &rev))
        return rev
    }

    @discardableResult
    public func clearCallbacks() throws -> GuiCoreCleanupResult {
        lock.lock()
        guard handle != 0 else {
            lock.unlock()
            throw GuiCoreError.invalidHandle
        }
        let h = handle
        let box = callbackBox
        activeCalls += 1
        box?.beginClosing()
        let insideCallback = box?.isCurrentThreadInCallback ?? false
        let otherCallbacksActive = activeCalls > 1 || (box?.activeCallbackCount ?? 0) > 0
        let deferredOnMain = !insideCallback && Thread.isMainThread && otherCallbacksActive
        if deferredOnMain {
            // Never block the main thread waiting for a callback that may need
            // main-thread work (for example a clipboard confirmation prompt).
            pendingCleanupCount += 1
            lock.unlock()
            callbackCleanupQueue.async { [weak self] in
                gui_session_clear_callbacks(h)
                self?.finishPendingCleanup()
            }
            endCall()
            return .deferred
        }
        lock.unlock()
        defer { endCall() }
        let status = gui_session_clear_callbacks(h)
        if status == 9 { // GUI_STATUS_PENDING: deferred until the calling callback returns
            lock.lock()
            pendingCleanupCount += 1
            lock.unlock()
            callbackCleanupQueue.async { [weak self] in
                gui_session_clear_callbacks(h)
                self?.finishPendingCleanup()
            }
            return .deferred
        }
        try checkStatus(status)
        return .completed
    }

    /// True while a deferred callback cleanup/release scheduled by close() or
    /// clearCallbacks() has not completed yet.
    public var isCallbackCleanupPending: Bool {
        lock.lock(); defer { lock.unlock() }
        return pendingCleanupCount > 0
    }

    /// Waits until every deferred callback cleanup/release has completed.
    /// On the main thread this pumps the run loop so a clipboard confirmation
    /// or other main-thread work can make progress instead of deadlocking.
    public func waitForCallbackCleanup(timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(max(0, timeout))
        while true {
            lock.lock()
            if pendingCleanupCount == 0 {
                lock.unlock()
                return true
            }
            if Date() >= deadline {
                lock.unlock()
                return false
            }
            if Thread.isMainThread {
                lock.unlock()
                RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.002))
            } else {
                _ = lock.wait(until: Date().addingTimeInterval(0.01))
                lock.unlock()
            }
        }
    }

    public func stop() throws {
        let h = try currentHandle()
        defer { endCall() }
        try checkStatus(gui_session_stop(h))
    }

    /// Idempotent. Marks the wrapper closed immediately so new calls fail, then
    /// clears native callbacks before releasing the handle and only drops the
    /// closure box after `gui_session_clear_callbacks` has returned. If called
    /// from a callback, or on the main thread while a callback may be waiting
    /// for main-thread work, cleanup is deferred to a background queue so it
    /// never waits on itself or on the main thread; use
    /// `waitForCallbackCleanup(timeout:)` to observe completion.
    public func close(completion: (() -> Void)? = nil) {
        lock.lock()
        guard handle != 0 else {
            let pending = pendingCleanupCount > 0
            if pending, let completion {
                cleanupCompletions.append(completion)
            }
            lock.unlock()
            if let completion, !pending {
                completion()
            }
            return
        }
        let h = handle
        let box = callbackBox
        handle = 0
        box?.beginClosing()
        let insideCallback = box?.isCurrentThreadInCallback ?? false
        let mainThreadWithActiveCallbacks = Thread.isMainThread
            && (activeCalls > 0 || (box?.activeCallbackCount ?? 0) > 0)
        let deferred = insideCallback || mainThreadWithActiveCallbacks
        if deferred {
            callbackBox = nil
            pendingCleanupCount += 1
            if let completion {
                cleanupCompletions.append(completion)
            }
            let retainer = CallbackBoxRetainer(box)
            lock.unlock()
            callbackCleanupQueue.async { [weak self] in
                gui_session_clear_callbacks(h)
                if let self {
                    self.lock.lock()
                    while self.activeCalls > 0 {
                        self.lock.wait()
                    }
                    self.lock.unlock()
                }
                gui_session_release(h)
                retainer.box = nil
                self?.finishPendingCleanup()
            }
            return
        }
        lock.unlock()

        gui_session_clear_callbacks(h)
        lock.lock()
        while activeCalls > 0 {
            lock.wait()
        }
        lock.unlock()
        gui_session_release(h)

        var runNow: (() -> Void)?
        lock.lock()
        if callbackBox === box {
            callbackBox = nil
        }
        if pendingCleanupCount > 0, let completion {
            cleanupCompletions.append(completion)
        } else {
            runNow = completion
        }
        lock.unlock()
        withExtendedLifetime(box) {}
        runNow?()
    }
}

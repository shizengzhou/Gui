import AppKit
import Foundation
import GuiCoreFFI
import UniformTypeIdentifiers

/// Clipboard destinations normalized by libghostty-vt. Named separately from
/// the C `GhosttyClipboardLocation` enum so the Swift and C declarations do not
/// collide at the module boundary.
public enum GuiClipboardLocation: Equatable, Sendable {
    case standard
    case selection
    case primary
}

public struct GuiClipboardReadRequest: Equatable, Sendable {
    public var location: GuiClipboardLocation
    public var mimes: [String]
    public var list: Bool
    public var name: String
    public var granted: Bool
    public var canRemember: Bool

    public init(
        location: GuiClipboardLocation,
        mimes: [String],
        list: Bool = false,
        name: String = "",
        granted: Bool = false,
        canRemember: Bool = false
    ) {
        self.location = location
        self.mimes = mimes
        self.list = list
        self.name = name
        self.granted = granted
        self.canRemember = canRemember
    }
}

public struct GuiClipboardRepresentation: Equatable, Sendable {
    public var mime: String
    public var data: Data

    public init(mime: String, data: Data) {
        self.mime = mime
        self.data = data
    }
}

public struct GuiClipboardSnapshot: Equatable, Sendable {
    public var contents: [GuiClipboardRepresentation]
    public var available: [String]

    public init(contents: [GuiClipboardRepresentation] = [], available: [String] = []) {
        self.contents = contents
        self.available = available
    }
}

public struct GuiClipboardReadDecision: Equatable, Sendable {
    public var allow: Bool
    public var remember: Bool

    public init(allow: Bool, remember: Bool = false) {
        self.allow = allow
        self.remember = remember
    }
}

/// Returns a snapshot for a request, or nil when the tested location/backend
/// cannot serve clipboard reads at all (for example macOS primary selection).
public struct GuiClipboardWriteRequest: Equatable, Sendable {
    public var location: GuiClipboardLocation
    public var contents: [GuiClipboardRepresentation]
    public var name: String
    public var granted: Bool
    public var canRemember: Bool

    public init(
        location: GuiClipboardLocation,
        contents: [GuiClipboardRepresentation],
        name: String = "",
        granted: Bool = false,
        canRemember: Bool = false
    ) {
        self.location = location
        self.contents = contents
        self.name = name
        self.granted = granted
        self.canRemember = canRemember
    }
}

public struct GuiClipboardWriteDecision: Equatable, Sendable {
    public var allow: Bool
    public var remember: Bool

    public init(allow: Bool, remember: Bool = false) {
        self.allow = allow
        self.remember = remember
    }
}

/// Answers the permission prompt for a clipboard write. Called from the
/// parser thread; implementations must not deadlock against the main thread.
public typealias GuiClipboardWriteConfirmation = (GuiClipboardWriteRequest) -> GuiClipboardWriteDecision

/// Commits a permitted clipboard write. `contents` empty means clear the
/// destination. Returns false on I/O failure.
public typealias GuiClipboardWriter = (GuiClipboardLocation, [GuiClipboardRepresentation]) -> Bool

public typealias GuiClipboardReader = (GuiClipboardReadRequest) -> GuiClipboardSnapshot?

/// Answers the permission prompt for a read. Called from the parser thread.
/// Implementations must not perform a synchronous wait on the main thread when
/// they are themselves on the main thread.
public typealias GuiClipboardConfirmation = (GuiClipboardReadRequest, GuiClipboardSnapshot) -> GuiClipboardReadDecision

/// Pasteboard semantics and default read/confirmation implementations matching
/// Ghostty's macOS app.
public enum GuiClipboardSupport {
    /// Characters Ghostty escapes when a copied file is inserted as text.
    private static let escapeCharacters = "\\ ()[]{}<>\"'`!#$&;|*?\t"

    public static func shellEscape(_ value: String) -> String {
        var result = value
        for char in escapeCharacters {
            result = result.replacingOccurrences(of: String(char), with: "\\\(char)")
        }
        return result
    }

    public static func pasteboardType(forMIME mime: String) -> NSPasteboard.PasteboardType {
        if mime == "text/plain" { return .string }
        if let utType = UTType(mimeType: mime) {
            return NSPasteboard.PasteboardType(utType.identifier)
        }
        return NSPasteboard.PasteboardType(mime)
    }

    public static func pasteboard(for location: GuiClipboardLocation) -> NSPasteboard? {
        switch location {
        case .standard:
            return .general
        case .selection:
            return NSPasteboard(name: .init("com.mitchellh.ghostty.selection"))
        case .primary:
            return nil
        }
    }

    public static func opinionatedStringContents(of pasteboard: NSPasteboard) -> String? {
        let strings: [String] = (pasteboard.pasteboardItems ?? []).compactMap { item in
            if let plist = item.propertyList(forType: .fileURL),
               let fileURL = NSURL(pasteboardPropertyList: plist, ofType: .fileURL) as URL?,
               fileURL.isFileURL
            {
                return shellEscape(fileURL.path)
            }
            return item.string(forType: .string)
        }
        guard !strings.isEmpty else { return nil }
        return strings.joined(separator: " ")
    }

    private static func fileURLs(of pasteboard: NSPasteboard) -> [URL] {
        (pasteboard.pasteboardItems ?? []).compactMap { item in
            guard let plist = item.propertyList(forType: .fileURL),
                  let url = NSURL(pasteboardPropertyList: plist, ofType: .fileURL) as URL?,
                  url.isFileURL
            else { return nil }
            return url
        }
    }

    public static func data(of pasteboard: NSPasteboard, forMIME mime: String) -> Data? {
        switch mime {
        case "text/plain":
            guard let str = opinionatedStringContents(of: pasteboard) else { return nil }
            return Data(str.utf8)
        case "text/uri-list":
            let urls = fileURLs(of: pasteboard)
            guard !urls.isEmpty else { return nil }
            return Data(urls.map { $0.absoluteString + "\r\n" }.joined().utf8)
        default:
            return pasteboard.data(forType: pasteboardType(forMIME: mime))
        }
    }

    public static func availableMIMEs(of pasteboard: NSPasteboard) -> [String] {
        var result: [String] = []
        var seen = Set<String>()
        let availableTypes = pasteboard.types ?? []
        let mapMIME: (NSPasteboard.PasteboardType) -> String? = { type in
            guard let mime = UTType(type.rawValue)?.preferredMIMEType else { return nil }
            return mime == "text/plain;charset=utf-8" ? "text/plain" : mime
        }

        let hasFileURL = availableTypes.contains(.fileURL)
        let hasPlainText = hasFileURL || availableTypes.contains { mapMIME($0) == "text/plain" }
        if hasPlainText {
            result.append("text/plain")
            seen.insert("text/plain")
        }
        if hasFileURL {
            result.append("text/uri-list")
            seen.insert("text/uri-list")
        }
        for type in availableTypes {
            guard let mime = mapMIME(type), !seen.contains(mime) else { continue }
            seen.insert(mime)
            result.append(mime)
        }
        return result
    }

    /// Reads only the requested MIME representations, deduplicated, preserving
    /// request order. The listing is collected only when requested.
    public static func snapshot(of pasteboard: NSPasteboard, for request: GuiClipboardReadRequest) -> GuiClipboardSnapshot {
        var contents: [GuiClipboardRepresentation] = []
        var seen = Set<String>()
        for mime in request.mimes {
            guard !seen.contains(mime) else { continue }
            seen.insert(mime)
            if let data = data(of: pasteboard, forMIME: mime) {
                contents.append(GuiClipboardRepresentation(mime: mime, data: data))
            }
        }
        let available = request.list ? availableMIMEs(of: pasteboard) : []
        return GuiClipboardSnapshot(contents: contents, available: available)
    }

    public static func defaultReader(_ request: GuiClipboardReadRequest) -> GuiClipboardSnapshot? {
        guard let pasteboard = pasteboard(for: request.location) else { return nil }
        return snapshot(of: pasteboard, for: request)
    }

    /// Default confirmation. With no AppKit application (tests, headless
    /// sessions) this denies instead of blocking. On the parser thread it
    /// dispatches the alert asynchronously to the main queue and waits on a
    /// bounded semaphore: it never calls `DispatchQueue.main.sync`, which
    /// would deadlock against the session's terminal lock.
    public static func defaultConfirmation(
        request: GuiClipboardReadRequest,
        snapshot: GuiClipboardSnapshot,
        timeout: TimeInterval = 30.0
    ) -> GuiClipboardReadDecision {
        if Thread.isMainThread {
            return presentConfirmationOnMain(request: request, snapshot: snapshot)
        }
        if NSApp == nil || NSApp?.isRunning != true {
            return GuiClipboardReadDecision(allow: false)
        }
        let semaphore = DispatchSemaphore(value: 0)
        let box = NSLock()
        var decision = GuiClipboardReadDecision(allow: false)
        DispatchQueue.main.async {
            let result = presentConfirmationOnMain(request: request, snapshot: snapshot)
            box.lock()
            decision = result
            box.unlock()
            semaphore.signal()
        }
        if semaphore.wait(timeout: .now() + timeout) == .success {
            box.lock()
            defer { box.unlock() }
            return decision
        }
        return GuiClipboardReadDecision(allow: false)
    }

    private static func interactiveWindow() -> NSWindow? {
        guard let app = NSApp, app.isRunning, app.activationPolicy() == .regular else {
            return nil
        }
        if let window = app.mainWindow, window.isVisible, window.attachedSheet == nil {
            return window
        }
        if let window = app.keyWindow, window.isVisible, window.attachedSheet == nil {
            return window
        }
        return app.windows.first { $0.isVisible && $0.attachedSheet == nil }
    }

    static func makeConfirmationAlert(
        request: GuiClipboardReadRequest,
        snapshot: GuiClipboardSnapshot
    ) -> (NSAlert, NSButton?) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Authorize Clipboard Access"
        alert.informativeText = """
        An application is attempting to read from the clipboard.
        The current clipboard contents are shown below.

        \(previewText(for: snapshot))
        """
        alert.addButton(withTitle: "Allow")
        alert.addButton(withTitle: "Deny")
        if !alert.buttons.isEmpty {
            alert.buttons[0].keyEquivalent = "\r"
            if alert.buttons.count > 1 {
                alert.buttons[1].keyEquivalent = "\u{1b}"
            }
        }
        var rememberCheckbox: NSButton?
        if request.canRemember {
            let checkbox = NSButton(checkboxWithTitle: "Remember this choice for the session", target: nil, action: nil)
            checkbox.state = .off
            alert.accessoryView = checkbox
            rememberCheckbox = checkbox
        }
        return (alert, rememberCheckbox)
    }

    static func presentConfirmationOnMain(
        request: GuiClipboardReadRequest,
        snapshot: GuiClipboardSnapshot
    ) -> GuiClipboardReadDecision {
        guard interactiveWindow() != nil else {
            return GuiClipboardReadDecision(allow: false)
        }
        let (alert, rememberCheckbox) = makeConfirmationAlert(request: request, snapshot: snapshot)
        let allow = alert.runModal() == .alertFirstButtonReturn
        let remember = allow && rememberCheckbox?.state == .on
        return GuiClipboardReadDecision(allow: allow, remember: remember)
    }

    /// Presents the confirmation as a window sheet and returns immediately.
    /// Using a sheet instead of a blocking modal loop keeps the main run loop
    /// free to service the completion handler even if a main-thread caller is
    /// briefly waiting for the terminal lock while the parser answers a read.
    static func presentConfirmationSheetOnMain(
        request: GuiClipboardReadRequest,
        snapshot: GuiClipboardSnapshot,
        completion: @escaping (GuiClipboardReadDecision) -> Void
    ) {
        guard let window = interactiveWindow() else {
            completion(GuiClipboardReadDecision(allow: false))
            return
        }
        let (alert, rememberCheckbox) = makeConfirmationAlert(request: request, snapshot: snapshot)
        alert.beginSheetModal(for: window) { response in
            let allow = response == .alertFirstButtonReturn
            let remember = allow && rememberCheckbox?.state == .on
            completion(GuiClipboardReadDecision(allow: allow, remember: remember))
        }
    }

    /// Writes the representations to the pasteboard on the main thread. Only
    /// text representations are supported (matching the previous behavior).
    public static func defaultWriter(
        location: GuiClipboardLocation,
        contents: [GuiClipboardRepresentation]
    ) -> Bool {
        guard let pasteboard = pasteboard(for: location) else { return false }
        if contents.isEmpty {
            DispatchQueue.main.async {
                pasteboard.clearContents()
            }
            return true
        }
        guard let rep = GhosttyClipboardWriteBridge.textRepresentation(in: contents),
              let text = String(data: rep.data, encoding: .utf8)
        else {
            return false
        }
        DispatchQueue.main.async {
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
        }
        return true
    }

    public static func makeWriteConfirmationAlert(
        request: GuiClipboardWriteRequest
    ) -> (NSAlert, NSButton?) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Authorize Clipboard Write"
        alert.informativeText = """
        An application is attempting to write to the clipboard.
        The data to be written is shown below.

        \(previewText(for: request))
        """
        alert.addButton(withTitle: "Allow")
        alert.addButton(withTitle: "Deny")
        if !alert.buttons.isEmpty {
            alert.buttons[0].keyEquivalent = "\r"
            if alert.buttons.count > 1 {
                alert.buttons[1].keyEquivalent = "\u{1b}"
            }
        }
        var rememberCheckbox: NSButton?
        if request.canRemember {
            let checkbox = NSButton(
                checkboxWithTitle: "Remember this choice for the session",
                target: nil,
                action: nil
            )
            checkbox.state = .off
            alert.accessoryView = checkbox
            rememberCheckbox = checkbox
        }
        return (alert, rememberCheckbox)
    }

    static func presentWriteConfirmationOnMain(
        request: GuiClipboardWriteRequest
    ) -> GuiClipboardWriteDecision {
        guard interactiveWindow() != nil else {
            return GuiClipboardWriteDecision(allow: false)
        }
        let (alert, rememberCheckbox) = makeWriteConfirmationAlert(request: request)
        let allow = alert.runModal() == .alertFirstButtonReturn
        let remember = allow && rememberCheckbox?.state == .on
        return GuiClipboardWriteDecision(allow: allow, remember: remember)
    }

    static func presentWriteConfirmationSheetOnMain(
        request: GuiClipboardWriteRequest,
        completion: @escaping (GuiClipboardWriteDecision) -> Void
    ) {
        guard let window = interactiveWindow() else {
            completion(GuiClipboardWriteDecision(allow: false))
            return
        }
        let (alert, rememberCheckbox) = makeWriteConfirmationAlert(request: request)
        alert.beginSheetModal(for: window) { response in
            let allow = response == .alertFirstButtonReturn
            let remember = allow && rememberCheckbox?.state == .on
            completion(GuiClipboardWriteDecision(allow: allow, remember: remember))
        }
    }

    public static func defaultWriteConfirmation(
        request: GuiClipboardWriteRequest,
        timeout: TimeInterval = 30.0
    ) -> GuiClipboardWriteDecision {
        if Thread.isMainThread {
            return presentWriteConfirmationOnMain(request: request)
        }
        if NSApp == nil || NSApp?.isRunning != true {
            return GuiClipboardWriteDecision(allow: false)
        }
        let semaphore = DispatchSemaphore(value: 0)
        let box = NSLock()
        var decision = GuiClipboardWriteDecision(allow: false)
        DispatchQueue.main.async {
            let result = presentWriteConfirmationOnMain(request: request)
            box.lock()
            decision = result
            box.unlock()
            semaphore.signal()
        }
        if semaphore.wait(timeout: .now() + timeout) == .success {
            box.lock()
            defer { box.unlock() }
            return decision
        }
        return GuiClipboardWriteDecision(allow: false)
    }

    private static func previewText(for request: GuiClipboardWriteRequest) -> String {
        if request.contents.isEmpty {
            return "(clear clipboard)"
        }
        if let rep = GhosttyClipboardWriteBridge.textRepresentation(in: request.contents),
           let text = String(data: rep.data, encoding: .utf8)
        {
            return String(text.prefix(4000))
        }
        return request.contents.map { "\($0.mime) (\($0.data.count) bytes)" }.joined(separator: "\n")
    }

    private static func previewText(for snapshot: GuiClipboardSnapshot) -> String {
        if let text = snapshot.contents.first(where: { $0.mime == "text/plain" }),
           let str = String(data: text.data, encoding: .utf8)
        {
            return String(str.prefix(4000))
        }
        if !snapshot.contents.isEmpty {
            return snapshot.contents.map { "\($0.mime) (\($0.data.count) bytes)" }.joined(separator: "\n")
        }
        if !snapshot.available.isEmpty {
            return snapshot.available.joined(separator: "\n")
        }
        return "(empty)"
    }
}

/// Maps a clipboard read request to the libghostty-vt C structures and back.
/// Kept separate from the session so the exact reply order/filtering rules can
/// be unit-tested without a terminal.
public enum GhosttyClipboardReadBridge {
    public struct Outcome: Equatable {
        public var result: GhosttyClipboardReadResult
        public var contents: [GuiClipboardRepresentation]
        public var available: [String]
        public var remember: Bool
    }

    /// Decides what a callback should answer. The logic mirrors Ghostty's
    /// macOS app plus Surface clipboard policy:
    /// - deny rejects without reading clipboard data or prompting;
    /// - allow reads and serves requested representations in request order;
    /// - ask does not prompt for a targets-only Kitty listing (`mimes` empty),
    ///   a grant-carrying request (`granted`), or an empty non-listing read
    ///   (which is answered successfully with no representations);
    /// - empty, non-listing reads are successful empty results, matching
    ///   Ghostty's UNAVAILABLE handling (OSC 52 still gets an empty reply and
    ///   Kitty gets OK/DONE with no DATA).
    public static func evaluate(
        request: GuiClipboardReadRequest,
        policy: ClipboardReadPolicy,
        reader: GuiClipboardReader,
        confirmation: GuiClipboardConfirmation
    ) -> Outcome {
        if policy == .deny {
            return Outcome(
                result: GHOSTTY_CLIPBOARD_READ_RESULT_DENIED,
                contents: [],
                available: [],
                remember: false
            )
        }
        guard let snapshot = reader(request) else {
            return Outcome(
                result: GHOSTTY_CLIPBOARD_READ_RESULT_UNSUPPORTED,
                contents: [],
                available: [],
                remember: false
            )
        }

        let needsPrompt: Bool
        switch policy {
        case .allow:
            needsPrompt = false
        case .deny:
            needsPrompt = false
        case .ask:
            let emptyNonListing = snapshot.contents.isEmpty && !request.list
            if emptyNonListing || request.mimes.isEmpty || request.granted {
                needsPrompt = false
            } else {
                needsPrompt = true
            }
        }

        var remember = false
        if needsPrompt {
            let decision = confirmation(request, snapshot)
            guard decision.allow else {
                return Outcome(
                    result: GHOSTTY_CLIPBOARD_READ_RESULT_DENIED,
                    contents: [],
                    available: [],
                    remember: false
                )
            }
            remember = decision.remember && request.canRemember
        }

        var contents: [GuiClipboardRepresentation] = []
        var seen = Set<String>()
        for mime in request.mimes {
            guard !seen.contains(mime) else { continue }
            seen.insert(mime)
            guard let match = snapshot.contents.first(where: { $0.mime == mime }) else { continue }
            contents.append(match)
        }
        let available = request.list ? snapshot.available : []
        return Outcome(
            result: GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS,
            contents: contents,
            available: available,
            remember: remember
        )
    }
}


/// Maps a clipboard write request to policy decisions and libghostty-vt
/// result codes.
public enum GhosttyClipboardWriteBridge {
    public struct Outcome: Equatable {
        public var result: GhosttyClipboardWriteResult
        public var remember: Bool
        public var text: String?
    }

    /// Picks the text representation Gui can commit to the pasteboard.
    public static func textRepresentation(
        in contents: [GuiClipboardRepresentation]
    ) -> GuiClipboardRepresentation? {
        if let plain = contents.first(where: { $0.mime == "text/plain" }) {
            return plain
        }
        return contents.first(where: { $0.mime.hasPrefix("text/") || $0.mime.isEmpty })
    }

    /// Evaluates policy, destination/MIME support, confirmation and the
    /// success/remember flags. `deny` wins before any support check, matching
    /// Ghostty's early EPERM for Kitty writes and skipped writes for OSC 52.
    public static func evaluate(
        request: GuiClipboardWriteRequest,
        policy: ClipboardReadPolicy,
        confirmation: GuiClipboardWriteConfirmation
    ) -> Outcome {
        if policy == .deny {
            return Outcome(result: GHOSTTY_CLIPBOARD_WRITE_RESULT_DENIED, remember: false, text: nil)
        }
        switch request.location {
        case .standard, .selection:
            break
        case .primary:
            return Outcome(result: GHOSTTY_CLIPBOARD_WRITE_RESULT_UNSUPPORTED, remember: false, text: nil)
        }

        var text: String?
        if !request.contents.isEmpty {
            guard let rep = textRepresentation(in: request.contents) else {
                return Outcome(result: GHOSTTY_CLIPBOARD_WRITE_RESULT_UNSUPPORTED, remember: false, text: nil)
            }
            guard let decoded = String(data: rep.data, encoding: .utf8) else {
                return Outcome(result: GHOSTTY_CLIPBOARD_WRITE_RESULT_INVALID_DATA, remember: false, text: nil)
            }
            text = decoded
        }

        var remember = false
        if policy == .ask, !request.granted {
            let decision = confirmation(request)
            guard decision.allow else {
                return Outcome(result: GHOSTTY_CLIPBOARD_WRITE_RESULT_DENIED, remember: false, text: nil)
            }
            remember = decision.remember && request.canRemember
        }
        return Outcome(result: GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS, remember: remember, text: text)
    }
}

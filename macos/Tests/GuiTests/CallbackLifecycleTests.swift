import Foundation
import GuiCore
import GuiCoreFFI
import XCTest
@testable import Gui

private final class CallbackCounters {
    private let lock = NSLock()
    private var wake = 0
    private var write = 0
    private var clipboardRead = 0
    private var clipboardWrite = 0

    func incWake() { lock.lock(); wake += 1; lock.unlock() }
    func incWrite() { lock.lock(); write += 1; lock.unlock() }
    func incClipboardRead() { lock.lock(); clipboardRead += 1; lock.unlock() }
    func incClipboardWrite() { lock.lock(); clipboardWrite += 1; lock.unlock() }

    func snapshot() -> (Int, Int, Int, Int) {
        lock.lock()
        defer { lock.unlock() }
        return (wake, write, clipboardRead, clipboardWrite)
    }
}

private final class LockedFlag {
    private let lock = NSLock()
    private var value = false

    func set(_ newValue: Bool) {
        lock.lock()
        value = newValue
        lock.unlock()
    }

    var get: Bool {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}

private final class LockedStrings {
    private let lock = NSLock()
    private var values: [String] = []

    func append(_ value: String) {
        lock.lock()
        values.append(value)
        lock.unlock()
    }

    var snapshot: [String] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }
}

private final class SessionBox {
    var session: GuiCoreSession?
}

private final class DeinitToken {
    private let lock = NSLock()
    private var _deinitCount = 0
    var alive = true

    var deinitCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return _deinitCount
    }

    deinit {
        alive = false
        lock.lock()
        _deinitCount += 1
        lock.unlock()
    }
}

private final class ReplyStorage {
    let content: UnsafeMutablePointer<GuiClipboardContent>
    let mime: UnsafeMutablePointer<UInt8>
    let data: UnsafeMutablePointer<UInt8>
    var alive = true

    init(mimeText: String, dataBytes: [UInt8]) {
        mime = UnsafeMutablePointer<UInt8>.allocate(capacity: mimeText.utf8.count)
        let mimeBytes = Array(mimeText.utf8)
        for (i, byte) in mimeBytes.enumerated() { mime[i] = byte }
        data = UnsafeMutablePointer<UInt8>.allocate(capacity: dataBytes.count)
        for (i, byte) in dataBytes.enumerated() { data[i] = byte }
        content = UnsafeMutablePointer<GuiClipboardContent>.allocate(capacity: 1)
        content.initialize(to: GuiClipboardContent(
            mime: GuiClipboardString(ptr: mime, len: mimeBytes.count),
            data: GuiClipboardString(ptr: data, len: dataBytes.count)
        ))
    }

    deinit {
        alive = false
        content.deinitialize(count: 1)
        content.deallocate()
        mime.deallocate()
        data.deallocate()
    }
}

final class CallbackLifecycleTests: XCTestCase {
    private func triggerAll(_ session: GuiCoreSession) throws {
        try session.feedVT("wake\r\n")
        try session.writeInput("out")
        try session.feedVT("\u{1b}]52;c;aGVsbG8=\u{1b}\\")
        try session.feedVT("\u{1b}]52;c;?\u{1b}\\")
    }

    func testClearCallbacksStopsAllFourHostCallbacks() throws {
        let counters = CallbackCounters()
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in counters.incWake() },
            onWriteOutput: { _ in counters.incWrite() },
            onClipboardRead: { _, reply in
                counters.incClipboardRead()
                reply.pointee.result = 1
                return 1
            },
            onClipboardWrite: { _, reply in
                counters.incClipboardWrite()
                reply.pointee.result = 1
                return 1
            }
        )
        defer { session.close() }

        try triggerAll(session)
        let initial = counters.snapshot()
        XCTAssertGreaterThan(initial.0, 0, "wake callback should fire")
        XCTAssertGreaterThan(initial.1, 0, "write-output callback should fire")
        XCTAssertGreaterThan(initial.2, 0, "clipboard-read callback should fire")
        XCTAssertGreaterThan(initial.3, 0, "clipboard-write callback should fire")

        try session.clearCallbacks()
        try triggerAll(session)
        let after = counters.snapshot()
        XCTAssertEqual(after.0, initial.0, "wake must not enter host after clear")
        XCTAssertEqual(after.1, initial.1, "write-output must not enter host after clear")
        XCTAssertEqual(after.2, initial.2, "clipboard-read must not enter host after clear")
        XCTAssertEqual(after.3, initial.3, "clipboard-write must not enter host after clear")
    }

    func testClearCallbacksFromInsideCallbackAcceptsPendingStatus() throws {
        let counters = CallbackCounters()
        let box = SessionBox()
        let callbackDone = DispatchSemaphore(value: 0)
        let errors = LockedStrings()
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                counters.incWake()
                do {
                    _ = try box.session?.clearCallbacks()
                } catch {
                    errors.append("\(error)")
                }
                callbackDone.signal()
            }
        )
        box.session = session
        defer { session.close() }

        try session.feedVT("first\r\n")
        XCTAssertEqual(callbackDone.wait(timeout: .now() + 1), .success)
        XCTAssertTrue(errors.snapshot.isEmpty, "clearCallbacks inside callback threw: \(errors.snapshot)")
        XCTAssertEqual(counters.snapshot().0, 1)
        try session.feedVT("second\r\n")
        XCTAssertEqual(counters.snapshot().0, 1, "deferred clear must stop later callbacks")
    }

    func testInFlightCallbackBlocksClearUntilExit() throws {
        let entered = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let wakeCount = LockedFlag()
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                wakeCount.set(true)
                entered.signal()
                _ = release.wait(timeout: .now() + 5)
            }
        )
        defer { session.close() }

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            try? session.feedVT("inflight\r\n")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        let clearDone = LockedFlag()
        let clearQueue = DispatchQueue(label: "gui.test.clear-callbacks")
        clearQueue.async {
            _ = try? session.clearCallbacks()
            clearDone.set(true)
        }
        Thread.sleep(forTimeInterval: 0.08)
        XCTAssertFalse(clearDone.get, "clearCallbacks returned while callback was in flight")

        try session.feedVT("during-clear\r\n")
        XCTAssertEqual(wakeCount.get, true)

        release.signal()
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 3), .success)
        let deadline = Date().addingTimeInterval(2)
        while !clearDone.get && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.005)
        }
        XCTAssertTrue(clearDone.get, "clearCallbacks did not finish after callback exited")
    }

    func testCloseFromInsideCallbackIsDeferredAndStopsNewCalls() throws {
        let box = SessionBox()
        let callbackDone = DispatchSemaphore(value: 0)
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                box.session?.close()
                callbackDone.signal()
            }
        )
        box.session = session

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            try? session.feedVT("close-in-callback\r\n")
        }

        XCTAssertEqual(callbackDone.wait(timeout: .now() + 2), .success, "close inside callback deadlocked")
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 2), .success)
        XCTAssertTrue(session.isClosed)
        XCTAssertThrowsError(try session.feedVT("after-close")) { error in
            XCTAssertEqual(error as? GuiCoreError, .invalidHandle)
        }
        Thread.sleep(forTimeInterval: 0.05)
    }

    func testFeedFrameReadAndCloseConcurrently() throws {
        let session = try GuiCoreSession(cols: 80, rows: 24, onWake: { _ in })
        let errors = LockedStrings()
        let workers = DispatchGroup()

        for worker in 0..<4 {
            workers.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                defer { workers.leave() }
                var iteration = 0
                while iteration < 500 && !session.isClosed {
                    iteration += 1
                    do {
                        switch worker {
                        case 0:
                            try session.feedVT("chunk-\(iteration)-中文\r\n")
                        case 1:
                            let frame = try session.acquireFrame()
                            _ = frame.fullText()
                        case 2:
                            _ = try session.format(emit: 0, selectionOnly: false)
                        default:
                            _ = try session.snapshotEncode()
                        }
                    } catch let error as GuiCoreError {
                        if error != .invalidHandle {
                            errors.append("worker \(worker): \(error)")
                        }
                        break
                    } catch {
                        errors.append("worker \(worker): \(error)")
                        break
                    }
                }
            }
        }

        // Let workers get in flight before racing close against them.
        Thread.sleep(forTimeInterval: 0.01)
        let closeDone = XCTestExpectation(description: "close finishes")
        DispatchQueue.global(qos: .userInitiated).async {
            session.close()
            closeDone.fulfill()
        }
        wait(for: [closeDone], timeout: 5)
        XCTAssertEqual(workers.wait(timeout: .now() + 5), .success)
        XCTAssertTrue(errors.snapshot.isEmpty, "unexpected errors: \(errors.snapshot)")
        XCTAssertTrue(session.isClosed)
        XCTAssertThrowsError(try session.feedVT("after-close")) { error in
            XCTAssertEqual(error as? GuiCoreError, .invalidHandle)
        }
    }

    func testCloseFromInsideClipboardCallbackIsDeferred() throws {
        let box = SessionBox()
        let entered = DispatchSemaphore(value: 0)
        let finished = DispatchSemaphore(value: 0)
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onClipboardRead: { _, reply in
                entered.signal()
                box.session?.close()
                reply.pointee.result = 1
                finished.signal()
                return 1
            }
        )
        box.session = session

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            try? session.feedVT("\u{1b}]52;c;?\u{1b}\\")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)
        XCTAssertEqual(finished.wait(timeout: .now() + 2), .success, "close inside clipboard callback deadlocked")
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 2), .success)
        XCTAssertTrue(session.isClosed)
        XCTAssertThrowsError(try session.feedVT("after-close")) { error in
            XCTAssertEqual(error as? GuiCoreError, .invalidHandle)
        }
        Thread.sleep(forTimeInterval: 0.05)
    }

    func testMainThreadClearCallbacksWithInFlightCallbackReportsDeferredAndCompletes() throws {
        let entered = DispatchSemaphore(value: 0)
        let mainSignal = DispatchSemaphore(value: 0)
        let mainWork = expectation(description: "main work ran")
        let counters = CallbackCounters()
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                counters.incWake()
                entered.signal()
                DispatchQueue.main.async {
                    mainSignal.signal()
                    mainWork.fulfill()
                }
                _ = mainSignal.wait(timeout: .now() + 3)
            }
        )
        defer { session.close() }

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            try? session.feedVT("main-clear\r\n")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        let result = try session.clearCallbacks()
        XCTAssertEqual(result, .deferred, "main-thread clear with an in-flight callback must report deferred")
        XCTAssertTrue(session.isCallbackCleanupPending)
        XCTAssertTrue(session.waitForCallbackCleanup(timeout: 3), "deferred cleanup did not complete")
        wait(for: [mainWork], timeout: 1)
        XCTAssertFalse(session.isCallbackCleanupPending)
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 2), .success)
        XCTAssertEqual(counters.snapshot().0, 1)

        try session.feedVT("after-clear\r\n")
        XCTAssertEqual(counters.snapshot().0, 1, "callback must not fire after deferred clear completes")
    }

    func testMainThreadCloseWithInFlightCallbackCanWaitForCompletion() throws {
        let entered = DispatchSemaphore(value: 0)
        let mainSignal = DispatchSemaphore(value: 0)
        let mainWork = expectation(description: "main work ran")
        weak var weakToken: DeinitToken?
        let session: GuiCoreSession
        do {
            let token = DeinitToken()
            weakToken = token
            session = try GuiCoreSession(
                cols: 80,
                rows: 24,
                onWake: { _ in
                    _ = token.alive
                    entered.signal()
                    DispatchQueue.main.async {
                        mainSignal.signal()
                        mainWork.fulfill()
                    }
                    _ = mainSignal.wait(timeout: .now() + 3)
                }
            )
        }

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            try? session.feedVT("main-close\r\n")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        session.close()
        XCTAssertTrue(session.isClosed)
        XCTAssertTrue(session.isCallbackCleanupPending)
        XCTAssertTrue(session.waitForCallbackCleanup(timeout: 3), "deferred close cleanup did not complete")
        XCTAssertFalse(session.isCallbackCleanupPending)
        XCTAssertNil(weakToken, "callback box must be released before cleanup reports completion")
        wait(for: [mainWork], timeout: 1)
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 2), .success)
    }

    func testClipboardConfirmationWaitingMainThreadWhileClosingDoesNotDeadlock() throws {
        let entered = DispatchSemaphore(value: 0)
        let mainWork = expectation(description: "main work ran")
        let callbackFinished = expectation(description: "clipboard callback finished")
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onClipboardRead: { _, reply in
                entered.signal()
                let mainSignal = DispatchSemaphore(value: 0)
                DispatchQueue.main.async {
                    mainSignal.signal()
                    mainWork.fulfill()
                }
                _ = mainSignal.wait(timeout: .now() + 3)
                reply.pointee.result = 1
                callbackFinished.fulfill()
                return 1
            }
        )

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            try? session.feedVT("\u{1b}]52;c;?\u{1b}\\")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        // Main-thread close must return instead of waiting for a callback that
        // needs the main queue to make progress.
        session.close()
        XCTAssertTrue(session.isClosed)
        wait(for: [mainWork, callbackFinished], timeout: 4)
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 2), .success)
    }

    func testCallbackBoxAndReplyStorageSurviveDeferredClose() throws {
        let entered = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let callbackFinished = DispatchSemaphore(value: 0)
        weak var weakToken: DeinitToken?
        weak var weakStorage: ReplyStorage?
        let session: GuiCoreSession
        do {
            let token = DeinitToken()
            let storage = ReplyStorage(mimeText: "text/plain", dataBytes: Array("reply-data".utf8))
            weakToken = token
            weakStorage = storage
            session = try GuiCoreSession(
                cols: 80,
                rows: 24,
                onClipboardRead: { _, reply in
                    _ = token.alive
                    entered.signal()
                    _ = release.wait(timeout: .now() + 5)
                    XCTAssertTrue(storage.alive, "reply storage freed while callback in flight")
                    reply.pointee.result = 0
                    reply.pointee.contents = UnsafePointer(storage.content)
                    reply.pointee.contents_len = 1
                    reply.pointee.available = nil
                    reply.pointee.available_len = 0
                    reply.pointee.remember = 0
                    callbackFinished.signal()
                    return 1
                }
            )
        }
        defer { session.close() }

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            try? session.feedVT("\u{1b}]52;c;?\u{1b}\\")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        session.close()
        XCTAssertTrue(session.isClosed)
        XCTAssertNotNil(weakToken, "callback box token released during close while callback still running")
        XCTAssertNotNil(weakStorage, "reply storage released during close while callback still running")
        release.signal()
        XCTAssertEqual(callbackFinished.wait(timeout: .now() + 3), .success)
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 3), .success)

        let deadline = Date().addingTimeInterval(3)
        while (weakToken != nil || weakStorage != nil) && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.005)
        }
        XCTAssertNil(weakToken, "callback box token must be released after callback exits")
        XCTAssertNil(weakStorage, "reply storage must be released with the callback box")
    }

    func testGhosttySessionClipboardConfirmationWaitingMainThreadCloseDoesNotDeadlock() {
        let session = GhosttySession(cols: 40, rows: 10, theme: .createDesign(light: false))
        defer { session.close() }
        let entered = DispatchSemaphore(value: 0)
        let mainSignal = DispatchSemaphore(value: 0)
        let mainWork = expectation(description: "main work ran")
        session.clipboardReadPolicy = .ask
        session.clipboardReadReader = { _ in
            GuiClipboardSnapshot(
                contents: [GuiClipboardRepresentation(mime: "text/plain", data: Data("secret".utf8))],
                available: ["text/plain"]
            )
        }
        session.clipboardReadConfirmation = { _, _ in
            entered.signal()
            DispatchQueue.main.async {
                mainSignal.signal()
                mainWork.fulfill()
            }
            _ = mainSignal.wait(timeout: .now() + 3)
            return GuiClipboardReadDecision(allow: false)
        }

        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            session.feedVT("\u{1b}]52;c;?\u{1b}\\")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)
        session.close()
        wait(for: [mainWork], timeout: 4)
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 2), .success)
    }
}

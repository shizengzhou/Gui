import Foundation
import GuiCore
import XCTest

private final class LockedCounter {
    private let lock = NSLock()
    private var value = 0

    func inc() { lock.lock(); value += 1; lock.unlock() }

    var current: Int {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}

private final class LockedBool {
    private let lock = NSLock()
    private var value = false

    func set(_ newValue: Bool) { lock.lock(); value = newValue; lock.unlock() }

    var get: Bool {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}

private final class SessionBox {
    var session: GuiCoreSession?
}

final class CallbackLifecycleTests: XCTestCase {
    func testClearCallbacksStopsWakeAndWriteOutput() throws {
        let wakes = LockedCounter()
        let writes = LockedCounter()
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in wakes.inc() },
            onWriteOutput: { _ in writes.inc() }
        )
        defer { session.close() }

        try session.feedVT("wake\r\n")
        try session.writeInput("out")
        let wakeBefore = wakes.current
        let writeBefore = writes.current
        XCTAssertGreaterThan(wakeBefore, 0)
        XCTAssertGreaterThan(writeBefore, 0)

        try session.clearCallbacks()
        try session.feedVT("after-clear\r\n")
        try session.writeInput("after-clear")
        XCTAssertEqual(wakes.current, wakeBefore)
        XCTAssertEqual(writes.current, writeBefore)
    }

    func testClearCallbacksFromInsideCallbackAcceptsPending() throws {
        let wakes = LockedCounter()
        let box = SessionBox()
        let done = DispatchSemaphore(value: 0)
        var errorText: String?
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                wakes.inc()
                do {
                    _ = try box.session?.clearCallbacks()
                } catch {
                    errorText = "\(error)"
                }
                done.signal()
            }
        )
        box.session = session
        defer { session.close() }

        try session.feedVT("first\r\n")
        XCTAssertEqual(done.wait(timeout: .now() + 1), .success)
        XCTAssertNil(errorText)
        XCTAssertEqual(wakes.current, 1)
        try session.feedVT("second\r\n")
        XCTAssertEqual(wakes.current, 1)
    }

    func testMainThreadClearWithInFlightCallbackReportsDeferredAndCompletes() throws {
        let entered = DispatchSemaphore(value: 0)
        let mainSignal = DispatchSemaphore(value: 0)
        let mainWork = expectation(description: "main work ran")
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                entered.signal()
                DispatchQueue.main.async {
                    mainSignal.signal()
                    mainWork.fulfill()
                }
                _ = mainSignal.wait(timeout: .now() + 3)
            }
        )
        defer { session.close() }

        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            defer { group.leave() }
            try? session.feedVT("main-clear\r\n")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)
        let result = try session.clearCallbacks()
        XCTAssertEqual(result, .deferred)
        XCTAssertTrue(session.isCallbackCleanupPending)
        XCTAssertTrue(session.waitForCallbackCleanup(timeout: 3))
        wait(for: [mainWork], timeout: 1)
        XCTAssertFalse(session.isCallbackCleanupPending)
        XCTAssertEqual(group.wait(timeout: .now() + 2), .success)
    }

    func testInFlightCallbackBlocksClear() throws {
        let entered = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                entered.signal()
                _ = release.wait(timeout: .now() + 5)
            }
        )
        defer { session.close() }

        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            defer { group.leave() }
            try? session.feedVT("inflight\r\n")
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 2), .success)

        let done = LockedBool()
        DispatchQueue.global().async {
            _ = try? session.clearCallbacks()
            done.set(true)
        }
        Thread.sleep(forTimeInterval: 0.08)
        XCTAssertFalse(done.get)
        release.signal()
        XCTAssertEqual(group.wait(timeout: .now() + 3), .success)
        let deadline = Date().addingTimeInterval(2)
        while !done.get && Date() < deadline { Thread.sleep(forTimeInterval: 0.005) }
        XCTAssertTrue(done.get)
    }

    func testCloseFromInsideCallbackDoesNotDeadlock() throws {
        let box = SessionBox()
        let done = DispatchSemaphore(value: 0)
        let session = try GuiCoreSession(
            cols: 80,
            rows: 24,
            onWake: { _ in
                box.session?.close()
                done.signal()
            }
        )
        box.session = session
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            defer { group.leave() }
            try? session.feedVT("close-in-callback\r\n")
        }
        XCTAssertEqual(done.wait(timeout: .now() + 2), .success)
        XCTAssertEqual(group.wait(timeout: .now() + 2), .success)
        XCTAssertTrue(session.isClosed)
        XCTAssertThrowsError(try session.feedVT("after-close")) { error in
            XCTAssertEqual(error as? GuiCoreError, .invalidHandle)
        }
    }

    func testConcurrentFeedFrameAndClose() throws {
        let session = try GuiCoreSession(cols: 80, rows: 24, onWake: { _ in })
        let errors = LockedCounter()
        let workers = DispatchGroup()
        for worker in 0..<3 {
            workers.enter()
            DispatchQueue.global().async {
                defer { workers.leave() }
                var i = 0
                while i < 300 && !session.isClosed {
                    i += 1
                    do {
                        if worker == 0 {
                            try session.feedVT("chunk-\(i)\r\n")
                        } else if worker == 1 {
                            _ = try session.acquireFrame().fullText()
                        } else {
                            _ = try session.format(emit: 0, selectionOnly: false)
                        }
                    } catch let error as GuiCoreError {
                        if error != .invalidHandle { errors.inc() }
                        break
                    } catch {
                        errors.inc()
                        break
                    }
                }
            }
        }
        Thread.sleep(forTimeInterval: 0.01)
        let closed = expectation(description: "close completes")
        DispatchQueue.global().async {
            session.close()
            closed.fulfill()
        }
        wait(for: [closed], timeout: 5)
        XCTAssertEqual(workers.wait(timeout: .now() + 5), .success)
        XCTAssertEqual(errors.current, 0)
        XCTAssertTrue(session.isClosed)
    }
}

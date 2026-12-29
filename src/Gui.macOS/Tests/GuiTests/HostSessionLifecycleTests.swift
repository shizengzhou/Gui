import Foundation
import GuiCoreFFI
import XCTest
@testable import Gui

private func lifecycleConfig(_ text: String = "") -> GuiConfig {
    var config = GuiConfig()
    config.applyText("shell-integration = off\nscrollback-compression = false\n" + text)
    return config
}

private func waitUntil(
    timeout: TimeInterval = 5.0,
    _ condition: () -> Bool
) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if condition() { return true }
        RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.005))
    }
    return condition()
}

private func frameContains(_ session: GhosttySession, _ needle: String) -> Bool {
    let frame = session.extractFrame()
    return frame.cellsByRow.map { $0.map(\.text).joined() }.joined(separator: "\n").contains(needle)
}

final class HostSessionLifecycleTests: XCTestCase {
    @MainActor
    func testCloseIsIdempotentRejectsInputAndStopsCallbacks() {
        let session = GhosttySession(cols: 40, rows: 8, theme: .createDesign(light: false))
        var titleChanges = 0
        var exits = 0
        session.onTitleChanged = { _ in titleChanges += 1 }
        session.onExited = { _ in exits += 1 }
        session.feedVT("\u{1b}]0;BEFORE\u{07}")

        XCTAssertEqual(session.state, .active)
        XCTAssertTrue(session.isActive)
        XCTAssertTrue(session.isUIAttached)
        XCTAssertEqual(titleChanges, 1)

        session.close()
        XCTAssertEqual(session.state, .closed)
        XCTAssertTrue(session.isClosed)
        XCTAssertFalse(session.isUIAttached)
        session.close()
        XCTAssertEqual(session.state, .closed)

        // New input and UI callbacks are rejected after the final close.
        session.feedVT("\u{1b}]0;AFTER\u{07}AFTER-CLOSE")
        session.writeToPty(Data("typed-after-close".utf8))
        session.writeText("typed-after-close")
        XCTAssertEqual(titleChanges, 1)
        XCTAssertEqual(exits, 0)
        XCTAssertFalse(frameContains(session, "AFTER-CLOSE"))
    }

    @MainActor
    func testStopProcessLeavesTerminalCoreReadableUntilFinalClose() {
        let config = lifecycleConfig()
        let session = GhosttySession(cols: 40, rows: 8, theme: .createDesign(light: false))
        session.applyConfig(config, theme: .createDesign(light: false))
        session.startShell(command: "/bin/cat", workingDirectory: "/tmp")
        XCTAssertTrue(waitUntil { session.state == .active })

        session.stopProcess()
        // Stopping the child process is independent from final destruction:
        // the host session is still active and its VT core is readable.
        XCTAssertEqual(session.state, .active)
        session.feedVT("CORE_STILL_ALIVE")
        XCTAssertTrue(frameContains(session, "CORE_STILL_ALIVE"))

        session.close()
        XCTAssertEqual(session.state, .closed)
        session.close()
        XCTAssertEqual(session.state, .closed)
    }

    @MainActor
    func testNaturalExitDeliversLastOutputBeforeExitNotificationExactlyOnce() {
        let config = lifecycleConfig()
        let session = GhosttySession(cols: 80, rows: 12, theme: .createDesign(light: false))
        session.applyConfig(config, theme: .createDesign(light: false))
        let exited = expectation(description: "shell exit notified")
        var exitCount = 0
        var textAtExit = ""
        session.onExited = { _ in
            exitCount += 1
            let frame = session.extractFrame()
            textAtExit = frame.cellsByRow.map { $0.map(\.text).joined() }.joined(separator: "\n")
            exited.fulfill()
        }

        session.startShell(
            command: "/bin/sh -c 'seq 1 200; printf FINAL_OUTPUT_MARKER'",
            workingDirectory: "/tmp"
        )
        wait(for: [exited], timeout: 5.0)
        XCTAssertEqual(exitCount, 1)
        XCTAssertTrue(textAtExit.contains("200"), "last output lines must be visible before exit notification")
        XCTAssertTrue(textAtExit.contains("FINAL_OUTPUT_MARKER"), "the final output chunk must not be dropped")
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(exitCount, 1, "exit notification must not be duplicated")
        session.close()
        XCTAssertEqual(session.state, .closed)
    }

    @MainActor
    func testPaneCloseUnbindsObserversAndRunsFinalCloseOnce() {
        let config = lifecycleConfig()
        let pane = TerminalPaneModel(
            config: config,
            theme: .createDesign(light: false),
            command: "/bin/cat",
            workingDirectory: "/tmp"
        )
        let token = NSObject()
        var frameCallbacks = 0
        var closeCallbacks = 0
        pane.observeFrames(owner: token) { frameCallbacks += 1 }
        pane.observeClose(owner: token) { closeCallbacks += 1 }

        pane.close()
        pane.close()

        XCTAssertTrue(pane.isClosed)
        XCTAssertEqual(closeCallbacks, 1)
        XCTAssertEqual(pane.session.state, .closed)
        let callbacksAfterClose = frameCallbacks
        pane.session.feedVT("after-pane-close")
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(frameCallbacks, callbacksAfterClose)
    }

    @MainActor
    func testCloseCancelsPendingClipboardConfirmationWithoutDeadlock() {
        let session = GhosttySession(cols: 40, rows: 10, theme: .createDesign(light: false))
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
        XCTAssertTrue(session.waitUntilClosed(timeout: 3))
        XCTAssertEqual(session.state, .closed)
    }

    @MainActor
    func testRowReaderKeepsFrameAliveAfterSessionClose() throws {
        let session = GhosttySession(cols: 40, rows: 8, theme: .createDesign(light: false))
        session.feedVT("ROW_OWNER_AFTER_CLOSE")
        let reader = TerminalRenderFrameReader(session: session)
        var capturedRow: TerminalRenderRowReader?
        let meta = try XCTUnwrap(reader.readFrame { _, row in
            if capturedRow == nil { capturedRow = row }
        })
        XCTAssertGreaterThan(meta.rows, 0)
        session.close()
        XCTAssertEqual(session.state, .closed)
        let row = try XCTUnwrap(capturedRow)
        XCTAssertTrue(row.readCells().map(\.text).joined().contains("ROW_OWNER_AFTER_CLOSE"))
    }

    func testCloseFromInsideClipboardCallbackDefersFinalReleaseWithoutDeadlock() {
        let session = GhosttySession(cols: 40, rows: 10, theme: .createDesign(light: false))
        session.clipboardReadPolicy = .ask
        session.clipboardReadReader = { _ in
            GuiClipboardSnapshot(
                contents: [GuiClipboardRepresentation(mime: "text/plain", data: Data("secret".utf8))],
                available: ["text/plain"]
            )
        }
        session.clipboardReadConfirmation = { _, _ in
            session.close()
            return GuiClipboardReadDecision(allow: false)
        }
        let feedGroup = DispatchGroup()
        feedGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { feedGroup.leave() }
            session.feedVT("\u{1b}]52;c;?\u{1b}\\")
        }
        XCTAssertEqual(feedGroup.wait(timeout: .now() + 3), .success)
        XCTAssertTrue(session.waitUntilClosed(timeout: 3))
        XCTAssertEqual(session.state, .closed)
    }

    @MainActor
    func testMovingTabToNewWindowKeepsSessionAlive() {
        final class FakeManager: WorkspaceWindowManaging {
            var detached: [UUID] = []
            func openTabWindow(for tab: TabModel, atIndex index: Int, select: Bool) {}
            func activateTabWindow(_ id: UUID) {}
            func closeTabWindow(_ id: UUID) {}
            func detachTabToNewWindow(_ id: UUID) { detached.append(id) }
        }

        let store = WorkspaceStore(config: lifecycleConfig())
        let manager = FakeManager()
        store.windowManager = manager
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let first = store.tabs[0]
        _ = store.newTab()
        store.selectTab(first.id)
        let pane = try! XCTUnwrap(first.focusedPane)
        let originalSession = pane.session

        store.performAction("move_tab_to_new_window")

        XCTAssertEqual(manager.detached, [first.id])
        XCTAssertTrue(first.focusedPane?.session === originalSession)
        XCTAssertEqual(originalSession.state, .active)
        XCTAssertFalse(originalSession.isClosed)
    }
}

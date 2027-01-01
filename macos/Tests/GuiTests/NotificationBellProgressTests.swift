import Foundation
import GuiCoreFFI
import XCTest
@testable import Gui

@MainActor
private final class FakeNotificationPresenter: UserNotificationPresenting {
    var presented: [TerminalNotificationRequest] = []
    var removedIdentifiers: [String] = []
    var removeAllCount = 0

    func present(_ request: TerminalNotificationRequest) {
        presented.append(request)
    }

    func removeDelivered(identifiers: [String]) {
        removedIdentifiers.append(contentsOf: identifiers)
    }

    func removeAllDelivered() {
        removeAllCount += 1
    }
}

@MainActor
private final class FakeTimerScheduler: TerminalTimerScheduling {
    final class Entry: TerminalTimerCancellable {
        let delay: TimeInterval
        var block: (@MainActor () -> Void)?
        var cancelled = false

        init(delay: TimeInterval, block: @escaping @MainActor () -> Void) {
            self.delay = delay
            self.block = block
        }

        func cancel() {
            cancelled = true
            block = nil
        }

        func fire() {
            guard !cancelled, let block else { return }
            cancelled = true
            self.block = nil
            block()
        }
    }

    var entries: [Entry] = []

    var activeEntries: [Entry] {
        entries.filter { !$0.cancelled }
    }

    func schedule(
        after delay: TimeInterval,
        _ block: @escaping @MainActor () -> Void
    ) -> TerminalTimerCancellable {
        let entry = Entry(delay: delay, block: block)
        entries.append(entry)
        return entry
    }
}

private final class TestClock {
    var now: UInt64

    init(start: UInt64 = 1_000_000_000) {
        self.now = start
    }

    func advance(nanoseconds: UInt64) {
        now += nanoseconds
    }

    func advance(milliseconds: UInt64) {
        now += milliseconds * 1_000_000
    }
}

@MainActor
private final class BellRecorder {
    var beeps = 0
    var audioCalls: [(path: String, volume: Double)] = []
    var attentionRequests = 0
    var audioResult = true

    func hooks() -> TerminalBellHooks {
        TerminalBellHooks(
            systemBeep: { [weak self] in self?.beeps += 1 },
            playAudio: { [weak self] path, volume in
                self?.audioCalls.append((path, volume))
                return self?.audioResult ?? false
            },
            requestAttention: { [weak self] in self?.attentionRequests += 1 }
        )
    }
}

private let testTheme = TerminalTheme.createDesign(light: false)

@MainActor
private func makePane(
    _ configText: String = "",
    title: String? = nil,
    presenter: UserNotificationPresenting? = nil,
    timers: TerminalTimerScheduling? = nil
) -> TerminalPaneModel {
    var config = GuiConfig()
    config.scrollbackCompression = false
    if !configText.isEmpty {
        config.applyText(configText)
    }
    let pane = TerminalPaneModel(
        config: config,
        theme: testTheme,
        command: "/bin/cat",
        workingDirectory: "/tmp"
    )
    pane.timerScheduler = timers ?? FakeTimerScheduler()
    if let presenter {
        pane.notificationPresenter = presenter
    }
    if let title {
        pane.title = title
    }
    return pane
}

@MainActor
private func closePanes(_ panes: [TerminalPaneModel]) {
    for pane in panes {
        pane.close()
    }
}

@MainActor
final class TerminalDesktopNotificationTests: XCTestCase {
    func testOSC9AndOSC777NotificationsUsePresenterAndUserInfo() {
        let presenter = FakeNotificationPresenter()
        let pane = makePane(title: "Build", presenter: presenter)
        defer { closePanes([pane]) }
        let tabID = UUID()
        pane.tabID = tabID

        pane.session.feedVT("\u{1b}]9;Hello from OSC 9\u{07}")
        XCTAssertEqual(presenter.presented.count, 1)
        let first = presenter.presented[0]
        XCTAssertEqual(first.title, "")
        XCTAssertEqual(first.body, "Hello from OSC 9")
        XCTAssertEqual(first.subtitle, "Build")
        XCTAssertTrue(first.requireFocus)
        XCTAssertEqual(first.paneID, pane.id)
        XCTAssertEqual(first.tabID, tabID)
        XCTAssertEqual(first.surfaceID, pane.surfaceID)
        XCTAssertFalse(first.identifier.isEmpty)

        pane.session.feedVT("\u{1b}]777;notify;Build Complete;All tests passed\u{07}")
        XCTAssertEqual(presenter.presented.count, 2)
        let second = presenter.presented[1]
        XCTAssertEqual(second.title, "Build Complete")
        XCTAssertEqual(second.body, "All tests passed")
        XCTAssertEqual(second.subtitle, "Build")
        XCTAssertTrue(second.requireFocus)
    }

    func testDesktopNotificationsDisabledIgnoresOSC9AndReloadApplies() {
        let presenter = FakeNotificationPresenter()
        var config = GuiConfig()
        config.scrollbackCompression = false
        config.applyText("desktop-notifications = false")
        let pane = TerminalPaneModel(
            config: config,
            theme: testTheme,
            command: "/bin/cat",
            workingDirectory: "/tmp"
        )
        defer { closePanes([pane]) }
        pane.notificationPresenter = presenter

        pane.session.feedVT("\u{1b}]9;Blocked\u{07}")
        XCTAssertTrue(presenter.presented.isEmpty)

        config.applyText("desktop-notifications = true")
        pane.applyConfig(config, theme: testTheme)
        pane.session.feedVT("\u{1b}]9;Allowed\u{07}")
        XCTAssertEqual(presenter.presented.count, 1)
        XCTAssertEqual(presenter.presented.first?.body, "Allowed")

        config.applyText("desktop-notifications = false")
        pane.applyConfig(config, theme: testTheme)
        pane.session.feedVT("\u{1b}]9;Removed\u{07}")
        XCTAssertEqual(presenter.presented.count, 1)
    }

    func testNotificationRemovalOnFocusAndFocusedDelay() {
        let presenter = FakeNotificationPresenter()
        let timers = FakeTimerScheduler()
        let pane = makePane(presenter: presenter, timers: timers)
        defer { closePanes([pane]) }

        // Unfocused arrival stays tracked until the pane gains focus.
        pane.session.feedVT("\u{1b}]9;Unfocused\u{07}")
        XCTAssertEqual(presenter.presented.count, 1)
        XCTAssertTrue(timers.activeEntries.isEmpty)
        let identifier = presenter.presented[0].identifier
        XCTAssertTrue(pane.isFocused == false)

        pane.setFocused(true)
        XCTAssertEqual(presenter.removedIdentifiers, [identifier])
        XCTAssertFalse(pane.consumeNotification(identifier: identifier))

        // A focused arrival is removed after Ghostty's 3s grace period.
        pane.session.feedVT("\u{1b}]9;Focused\u{07}")
        XCTAssertEqual(presenter.presented.count, 2)
        XCTAssertEqual(timers.activeEntries.count, 1)
        XCTAssertEqual(timers.activeEntries[0].delay, 3.0, accuracy: 0.001)
        let focusedIdentifier = presenter.presented[1].identifier
        timers.activeEntries[0].fire()
        XCTAssertEqual(presenter.removedIdentifiers.last, focusedIdentifier)
        XCTAssertFalse(pane.consumeNotification(identifier: focusedIdentifier))

        // Closing the pane removes any still-tracked delivered notifications.
        pane.setFocused(false)
        pane.session.feedVT("\u{1b}]9;Before close\u{07}")
        let closingIdentifier = presenter.presented[2].identifier
        pane.close()
        XCTAssertTrue(presenter.removedIdentifiers.contains(closingIdentifier))
    }

    func testStorePropagatesPresenterAndTabID() {
        let presenter = FakeNotificationPresenter()
        var config = GuiConfig()
        config.scrollbackCompression = false
        config.applyText("desktop-notifications = true")
        let store = WorkspaceStore(config: config, notificationPresenter: presenter)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let tab = try! XCTUnwrap(store.activeTab)
        let pane = try! XCTUnwrap(tab.focusedPane)
        pane.title = "Store Pane"
        pane.session.feedVT("\u{1b}]9;From store\u{07}")
        XCTAssertEqual(presenter.presented.count, 1)
        let request = presenter.presented[0]
        XCTAssertEqual(request.subtitle, "Store Pane")
        XCTAssertEqual(request.paneID, pane.id)
        XCTAssertEqual(request.tabID, tab.id)
        XCTAssertEqual(request.surfaceID, pane.surfaceID)
    }
}

@MainActor
final class TerminalProgressReportTests: XCTestCase {
    func testProgressReportStatesTimerAndRemove() {
        let timers = FakeTimerScheduler()
        let pane = makePane("progress-style = true", timers: timers)
        defer { closePanes([pane]) }
        XCTAssertNil(pane.progressReport)

        pane.session.feedVT("\u{1b}]9;4;1;42\u{07}")
        XCTAssertEqual(pane.progressReport, TerminalProgressReport(state: .set, progress: 42))
        XCTAssertEqual(pane.progressReport?.displayPercent, 42)
        XCTAssertEqual(timers.activeEntries.count, 1)
        XCTAssertEqual(timers.activeEntries[0].delay, 15.0, accuracy: 0.001)

        pane.session.feedVT("\u{1b}]9;4;3\u{07}")
        XCTAssertEqual(pane.progressReport, TerminalProgressReport(state: .indeterminate, progress: nil))
        XCTAssertNil(pane.progressReport?.displayPercent)
        XCTAssertEqual(timers.activeEntries.count, 1, "a new report cancels and replaces the old timer")
        XCTAssertEqual(timers.entries.filter { !$0.cancelled }.count, 1)

        pane.session.feedVT("\u{1b}]9;4;2;80\u{07}")
        XCTAssertEqual(pane.progressReport, TerminalProgressReport(state: .error, progress: 80))

        pane.session.feedVT("\u{1b}]9;4;4\u{07}")
        XCTAssertEqual(pane.progressReport, TerminalProgressReport(state: .pause, progress: nil))
        XCTAssertEqual(pane.progressReport?.displayPercent, 100, "pause without a percentage is complete")

        pane.session.feedVT("\u{1b}]9;4;4;25\u{07}")
        XCTAssertEqual(pane.progressReport, TerminalProgressReport(state: .pause, progress: 25))
        XCTAssertEqual(pane.progressReport?.displayPercent, 25)

        // Timeout clears after 15s.
        let active = try! XCTUnwrap(timers.activeEntries.last)
        active.fire()
        XCTAssertNil(pane.progressReport)

        // REMOVE hides immediately and cancels the timer.
        pane.session.feedVT("\u{1b}]9;4;1;60\u{07}")
        XCTAssertNotNil(pane.progressReport)
        let timerBeforeRemove = try! XCTUnwrap(timers.activeEntries.last)
        pane.session.feedVT("\u{1b}]9;4;0\u{07}")
        XCTAssertNil(pane.progressReport)
        XCTAssertTrue(timerBeforeRemove.cancelled)
        XCTAssertTrue(timers.activeEntries.isEmpty)
    }

    func testProgressStyleDisabledClearsAndIgnoresReports() {
        let presenter = FakeNotificationPresenter()
        let pane = makePane("progress-style = true", presenter: presenter)
        defer { closePanes([pane]) }

        pane.session.feedVT("\u{1b}]9;4;1;30\u{07}")
        XCTAssertEqual(pane.progressReport?.progress, 30)

        var disabled = GuiConfig()
        disabled.scrollbackCompression = false
        disabled.applyText("progress-style = false\ndesktop-notifications = true")
        pane.applyConfig(disabled, theme: testTheme)
        XCTAssertNil(pane.progressReport, "disabling progress-style clears the visible bar")

        pane.session.feedVT("\u{1b}]9;4;1;70\u{07}")
        XCTAssertNil(pane.progressReport)

        // desktop-notifications stayed independent of progress-style.
        pane.session.feedVT("\u{1b}]9;still notified\u{07}")
        XCTAssertEqual(presenter.presented.count, 1)
    }

    func testProgressResetAndProgramStatusCoexist() {
        let timers = FakeTimerScheduler()
        let pane = makePane("progress-style = true", timers: timers)
        defer { closePanes([pane]) }

        pane.session.feedVT("\u{1b}]7501;state=working:progress=42:app=swift:msg=SGVsbG8=\u{1b}\\")
        XCTAssertEqual(pane.programStatus?.state, .working)
        pane.session.feedVT("\u{1b}]9;4;1;55\u{07}")
        XCTAssertEqual(pane.progressReport?.progress, 55)
        XCTAssertEqual(pane.programStatus?.state, .working, "OSC 9;4 and OSC 7501 coexist")

        let timerBeforeReset = try! XCTUnwrap(timers.activeEntries.last)
        pane.session.feedVT("\u{1b}c")
        XCTAssertNil(pane.progressReport)
        XCTAssertNil(pane.programStatus)
        XCTAssertTrue(timerBeforeReset.cancelled)
        XCTAssertTrue(timers.activeEntries.isEmpty)
    }
}

@MainActor
final class CommandFinishNotificationTests: XCTestCase {
    private func configurePane(
        _ pane: TerminalPaneModel,
        clock: TestClock,
        presenter: FakeNotificationPresenter,
        recorder: BellRecorder,
        configText: String
    ) {
        var config = GuiConfig()
        config.scrollbackCompression = false
        config.applyText(configText)
        pane.applyConfig(config, theme: testTheme)
        pane.session.nowNanoseconds = { clock.now }
        pane.notificationPresenter = presenter
        pane.bellHooks = recorder.hooks()
        pane.title = "Pane Title"
        pane.isFocused = false
    }

    private func feedCommand(
        _ pane: TerminalPaneModel,
        clock: TestClock,
        command: String? = "sleep 6",
        durationNanoseconds: UInt64 = 6_000_000_000,
        exitCode: Int32? = 0
    ) {
        pane.session.feedVT("\u{1b}]133;A\u{07}$ ")
        pane.session.feedVT("\u{1b}]133;B\u{07}")
        let suffix = command.map { ";cmdline=\($0)" } ?? ""
        pane.session.feedVT("\u{1b}]133;C\(suffix)\u{07}")
        clock.advance(nanoseconds: durationNanoseconds)
        if let exitCode {
            pane.session.feedVT("\u{1b}]133;D;\(exitCode)\u{07}")
        } else {
            pane.session.feedVT("\u{1b}]133;D\u{07}")
        }
    }

    func testCommandFinishNeverUnfocusedAlwaysAndThreshold() {
        // never
        let neverPresenter = FakeNotificationPresenter()
        let neverRecorder = BellRecorder()
        let neverPane = makePane()
        defer { closePanes([neverPane]) }
        let neverClock = TestClock(start: 1_000_000_000)
        configurePane(
            neverPane,
            clock: neverClock,
            presenter: neverPresenter,
            recorder: neverRecorder,
            configText: """
            notify-on-command-finish = never
            notify-on-command-finish-action = bell,notify
            notify-on-command-finish-after = 0
            """
        )
        feedCommand(neverPane, clock: neverClock)
        XCTAssertEqual(neverPane.lastCommandFinished?.command, "sleep 6")
        XCTAssertTrue(neverPresenter.presented.isEmpty)
        XCTAssertEqual(neverRecorder.attentionRequests, 0)

        // unfocused fires only when the pane is not focused
        let unfocusedPresenter = FakeNotificationPresenter()
        let unfocusedRecorder = BellRecorder()
        let unfocusedPane = makePane()
        defer { closePanes([unfocusedPane]) }
        let unfocusedClock = TestClock(start: 1_000_000_000)
        configurePane(
            unfocusedPane,
            clock: unfocusedClock,
            presenter: unfocusedPresenter,
            recorder: unfocusedRecorder,
            configText: """
            notify-on-command-finish = unfocused
            notify-on-command-finish-action = bell,notify
            notify-on-command-finish-after = 5s
            """
        )
        unfocusedPane.setFocused(true)
        feedCommand(unfocusedPane, clock: unfocusedClock, durationNanoseconds: 6_000_000_000)
        XCTAssertNotNil(unfocusedPane.lastCommandFinished)
        XCTAssertTrue(unfocusedPresenter.presented.isEmpty)
        XCTAssertEqual(unfocusedRecorder.attentionRequests, 0)

        unfocusedPane.setFocused(false)
        feedCommand(unfocusedPane, clock: unfocusedClock, durationNanoseconds: 6_000_000_000)
        XCTAssertEqual(unfocusedPresenter.presented.count, 1)
        XCTAssertEqual(unfocusedRecorder.attentionRequests, 1)

        // always fires while focused, but respects the duration threshold
        let alwaysPresenter = FakeNotificationPresenter()
        let alwaysRecorder = BellRecorder()
        let alwaysPane = makePane()
        defer { closePanes([alwaysPane]) }
        let alwaysClock = TestClock(start: 1_000_000_000)
        configurePane(
            alwaysPane,
            clock: alwaysClock,
            presenter: alwaysPresenter,
            recorder: alwaysRecorder,
            configText: """
            notify-on-command-finish = always
            notify-on-command-finish-action = no-bell,notify
            notify-on-command-finish-after = 5s
            """
        )
        alwaysPane.setFocused(true)
        feedCommand(alwaysPane, clock: alwaysClock, durationNanoseconds: 4_900_000_000)
        XCTAssertNotNil(alwaysPane.lastCommandFinished)
        XCTAssertEqual(alwaysPane.lastCommandFinished?.duration, GhosttyDuration(nanoseconds: 4_900_000_000))
        XCTAssertTrue(alwaysPresenter.presented.isEmpty, "commands shorter than after must not notify")

        feedCommand(alwaysPane, clock: alwaysClock, durationNanoseconds: 5_000_000_000)
        XCTAssertEqual(alwaysPresenter.presented.count, 1)
        XCTAssertEqual(alwaysRecorder.attentionRequests, 0, "no-bell must not ring the bell pipeline")
    }

    func testCommandFinishTimingStartsAtOutputStartAndCarriesCommandName() {
        let presenter = FakeNotificationPresenter()
        let recorder = BellRecorder()
        let pane = makePane()
        defer { closePanes([pane]) }
        let clock = TestClock(start: 5_000_000_000)
        configurePane(
            pane,
            clock: clock,
            presenter: presenter,
            recorder: recorder,
            configText: """
            notify-on-command-finish = always
            notify-on-command-finish-action = no-bell,notify
            notify-on-command-finish-after = 1s
            """
        )

        pane.session.feedVT("\u{1b}]133;A\u{07}$ ")
        pane.session.feedVT("\u{1b}]133;B\u{07}")
        clock.advance(nanoseconds: 3_000_000_000)
        pane.session.feedVT("\u{1b}]133;C;cmdline=sleep 6\u{07}")
        clock.advance(nanoseconds: 2_300_000_000)
        pane.session.feedVT("\u{1b}]133;D;0\u{07}")

        XCTAssertEqual(pane.lastCommandFinished?.command, "sleep 6")
        XCTAssertEqual(pane.lastCommandFinished?.duration, GhosttyDuration(nanoseconds: 2_300_000_000))
        XCTAssertEqual(presenter.presented.count, 1)
        let request = presenter.presented[0]
        XCTAssertEqual(request.subtitle, "Pane Title")
        XCTAssertFalse(request.requireFocus, "command-finish notifications always present")
        XCTAssertEqual(request.title, "Command Succeeded")
        XCTAssertTrue(request.body.contains("exited with code 0"))
        XCTAssertTrue(request.body.contains(CommandFinishNotification.formatDuration(GhosttyDuration(nanoseconds: 2_300_000_000))))
    }

    func testCommandFinishActionsBellNotifyAndBoth() {
        // bell only
        let bellPresenter = FakeNotificationPresenter()
        let bellRecorder = BellRecorder()
        let bellPane = makePane()
        defer { closePanes([bellPane]) }
        let bellClock = TestClock()
        configurePane(
            bellPane,
            clock: bellClock,
            presenter: bellPresenter,
            recorder: bellRecorder,
            configText: """
            notify-on-command-finish = always
            notify-on-command-finish-action = bell,no-notify
            notify-on-command-finish-after = 0
            bell-features = system,no-audio,attention,title,border
            """
        )
        feedCommand(bellPane, clock: bellClock, durationNanoseconds: 1_000_000_000)
        XCTAssertEqual(bellPresenter.presented.count, 0)
        XCTAssertEqual(bellRecorder.beeps, 1)
        XCTAssertEqual(bellRecorder.attentionRequests, 1)
        XCTAssertTrue(bellPane.bellActive)
        XCTAssertEqual(bellPane.bellFeatures.system, true)
        XCTAssertEqual(bellPane.bellFeatures.title, true)
        XCTAssertEqual(bellPane.bellFeatures.border, true)
        bellPane.clearBell()
        XCTAssertFalse(bellPane.bellActive)

        // notify only
        let notifyPresenter = FakeNotificationPresenter()
        let notifyRecorder = BellRecorder()
        let notifyPane = makePane()
        defer { closePanes([notifyPane]) }
        let notifyClock = TestClock()
        configurePane(
            notifyPane,
            clock: notifyClock,
            presenter: notifyPresenter,
            recorder: notifyRecorder,
            configText: """
            notify-on-command-finish = always
            notify-on-command-finish-action = no-bell,notify
            notify-on-command-finish-after = 0
            bell-features = system,attention,title,border
            """
        )
        feedCommand(notifyPane, clock: notifyClock, durationNanoseconds: 1_000_000_000)
        XCTAssertEqual(notifyPresenter.presented.count, 1)
        XCTAssertEqual(notifyRecorder.attentionRequests, 0)
        XCTAssertFalse(notifyPane.bellActive)

        // both
        let bothPresenter = FakeNotificationPresenter()
        let bothRecorder = BellRecorder()
        let bothPane = makePane()
        defer { closePanes([bothPane]) }
        let bothClock = TestClock()
        configurePane(
            bothPane,
            clock: bothClock,
            presenter: bothPresenter,
            recorder: bothRecorder,
            configText: """
            notify-on-command-finish = always
            notify-on-command-finish-action = bell,notify
            notify-on-command-finish-after = 0
            bell-features = attention,title,border
            """
        )
        feedCommand(bothPane, clock: bothClock, durationNanoseconds: 1_000_000_000)
        XCTAssertEqual(bothPresenter.presented.count, 1)
        XCTAssertEqual(bothRecorder.attentionRequests, 1)
        XCTAssertTrue(bothPane.bellActive)
    }

    func testCommandFinishExitCodesAndMessageFormatting() {
        let presenter = FakeNotificationPresenter()
        let recorder = BellRecorder()
        let pane = makePane()
        defer { closePanes([pane]) }
        let clock = TestClock()
        configurePane(
            pane,
            clock: clock,
            presenter: presenter,
            recorder: recorder,
            configText: """
            notify-on-command-finish = always
            notify-on-command-finish-action = no-bell,notify
            notify-on-command-finish-after = 0
            """
        )

        // exit code 0
        feedCommand(pane, clock: clock, durationNanoseconds: 5_000_000_000, exitCode: 0)
        XCTAssertEqual(presenter.presented.last?.title, "Command Succeeded")
        XCTAssertEqual(pane.lastCommandFinished?.hasExitCode, true)
        XCTAssertEqual(pane.lastCommandFinished?.exitCode, 0)

        // non-zero exit code
        feedCommand(pane, clock: clock, durationNanoseconds: 5_000_000_000, exitCode: 2)
        XCTAssertEqual(presenter.presented.last?.title, "Command Failed")
        XCTAssertTrue(presenter.presented.last?.body.hasSuffix("exited with code 2.") == true)

        // missing exit code
        feedCommand(pane, clock: clock, durationNanoseconds: 5_000_000_000, exitCode: nil)
        XCTAssertEqual(presenter.presented.last?.title, "Command Finished")
        XCTAssertTrue(presenter.presented.last?.body.contains("exited with code") == false)
        XCTAssertEqual(pane.lastCommandFinished?.hasExitCode, false)

        // negative exit code
        feedCommand(pane, clock: clock, durationNanoseconds: 5_000_000_000, exitCode: -1)
        XCTAssertEqual(presenter.presented.last?.title, "Command Finished")
        XCTAssertTrue(presenter.presented.last?.body.contains("exited with code") == false)
        XCTAssertEqual(pane.lastCommandFinished?.exitCode, -1)

        // Exact Ghostty wording with a stable Locale.
        let en = Locale(identifier: "en_US")
        let success = TerminalCommandFinishEvent(
            exitCode: 0,
            hasExitCode: true,
            duration: GhosttyDuration.seconds( 65),
            command: "build",
            error: nil
        )
        let successMessage = CommandFinishNotification.message(for: success, locale: en)
        XCTAssertEqual(successMessage.title, "Command Succeeded")
        XCTAssertEqual(successMessage.body, "Command took 1 min, 5 sec and exited with code 0.")

        let failure = TerminalCommandFinishEvent(
            exitCode: 7,
            hasExitCode: true,
            duration: GhosttyDuration(nanoseconds: 1_500_000_000),
            command: nil,
            error: nil
        )
        let failureMessage = CommandFinishNotification.message(for: failure, locale: en)
        XCTAssertEqual(failureMessage.title, "Command Failed")
        XCTAssertEqual(failureMessage.body, "Command took 1 sec, 500 ms and exited with code 7.")

        let missing = TerminalCommandFinishEvent(
            exitCode: 0,
            hasExitCode: false,
            duration: GhosttyDuration.seconds( 5),
            command: nil,
            error: nil
        )
        let missingMessage = CommandFinishNotification.message(for: missing, locale: en)
        XCTAssertEqual(missingMessage.title, "Command Finished")
        XCTAssertEqual(missingMessage.body, "Command took 5 sec.")

        let negative = TerminalCommandFinishEvent(
            exitCode: -9,
            hasExitCode: true,
            duration: GhosttyDuration.seconds( 3_661),
            command: nil,
            error: nil
        )
        let negativeMessage = CommandFinishNotification.message(for: negative, locale: en)
        XCTAssertEqual(negativeMessage.title, "Command Finished")
        XCTAssertEqual(negativeMessage.body, "Command took 1 hr, 1 min, 1 sec.")
    }

    func testCommandFinishNotifyIgnoresDesktopNotificationsConfig() {
        let presenter = FakeNotificationPresenter()
        let recorder = BellRecorder()
        let pane = makePane()
        defer { closePanes([pane]) }
        let clock = TestClock()
        configurePane(
            pane,
            clock: clock,
            presenter: presenter,
            recorder: recorder,
            configText: """
            desktop-notifications = false
            notify-on-command-finish = always
            notify-on-command-finish-action = no-bell,notify
            notify-on-command-finish-after = 0
            """
        )
        feedCommand(pane, clock: clock, durationNanoseconds: 1_000_000_000)
        XCTAssertEqual(presenter.presented.count, 1, "desktop-notifications only gates OSC 9/777")

        // OSC 9 itself is still gated off in the same session.
        pane.session.feedVT("\u{1b}]9;Blocked\u{07}")
        XCTAssertEqual(presenter.presented.count, 1)
    }

    func testCommandFinishRequiresOutputStartAndResetClearsTimer() {
        let presenter = FakeNotificationPresenter()
        let recorder = BellRecorder()
        let pane = makePane()
        defer { closePanes([pane]) }
        let clock = TestClock()
        configurePane(
            pane,
            clock: clock,
            presenter: presenter,
            recorder: recorder,
            configText: """
            notify-on-command-finish = always
            notify-on-command-finish-action = bell,notify
            notify-on-command-finish-after = 0
            """
        )

        // COMMAND_END without OUTPUT_START has no timer and emits nothing.
        pane.session.feedVT("\u{1b}]133;A\u{07}$ \u{1b}]133;B\u{07}")
        clock.advance(nanoseconds: 5_000_000_000)
        pane.session.feedVT("\u{1b}]133;D;0\u{07}")
        XCTAssertNil(pane.lastCommandFinished)
        XCTAssertTrue(presenter.presented.isEmpty)
        XCTAssertEqual(recorder.attentionRequests, 0)

        // RIS clears an in-flight command timer.
        pane.session.feedVT("\u{1b}]133;C;cmdline=long\u{07}")
        clock.advance(nanoseconds: 5_000_000_000)
        pane.session.feedVT("\u{1b}c")
        clock.advance(nanoseconds: 5_000_000_000)
        pane.session.feedVT("\u{1b}]133;D;0\u{07}")
        XCTAssertNil(pane.lastCommandFinished)
        XCTAssertTrue(presenter.presented.isEmpty)
        XCTAssertEqual(recorder.attentionRequests, 0)
    }
}

@MainActor
final class BellSemanticsTests: XCTestCase {
    func testBellFeaturesDriveHooksAndPersistentState() {
        let recorder = BellRecorder()
        let pane = makePane("""
        bell-features = system,audio,attention,title,border
        bell-audio-path = /tmp/gui-test-bell.wav
        bell-audio-volume = 0.75
        """)
        defer { closePanes([pane]) }
        pane.bellHooks = recorder.hooks()

        pane.ringBell()
        XCTAssertEqual(recorder.beeps, 1)
        XCTAssertEqual(recorder.audioCalls.count, 1)
        XCTAssertEqual(recorder.audioCalls[0].path, "/tmp/gui-test-bell.wav")
        XCTAssertEqual(recorder.audioCalls[0].volume, 0.75, accuracy: 0.0001)
        XCTAssertEqual(recorder.attentionRequests, 1)
        XCTAssertTrue(pane.bellActive)
        XCTAssertEqual(pane.bellFeatures, BellFeatures(system: true, audio: true, attention: true, title: true, border: true))

        pane.clearBell()
        XCTAssertFalse(pane.bellActive)

        // Audio failure is harmless; disabled features do not fire hooks.
        let limitedRecorder = BellRecorder()
        limitedRecorder.audioResult = false
        var limitedFeatures = pane.bellFeatures
        limitedFeatures.system = false
        limitedFeatures.attention = false
        limitedFeatures.title = false
        limitedFeatures.border = false
        pane.bellController.hooks = limitedRecorder.hooks()
        pane.bellController.perform(
            features: limitedFeatures,
            audioPath: "/tmp/missing.wav",
            audioVolume: 4.0
        )
        XCTAssertEqual(limitedRecorder.beeps, 0)
        XCTAssertEqual(limitedRecorder.attentionRequests, 0)
        XCTAssertEqual(limitedRecorder.audioCalls.count, 1)
        XCTAssertEqual(limitedRecorder.audioCalls[0].volume, 1.0, accuracy: 0.0001)
    }

    func testBellDebouncesRepeatedBellsWithin100ms() {
        let recorder = BellRecorder()
        let pane = makePane("bell-features = attention,title,border")
        defer { closePanes([pane]) }
        pane.bellHooks = recorder.hooks()
        let clock = TestClock(start: 10_000_000_000)
        pane.session.nowNanoseconds = { clock.now }

        pane.session.feedVT("\u{07}")
        XCTAssertEqual(recorder.attentionRequests, 1)
        XCTAssertTrue(pane.bellActive)

        clock.advance(milliseconds: 99)
        pane.session.feedVT("\u{07}")
        XCTAssertEqual(recorder.attentionRequests, 1, "a repeat within 100ms is ignored")

        clock.advance(milliseconds: 2)
        pane.session.feedVT("\u{07}")
        XCTAssertEqual(recorder.attentionRequests, 2)
    }

    func testBellTitlePrefixDockBadgeAndFocusClear() {
        var config = GuiConfig()
        config.scrollbackCompression = false
        config.applyText("""
        bell-features = attention,title,border
        """)
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        var badges: [String?] = []
        store.dockBadgeUpdater = { badges.append($0) }
        let recorder = BellRecorder()
        let tab1 = try! XCTUnwrap(store.activeTab)
        let pane1 = try! XCTUnwrap(tab1.focusedPane)
        pane1.bellHooks = recorder.hooks()

        XCTAssertEqual(store.windowTitle(for: tab1), tab1.displayTitle)
        pane1.ringBell()
        XCTAssertEqual(store.activeBellCount, 1)
        XCTAssertEqual(badges.last ?? nil, "1")
        XCTAssertTrue(store.windowTitle(for: tab1).hasPrefix("🔔 "))
        XCTAssertTrue(store.windowTitle(for: tab1).hasSuffix(tab1.displayTitle))

        // A title override still gets the bell prefix, like Ghostty.
        tab1.windowTitleOverride = "Pinned"
        XCTAssertEqual(store.windowTitle(for: tab1), "🔔 Pinned")
        tab1.windowTitleOverride = nil

        // A second window/tab increments the badge count.
        let tab2 = store.newTab()
        let pane2 = try! XCTUnwrap(tab2.focusedPane)
        pane2.bellHooks = recorder.hooks()
        pane2.ringBell()
        XCTAssertEqual(store.activeBellCount, 2)
        XCTAssertEqual(badges.last ?? nil, "2")

        // Clearing one bell updates count and clears the prefix on that tab.
        pane1.clearBell()
        XCTAssertEqual(store.activeBellCount, 1)
        XCTAssertEqual(badges.last ?? nil, "1")
        XCTAssertFalse(store.windowTitle(for: tab1).hasPrefix("🔔 "))

        // Focus gain clears the bell, title prefix and badge.
        pane2.setFocused(true)
        XCTAssertFalse(pane2.bellActive)
        XCTAssertEqual(store.activeBellCount, 0)
        XCTAssertEqual(badges.last ?? nil, nil)
        XCTAssertFalse(store.windowTitle(for: tab2).hasPrefix("🔔 "))

        // Turning attention off clears the badge even with an active bell.
        pane1.ringBell()
        XCTAssertEqual(badges.last ?? nil, "1")
        var noAttention = config
        noAttention.applyText("bell-features = title,border,no-attention")
        store.applyConfig(noAttention)
        XCTAssertEqual(badges.last ?? nil, nil)
        XCTAssertTrue(store.windowTitle(for: tab1).hasPrefix("🔔 "))

        // Turning title off removes the prefix.
        var noTitle = noAttention
        noTitle.applyText("bell-features = attention,border,no-title")
        store.applyConfig(noTitle)
        XCTAssertFalse(store.windowTitle(for: tab1).hasPrefix("🔔 "))
        XCTAssertEqual(badges.last ?? nil, "1")
    }

    func testDockBadgeLabelCapsAt99Plus() {
        XCTAssertNil(WorkspaceStore.dockBadgeLabel(activeBellCount: 0, attentionEnabled: true))
        XCTAssertNil(WorkspaceStore.dockBadgeLabel(activeBellCount: 5, attentionEnabled: false))
        XCTAssertEqual(WorkspaceStore.dockBadgeLabel(activeBellCount: 1, attentionEnabled: true), "1")
        XCTAssertEqual(WorkspaceStore.dockBadgeLabel(activeBellCount: 99, attentionEnabled: true), "99")
        XCTAssertEqual(WorkspaceStore.dockBadgeLabel(activeBellCount: 100, attentionEnabled: true), "99+")
    }
}

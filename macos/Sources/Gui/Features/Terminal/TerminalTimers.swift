import Foundation

/// A cancellable scheduled callback. `TerminalPaneModel` keeps the handle and
/// cancels it when a progress report is replaced, removed or reset.
@MainActor
public protocol TerminalTimerCancellable: AnyObject {
    func cancel()
}

@MainActor
public protocol TerminalTimerScheduling {
    func schedule(
        after delay: TimeInterval,
        _ block: @escaping @MainActor () -> Void
    ) -> TerminalTimerCancellable
}

/// Production scheduler backed by the main run loop's timer.
@MainActor
public final class RunLoopTimerScheduler: TerminalTimerScheduling {
    public static let shared = RunLoopTimerScheduler()

    private final class Handle: TerminalTimerCancellable {
        var timer: Timer?

        func cancel() {
            timer?.invalidate()
            timer = nil
        }
    }

    public init() {}

    public func schedule(
        after delay: TimeInterval,
        _ block: @escaping @MainActor () -> Void
    ) -> TerminalTimerCancellable {
        let handle = Handle()
        let timer = Timer.scheduledTimer(withTimeInterval: max(0, delay), repeats: false) { _ in
            Task { @MainActor in
                handle.cancel()
                block()
            }
        }
        handle.timer = timer
        return handle
    }
}

import Foundation
@preconcurrency import UserNotifications

/// A notification request built by a pane. The presenter is a small seam so
/// tests can assert title/body/subtitle/userInfo without touching
/// `UNUserNotificationCenter`.
public struct TerminalNotificationRequest: Equatable, Sendable {
    public var identifier: String
    public var title: String
    public var subtitle: String
    public var body: String
    public var requireFocus: Bool
    public var paneID: UUID
    public var tabID: UUID?
    public var surfaceID: UUID

    public init(
        identifier: String = UUID().uuidString,
        title: String,
        subtitle: String,
        body: String,
        requireFocus: Bool,
        paneID: UUID,
        tabID: UUID?,
        surfaceID: UUID
    ) {
        self.identifier = identifier
        self.title = title
        self.subtitle = subtitle
        self.body = body
        self.requireFocus = requireFocus
        self.paneID = paneID
        self.tabID = tabID
        self.surfaceID = surfaceID
    }
}

@MainActor
public protocol UserNotificationPresenting: AnyObject {
    func present(_ request: TerminalNotificationRequest)
    func removeDelivered(identifiers: [String])
    func removeAllDelivered()
}

/// Default presenter used outside the running app (headless tests, previews).
@MainActor
public final class NoopUserNotificationPresenter: UserNotificationPresenting {
    public static let shared = NoopUserNotificationPresenter()

    public init() {}

    public func present(_ request: TerminalNotificationRequest) {}
    public func removeDelivered(identifiers: [String]) {}
    public func removeAllDelivered() {}
}

public enum TerminalNotificationCategory {
    public static let identifier = "com.gui.mac.terminal.notification"
    public static let showAction = "com.gui.mac.terminal.notification.show"
}

/// Production presenter backed by `UNUserNotificationCenter`. Authorization is
/// requested asynchronously and notifications are only scheduled when the
/// status is `authorized`, matching Ghostty's `showDesktopNotification`.
@MainActor
public final class UserNotificationPresenter: UserNotificationPresenting {
    public static let shared = UserNotificationPresenter()

    private let explicitCenter: UNUserNotificationCenter?

    /// Pass an explicit center for tests; production uses the process-wide
    /// `UNUserNotificationCenter` only when running from an `.app` bundle
    /// (XCTest's runner has no bundle proxy and `current()` throws).
    public init(center: UNUserNotificationCenter? = nil) {
        self.explicitCenter = center
    }

    private var center: UNUserNotificationCenter? {
        if let explicitCenter { return explicitCenter }
        guard Bundle.main.bundleURL.pathExtension == "app" else { return nil }
        return UNUserNotificationCenter.current()
    }

    public static func configureNotifications(delegate: UNUserNotificationCenterDelegate?) {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = delegate
        let actions = [
            UNNotificationAction(
                identifier: TerminalNotificationCategory.showAction,
                title: "Show"
            ),
        ]
        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: TerminalNotificationCategory.identifier,
                actions: actions,
                intentIdentifiers: [],
                options: [.customDismissAction]
            ),
        ])
    }

    public func present(_ request: TerminalNotificationRequest) {
        guard let center else { return }
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        center.getNotificationSettings { [weak self] settings in
            guard settings.authorizationStatus == .authorized else { return }
            DispatchQueue.main.async {
                self?.deliver(request, to: center)
            }
        }
    }

    private func deliver(
        _ request: TerminalNotificationRequest,
        to center: UNUserNotificationCenter
    ) {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.subtitle = request.subtitle
        content.body = request.body
        content.sound = .default
        content.categoryIdentifier = TerminalNotificationCategory.identifier
        var userInfo: [AnyHashable: Any] = [
            "surface": request.surfaceID.uuidString,
            "pane": request.paneID.uuidString,
            "requireFocus": request.requireFocus,
        ]
        if let tabID = request.tabID {
            userInfo["tab"] = tabID.uuidString
        }
        content.userInfo = userInfo

        let notification = UNNotificationRequest(
            identifier: request.identifier,
            content: content,
            trigger: nil
        )
        center.add(notification) { _ in }
    }

    public func removeDelivered(identifiers: [String]) {
        guard !identifiers.isEmpty, let center else { return }
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    public func removeAllDelivered() {
        center?.removeAllDeliveredNotifications()
    }
}

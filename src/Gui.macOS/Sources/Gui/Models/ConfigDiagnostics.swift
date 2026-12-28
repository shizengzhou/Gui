import AppKit
import Foundation
import Observation

public enum ConfigDiagnosticSeverity: String, Equatable, Sendable {
    case warning
    case error
}

public struct ConfigDiagnostic: Identifiable, Equatable, Sendable {
    public var severity: ConfigDiagnosticSeverity
    public var file: String?
    public var line: Int?
    public var key: String?
    public var message: String

    public var id: String {
        "\(severity.rawValue)|\(file ?? "")|\(line.map(String.init) ?? "")|\(key ?? "")|\(message)"
    }

    public init(
        severity: ConfigDiagnosticSeverity,
        file: String? = nil,
        line: Int? = nil,
        key: String? = nil,
        message: String
    ) {
        self.severity = severity
        self.file = file
        self.line = line
        self.key = key
        self.message = message
    }

    public var locationText: String {
        guard let file, !file.isEmpty else { return "" }
        if let line { return "\(file):\(line): " }
        return "\(file): "
    }

    public var displayText: String {
        if let key, !key.isEmpty, !message.contains(key) {
            return "\(locationText)\(key): \(message)"
        }
        return "\(locationText)\(message)"
    }
}

public struct ConfigLoadResult: Equatable, Sendable {
    public var config: GuiConfig
    public var diagnostics: [ConfigDiagnostic]

    public init(config: GuiConfig, diagnostics: [ConfigDiagnostic] = []) {
        self.config = config
        self.diagnostics = diagnostics
    }

    public var hasErrors: Bool {
        diagnostics.contains { $0.severity == .error }
    }
}

/// Observable state backing the non-modal configuration diagnostics window.
@Observable
@MainActor
public final class ConfigDiagnosticsModel {
    public var diagnostics: [ConfigDiagnostic] = []
    public var isPresented: Bool = false
    private var ignoredSignature: String?

    public var title: String {
        let count = diagnostics.count
        return count == 1 ? "Configuration Problem" : "Configuration Problems (\(count))"
    }

    public init(diagnostics: [ConfigDiagnostic] = []) {
        self.diagnostics = diagnostics
    }

    public func update(_ diagnostics: [ConfigDiagnostic]) {
        self.diagnostics = diagnostics
        if diagnostics.isEmpty {
            ignoredSignature = nil
            isPresented = false
            return
        }
        let signature = diagnostics.map(\.id).joined(separator: "\n")
        if signature != ignoredSignature {
            isPresented = true
        }
    }

    public func ignore() {
        ignoredSignature = diagnostics.map(\.id).joined(separator: "\n")
        isPresented = false
    }
}

/// Process-wide owner of the diagnostics window. Non-modal: the terminal
/// window starts and remains usable while problems are shown.
@MainActor
public final class ConfigDiagnosticsCenter {
    public static let shared = ConfigDiagnosticsCenter()

    public let model = ConfigDiagnosticsModel()
    public var reloadHandler: (() -> Void)?
    private var controller: ConfigDiagnosticsWindowController?

    private init() {}

    public func update(_ diagnostics: [ConfigDiagnostic]) {
        model.update(diagnostics)
        guard NSApp != nil, NSApp?.isRunning == true else { return }
        if model.isPresented {
            show()
        } else if diagnostics.isEmpty {
            close()
        }
    }

    public func ignore() {
        model.ignore()
        close()
    }

    public func reload() {
        model.ignore()
        if let reloadHandler {
            reloadHandler()
        } else {
            NotificationCenter.default.post(name: .guiConfigDidChange, object: nil)
        }
        if model.diagnostics.isEmpty || !model.isPresented {
            close()
        }
    }

    public func show() {
        guard NSApp != nil, NSApp?.isRunning == true else { return }
        if controller == nil {
            controller = ConfigDiagnosticsWindowController(model: model)
        }
        controller?.showWindow(nil)
        controller?.window?.orderFrontRegardless()
    }

    public func close() {
        controller?.close()
        controller = nil
    }
}

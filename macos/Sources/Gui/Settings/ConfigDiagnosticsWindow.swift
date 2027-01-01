import AppKit
import SwiftUI

@MainActor
final class ConfigDiagnosticsWindowController: NSWindowController {
    init(model: ConfigDiagnosticsModel) {
        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 360),
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        window.title = "Configuration"
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.level = .floating
        window.collectionBehavior = [.fullScreenAuxiliary]
        window.minSize = NSSize(width: 480, height: 220)
        let hosting = NSHostingView(rootView: ConfigDiagnosticsView(model: model))
        hosting.frame = window.contentLayoutRect
        hosting.autoresizingMask = [.width, .height]
        window.contentView = hosting
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

struct ConfigDiagnosticsView: View {
    @Bindable var model: ConfigDiagnosticsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.yellow)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.title)
                        .font(.headline)
                    Text("Some configuration values were not applied. The terminal is still usable.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(model.diagnostics) { diagnostic in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: diagnostic.severity == .error
                                ? "xmark.circle.fill"
                                : "questionmark.circle.fill")
                                .foregroundStyle(diagnostic.severity == .error ? .red : .orange)
                            Text(diagnostic.displayText)
                                .font(.system(size: 12, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .padding(.horizontal, 16)

            HStack {
                Spacer()
                Button("Ignore") {
                    ConfigDiagnosticsCenter.shared.ignore()
                }
                .keyboardShortcut(.cancelAction)
                Button("Reload Configuration") {
                    ConfigDiagnosticsCenter.shared.reload()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
    }
}

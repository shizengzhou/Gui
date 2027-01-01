import SwiftUI

/// The OSC 9;4 progress bar drawn at the top edge of a pane, modeled after
/// Ghostty's `SurfaceProgressBar`. It is purely visual and never intercepts
/// pointer events.
struct TerminalProgressBar: View {
    let report: TerminalProgressReport
    let tokens: ThemeTokens

    private var color: Color {
        switch report.state {
        case .error: return tokens.danger().swiftUIColor
        case .pause: return tokens.warning().swiftUIColor
        default: return tokens.accent().swiftUIColor
        }
    }

    private var percent: Int? {
        report.displayPercent
    }

    private var accessibilityLabel: String {
        switch report.state {
        case .error: return "Terminal progress - Error"
        case .pause: return "Terminal progress - Paused"
        case .indeterminate: return "Terminal progress - In progress"
        default: return "Terminal progress"
        }
    }

    private var accessibilityValue: String {
        if let percent {
            return "\(percent) percent complete"
        }
        switch report.state {
        case .error: return "Operation failed"
        case .pause: return "Operation paused at completion"
        case .indeterminate: return "Operation in progress"
        default: return "Indeterminate progress"
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                if let percent {
                    Rectangle()
                        .fill(color)
                        .frame(
                            width: geometry.size.width * CGFloat(percent) / 100,
                            height: geometry.size.height
                        )
                        .animation(.easeInOut(duration: 0.2), value: percent)
                } else {
                    BouncingProgressBar(color: color)
                }
            }
        }
        .frame(height: 2)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(accessibilityValue)
    }
}

private struct BouncingProgressBar: View {
    let color: Color
    @State private var position: CGFloat = 0

    private let barWidthRatio: CGFloat = 0.25

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(color.opacity(0.3))

                Rectangle()
                    .fill(color)
                    .frame(
                        width: geometry.size.width * barWidthRatio,
                        height: geometry.size.height
                    )
                    .offset(x: position * (geometry.size.width * (1 - barWidthRatio)))
            }
        }
        .onAppear {
            withAnimation(
                .easeInOut(duration: 1.2)
                .repeatForever(autoreverses: true)
            ) {
                position = 1
            }
        }
        .onDisappear {
            position = 0
        }
    }
}

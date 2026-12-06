import AppIntents
import SwiftUI
import WidgetKit

/// Runs when the refresh button in the widget is tapped; it reloads both widgets' timelines.
struct RefreshWidgetsIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Homepage Widgets"

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(Date.now.timeIntervalSince1970, forKey: RefreshPulse.key)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct RefreshButton: View {
    let s: CGFloat

    var body: some View {
        Button(intent: RefreshWidgetsIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 30 * s, weight: .semibold))
                .foregroundColor(.white.opacity(0.8))
                .frame(width: 60 * s, height: 60 * s)
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// Dims the widget from the refresh tap until the new data appears (iOS 17+).
    /// A no-op on earlier systems.
    @ViewBuilder
    func refreshDimming() -> some View {
        if #available(iOS 17.0, *) {
            self.invalidatableContent()
        } else {
            self
        }
    }
}

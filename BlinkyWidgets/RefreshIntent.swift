import AppIntents
import SwiftUI
import WidgetKit

/// Runs when the refresh button in the widget is tapped; it reloads both widgets' timelines.
struct RefreshWidgetsIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Homepage Widgets"

    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

import SwiftUI

@main
struct BlinkyShellApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .onOpenURL { HighlightHandoff.handle($0) }
        }
    }
}

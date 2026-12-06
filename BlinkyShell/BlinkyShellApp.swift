import SwiftUI

@main
struct BlinkyShellApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    HighlightHandoff.handle(url)
                    PageHandoff.handle(url)
                }
        }
    }
}

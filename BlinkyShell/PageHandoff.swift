import Foundation

extension Notification.Name {
    /// Posted with the page URL as the object when a homepage://page link opens the app.
    static let homepageOpenPage = Notification.Name("homepageOpenPage")
}

/// Handles homepage://page?url=<percent-encoded http or https URL> from the widgets.
/// The page opens in an in-app web view. Any other link is ignored.
enum PageHandoff {
    static func handle(_ incoming: URL) {
        guard incoming.scheme?.lowercased() == "homepage",
              incoming.host?.lowercased() == "page",
              let value = URLComponents(url: incoming, resolvingAgainstBaseURL: false)?
                  .queryItems?.first(where: { $0.name == "url" })?.value,
              let target = URL(string: value),
              let scheme = target.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else { return }
        NotificationCenter.default.post(name: .homepageOpenPage, object: target)
    }
}

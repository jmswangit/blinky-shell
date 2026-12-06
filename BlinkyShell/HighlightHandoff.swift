import UIKit

/// Opens a Hardcover link handed off by the Highlights widget.
/// The widget sends homepage://highlight?url=<percent-encoded hardcover:// link>.
/// Only hardcover:// links are opened; any other URL is ignored.
enum HighlightHandoff {
    static let scheme = "homepage"
    static let host = "highlight"

    static func handle(_ incoming: URL) {
        guard incoming.scheme?.lowercased() == scheme,
              incoming.host?.lowercased() == host,
              let value = URLComponents(url: incoming, resolvingAgainstBaseURL: false)?
                  .queryItems?.first(where: { $0.name == "url" })?.value,
              value.lowercased().hasPrefix("hardcover://"),
              let target = URL(string: value) else { return }
        UIApplication.shared.open(target, options: [:], completionHandler: nil)
    }
}

import AppIntents
import SwiftUI
import UIKit
import WidgetKit

extension Color {
    init(hex: String) {
        let value = UInt64(hex, radix: 16) ?? 0
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

/// Marks the bundle this code is compiled into. In the widget that is the extension;
/// in the preview tests it is the test bundle. Bundle.main is the test host there.
private final class BundleMarker {}

func bundledImage(_ name: String, _ ext: String) -> UIImage? {
    for bundle in [Bundle.main, Bundle(for: BundleMarker.self)] {
        if let url = bundle.url(forResource: name, withExtension: ext),
           let data = try? Data(contentsOf: url),
           let image = UIImage(data: data) {
            return image
        }
    }
    return nil
}

func remoteImage(_ path: String?, in images: [String: Data]) -> UIImage? {
    guard let path, let data = images[path] else { return nil }
    return UIImage(data: data)
}

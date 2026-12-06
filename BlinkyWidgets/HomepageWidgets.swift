import WidgetKit
import SwiftUI

@main
struct HomepageWidgets: WidgetBundle {
    var body: some Widget {
        ABSLayoutWidget()
        PlexLayoutWidget()
        HighlightsLayoutWidget()
        BeszelLayoutWidget()
        HardcoverReadingLayoutWidget()
        HardcoverReading2LayoutWidget()
    }
}

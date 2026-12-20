import SwiftUI
import WidgetKit

@main
struct ZenyangWidgetBundle: WidgetBundle {
    var body: some Widget {
        NetSpeedWidget()
        OverviewWidget()
    }
}

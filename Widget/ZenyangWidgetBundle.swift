import SwiftUI
import WidgetKit

@main
struct ZenyangWidgetBundle: WidgetBundle {
    var body: some Widget {
        NetSpeedWidget()
        OverviewWidget()
        DataPlanWidget()
        ExitWidget()
        // 控制中心控件 iOS 18 才有；iOS 17 上这一段整个不出现。
        if #available(iOS 18.0, *) {
            NetSpeedControl()
            DataPlanControl()
        }
    }
}

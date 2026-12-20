import SwiftUI

// 骨架阶段的占位入口，界面见 docs/DESIGN.md「主界面」。
@main
struct ZenyangApp: App {
    var body: some Scene {
        WindowGroup {
            Text(HealthAssessor.assess(LiveSystemSampler().sample()).sentence)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.paper)
        }
    }
}

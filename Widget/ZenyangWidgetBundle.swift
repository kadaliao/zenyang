import SwiftUI
import WidgetKit

// 骨架阶段的占位小组件，正式的小组件见 docs/DESIGN.md「小组件」。
@main
struct ZenyangWidgetBundle: WidgetBundle {
    var body: some Widget {
        PlaceholderWidget()
    }
}

private struct PlaceholderEntry: TimelineEntry {
    let date: Date
}

private struct PlaceholderProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlaceholderEntry { PlaceholderEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (PlaceholderEntry) -> Void) {
        completion(PlaceholderEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlaceholderEntry>) -> Void) {
        completion(Timeline(entries: [PlaceholderEntry(date: .now)], policy: .never))
    }
}

private struct PlaceholderWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "zenyang.placeholder", provider: PlaceholderProvider()) { _ in
            Text("怎样")
                .containerBackground(Palette.paper, for: .widget)
        }
        .configurationDisplayName("怎样")
        .supportedFamilies([.systemSmall])
    }
}

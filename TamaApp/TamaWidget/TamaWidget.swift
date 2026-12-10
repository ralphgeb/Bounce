import SwiftUI
import WidgetKit

@main
struct TamaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TamaWidget", provider: PetProvider()) { entry in
            TamaWidgetView(entry: entry)
        }
        .configurationDisplayName("Tama")
        .description("Your pet on your home screen. Feed it, clean up and give it a pat right here.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

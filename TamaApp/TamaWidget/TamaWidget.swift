import SwiftUI
import WidgetKit

@main
struct TamaWidgets: WidgetBundle {
    var body: some Widget {
        TamaWidget()
        TamaPetWidget()
    }
}

/// The pet with its care bars and buttons.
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

/// Just the pet, wandering in its window: no buttons or bars. Tap it for a pat.
struct TamaPetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TamaPetOnly", provider: PetProvider()) { entry in
            TamaWidgetView(entry: entry, petOnly: true)
        }
        .configurationDisplayName("Tama · just the pet")
        .description("Your pet wandering about. Tap it for a pat.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

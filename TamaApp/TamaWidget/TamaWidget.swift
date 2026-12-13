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
        AppIntentConfiguration(kind: "TamaWidget", intent: PickPet.self, provider: PetProvider()) { entry in
            TamaWidgetView(entry: entry)
        }
        .configurationDisplayName("Kibi")
        .description("Your pet on your home screen. Feed it, clean up and give it a pat right here. Got more than one? Edit the widget to choose which.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

/// Just the pet, wandering in its window: no buttons or bars. Tap it for a pat.
struct TamaPetWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TamaPetOnly", intent: PickPet.self, provider: PetProvider()) { entry in
            TamaWidgetView(entry: entry, petOnly: true)
        }
        .configurationDisplayName("Kibi · just the pet")
        .description("Your pet wandering about. Tap it for a pat.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

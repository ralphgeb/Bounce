import Foundation

/// Things in the shop. Food is used up; toys and hats are yours for good.
struct Item: Identifiable, Equatable {
    enum Kind: String { case food, toy, hat }

    let id: String
    let kind: Kind
    let price: Int
    /// Only with Tama Plus (Plus also unlocks every toy and hat).
    var plusOnly = false
    /// Food: what it does.
    var hunger: Double = 0
    var happy: Double = 0
    var health: Double = 0
    var grams: Int = 0

    /// The icon to draw (the same as the id).
    var icon: String { id }

    static let all: [Item] = [
        Item(id: "apple", kind: .food, price: 8, hunger: 15, health: 10),
        Item(id: "fish", kind: .food, price: 15, hunger: 45, happy: 10, grams: 1),
        Item(id: "parfait", kind: .food, price: 20, hunger: 10, happy: 50, grams: 3),
        Item(id: "vitamin", kind: .food, price: 25, health: 30),
        Item(id: "ball", kind: .toy, price: 60),
        Item(id: "musicbox", kind: .toy, price: 90),
        Item(id: "hat_bow", kind: .hat, price: 80),
        Item(id: "hat_flower", kind: .hat, price: 100),
        Item(id: "hat_cap", kind: .hat, price: 120),
        Item(id: "hat_party", kind: .hat, price: 150),
        Item(id: "hat_crown", kind: .hat, price: 0, plusOnly: true),
    ]

    static func find(_ id: String) -> Item? { all.first { $0.id == id } }
}

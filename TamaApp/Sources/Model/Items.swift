import Foundation

/// Things in the shop, each bought one at a time with coins. Food is used up; toys and hats are
/// yours for good. Meals and snacks from the Feed button stay free, so no pet ever goes hungry
/// for want of coins.
struct Item: Identifiable, Equatable {
    enum Kind: String { case food, toy, hat }

    let id: String
    let kind: Kind
    let price: Int
    /// Food: what it does.
    var hunger: Double = 0
    var happy: Double = 0
    var health: Double = 0
    var grams: Int = 0
    /// Toys: how much fun, and how tiring.
    var fun: Double = 0
    var tiring: Double = 0

    var icon: String { id }

    static let all: [Item] = [
        // Little treats
        Item(id: "milk", kind: .food, price: 2, hunger: 10, health: 3),
        Item(id: "cookie", kind: .food, price: 3, hunger: 5, happy: 10, grams: 1),
        Item(id: "apple", kind: .food, price: 3, hunger: 15, health: 8),
        Item(id: "strawberry", kind: .food, price: 4, hunger: 8, happy: 12, health: 4),
        Item(id: "candy", kind: .food, price: 5, happy: 18, grams: 1),
        Item(id: "fish", kind: .food, price: 8, hunger: 40, happy: 8, grams: 1),
        Item(id: "donut", kind: .food, price: 8, hunger: 12, happy: 22, grams: 2),
        Item(id: "fries", kind: .food, price: 10, hunger: 20, happy: 25, grams: 2),
        Item(id: "taiyaki", kind: .food, price: 10, hunger: 18, happy: 25, grams: 2),
        Item(id: "icecream", kind: .food, price: 12, hunger: 8, happy: 35, grams: 2),
        Item(id: "cupcake", kind: .food, price: 12, hunger: 10, happy: 32, grams: 2),
        Item(id: "vitamin", kind: .food, price: 15, health: 30),
        Item(id: "sushi", kind: .food, price: 18, hunger: 45, happy: 20, health: 5, grams: 1),
        Item(id: "burger", kind: .food, price: 20, hunger: 60, happy: 25, grams: 3),
        Item(id: "pizza", kind: .food, price: 20, hunger: 50, happy: 30, grams: 3),
        Item(id: "ramen", kind: .food, price: 22, hunger: 65, happy: 20, health: 5, grams: 2),
        Item(id: "parfait", kind: .food, price: 25, hunger: 15, happy: 55, grams: 3),
        // Toys: play with them from the Play button
        Item(id: "ball", kind: .toy, price: 50, fun: 30, tiring: 10),
        Item(id: "yarn", kind: .toy, price: 60, fun: 30, tiring: 6),
        Item(id: "kite", kind: .toy, price: 80, fun: 40, tiring: 12),
        Item(id: "musicbox", kind: .toy, price: 90, fun: 25, tiring: 2),
        Item(id: "robot", kind: .toy, price: 120, fun: 45, tiring: 8),
        Item(id: "plush", kind: .toy, price: 150, fun: 50, tiring: 1),
        // Hats
        Item(id: "hat_bow", kind: .hat, price: 50),
        Item(id: "hat_flower", kind: .hat, price: 60),
        Item(id: "hat_cap", kind: .hat, price: 80),
        Item(id: "hat_beanie", kind: .hat, price: 90),
        Item(id: "hat_party", kind: .hat, price: 100),
        Item(id: "hat_chef", kind: .hat, price: 120),
        Item(id: "hat_witch", kind: .hat, price: 130),
        Item(id: "hat_tiara", kind: .hat, price: 150),
        Item(id: "hat_crown", kind: .hat, price: 300),
    ]

    static func find(_ id: String) -> Item? { all.first { $0.id == id } }
}

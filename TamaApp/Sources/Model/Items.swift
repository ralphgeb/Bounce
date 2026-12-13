import Foundation

/// Things in the shop, each bought one at a time with coins. Food is used up; toys and hats are
/// yours for good, and so are powers (charms that slow a need down by half, for every pet from
/// then on), except the lucky clover, which the next egg uses up. Meals and snacks from the Feed button stay free, so no pet ever goes hungry
/// for want of coins. Vitamins and electrolytes give back energy boxes for the arcade.
struct Item: Identifiable, Equatable {
    enum Kind: String { case food, toy, hat, power }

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
    /// Energy boxes it gives back (vitamins and electrolytes).
    var boxes: Int = 0

    var icon: String { id }

    static let all: [Item] = [
        // Food (the free meal and snack from the Feed button always stay free)
        Item(id: "milk", kind: .food, price: 15, hunger: 10, health: 3),
        Item(id: "cookie", kind: .food, price: 20, hunger: 5, happy: 10, grams: 1),
        Item(id: "apple", kind: .food, price: 20, hunger: 15, health: 8),
        Item(id: "strawberry", kind: .food, price: 25, hunger: 8, happy: 12, health: 4),
        Item(id: "candy", kind: .food, price: 25, happy: 18, grams: 1),
        Item(id: "vitamin", kind: .food, price: 30, health: 20, boxes: 2),
        Item(id: "drink", kind: .food, price: 40, hunger: 5, boxes: 3),
        Item(id: "fish", kind: .food, price: 40, hunger: 40, happy: 8, grams: 1),
        Item(id: "donut", kind: .food, price: 40, hunger: 12, happy: 22, grams: 2),
        Item(id: "fries", kind: .food, price: 45, hunger: 20, happy: 25, grams: 2),
        Item(id: "taiyaki", kind: .food, price: 45, hunger: 18, happy: 25, grams: 2),
        Item(id: "icecream", kind: .food, price: 55, hunger: 8, happy: 35, grams: 2),
        Item(id: "cupcake", kind: .food, price: 55, hunger: 10, happy: 32, grams: 2),
        Item(id: "sushi", kind: .food, price: 70, hunger: 45, happy: 20, health: 5, grams: 1),
        Item(id: "burger", kind: .food, price: 80, hunger: 60, happy: 25, grams: 3),
        Item(id: "pizza", kind: .food, price: 80, hunger: 50, happy: 30, grams: 3),
        Item(id: "ramen", kind: .food, price: 90, hunger: 65, happy: 20, health: 5, grams: 2),
        Item(id: "parfait", kind: .food, price: 110, hunger: 15, happy: 55, grams: 3),
        // Toys: play with them from the Play button.
        Item(id: "ball", kind: .toy, price: 300, fun: 30, tiring: 10),
        Item(id: "yarn", kind: .toy, price: 350, fun: 30, tiring: 6),
        Item(id: "balloon", kind: .toy, price: 400, fun: 35, tiring: 4),
        Item(id: "kite", kind: .toy, price: 450, fun: 40, tiring: 12),
        Item(id: "drum", kind: .toy, price: 500, fun: 35, tiring: 6),
        Item(id: "musicbox", kind: .toy, price: 600, fun: 25, tiring: 2),
        Item(id: "robot", kind: .toy, price: 800, fun: 45, tiring: 8),
        Item(id: "plush", kind: .toy, price: 1000, fun: 50, tiring: 1),
        // Powers: each halves one need for good (every pet from then on). The clover is used up by the next
        // egg; the fountain of youth is drunk straight away (once per pet).
        Item(id: "clover", kind: .power, price: 800),
        Item(id: "p_soap", kind: .power, price: 1500),
        Item(id: "p_sun", kind: .power, price: 1500),
        Item(id: "p_shield", kind: .power, price: 2000),
        Item(id: "p_belly", kind: .power, price: 2000),
        Item(id: "p_youth", kind: .power, price: 2000),
        Item(id: "p_mend", kind: .power, price: 300),     // takes back one care mistake (used at once)
        // Hats
        Item(id: "hat_bow", kind: .hat, price: 250),
        Item(id: "hat_flower", kind: .hat, price: 300),
        Item(id: "hat_sprout", kind: .hat, price: 300),
        Item(id: "hat_cap", kind: .hat, price: 400),
        Item(id: "hat_beret", kind: .hat, price: 450),
        Item(id: "hat_beanie", kind: .hat, price: 450),
        Item(id: "hat_bunny", kind: .hat, price: 500),
        Item(id: "hat_party", kind: .hat, price: 550),
        Item(id: "hat_sunhat", kind: .hat, price: 600),
        Item(id: "hat_mushroom", kind: .hat, price: 650),
        Item(id: "hat_chef", kind: .hat, price: 700),
        Item(id: "hat_cowboy", kind: .hat, price: 750),
        Item(id: "hat_pirate", kind: .hat, price: 800),
        Item(id: "hat_santa", kind: .hat, price: 850),
        Item(id: "hat_propeller", kind: .hat, price: 900),
        Item(id: "hat_witch", kind: .hat, price: 900),
        Item(id: "hat_wizard", kind: .hat, price: 1000),
        Item(id: "hat_tophat", kind: .hat, price: 1100),
        Item(id: "hat_viking", kind: .hat, price: 1200),
        Item(id: "hat_tiara", kind: .hat, price: 1400),
        Item(id: "hat_halo", kind: .hat, price: 1800),
        Item(id: "hat_crown", kind: .hat, price: 2500),
    ]

    static func find(_ id: String) -> Item? { all.first { $0.id == id } }

    /// The charms that last (everything in Powers but the clover).
    static let charms = ["p_shield", "p_belly", "p_soap", "p_sun"]
}

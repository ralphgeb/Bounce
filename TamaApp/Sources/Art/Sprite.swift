import SwiftUI

/// The animals. You don't choose: an egg hatches into one of the five at random, and once in a
/// thousand eggs, the secret unicorn.
enum Species: String, Codable, CaseIterable, Identifiable {
    case cat, rabbit, dog, bear, chick, fox, penguin, unicorn
    var id: String { rawValue }

    static let common: [Species] = [.cat, .rabbit, .dog, .bear, .chick, .fox, .penguin]

    /// Body, body shade, accent, second accent.
    var palette: (body: Color, shade: Color, accent: Color, second: Color) {
        switch self {
        case .cat: return (Color(hex: 0xFFECCD), Color(hex: 0xEED0A8), Color(hex: 0xF7A04D), Color(hex: 0xFFC878))
        case .rabbit: return (Color(hex: 0xFFFFFF), Color(hex: 0xE8E2F0), Color(hex: 0x82C8FF), Color(hex: 0xF4A3B8))
        case .dog: return (Color(hex: 0xE8B680), Color(hex: 0xCD9460), Color(hex: 0x6EBEFF), Color(hex: 0xF4A3B8))
        case .bear: return (Color(hex: 0xC49670), Color(hex: 0xA87A58), Color(hex: 0x6EBEFF), Color(hex: 0xF4A3B8))
        case .chick: return (Color(hex: 0xFFE066), Color(hex: 0xF0C448), Color(hex: 0xF78C3C), Color(hex: 0xFFB450))
        case .fox: return (Color(hex: 0xF79646), Color(hex: 0xDE7832), Color(hex: 0xFFFFFF), Color(hex: 0xFFD278))
        case .penguin: return (Color(hex: 0x546082), Color(hex: 0x404A6A), Color(hex: 0xF7A04D), Color(hex: 0xFFD45C))
        case .unicorn: return (Color(hex: 0xFFFFFF), Color(hex: 0xECE6F8), Color(hex: 0xFFCD5A), Color(hex: 0xB4A0FF))
        }
    }
}

/// Life stages. The egg hatches into a baby, which grows up through four more stages.
enum Stage: String, Codable, CaseIterable, Identifiable {
    case egg, baby, child, teen, adult, senior
    var id: String { rawValue }
    var next: Stage? {
        switch self {
        case .egg: return .baby
        case .baby: return .child
        case .child: return .teen
        case .teen: return .adult
        case .adult: return .senior
        case .senior: return nil
        }
    }
}

/// Faces a pet can make.
enum Mood: String, CaseIterable {
    case idle, blink, happy, sad, sleep, eat, sick, dead
}

/// Draws pixel art from rows of colour letters: crisp squares, no smoothing.
struct PixelArt: View {
    let rows: [String]
    let colors: [Character: Color]
    /// Points per pixel.
    let pixel: CGFloat
    var flipped = false

    var body: some View {
        let w = rows.map(\.count).max() ?? 0
        Canvas { ctx, _ in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() where ch != "." {
                    guard let c = colors[ch] else { continue }
                    let px = flipped ? CGFloat(w - 1 - x) : CGFloat(x)
                    ctx.fill(Path(CGRect(x: px * pixel, y: CGFloat(y) * pixel, width: pixel + 0.4, height: pixel + 0.4)), with: .color(c))
                }
            }
        }
        .frame(width: CGFloat(w) * pixel, height: CGFloat(rows.count) * pixel)
        .accessibilityHidden(true)
    }
}

enum Art {
    static let ink = Color(hex: 0x1E2A47)
    static let pink = Color(hex: 0xFF9E8C)
    static let grey = Color(hex: 0xA9B0C2)

    /// The colours for a pet's letters.
    /// The colours for a pet's letters. Form 1 (great care) turns its markings gold; form 2 (neglect)
    /// makes it a bit grubby.
    static func colors(_ s: Species, form: Int? = nil) -> [Character: Color] {
        let p = s.palette
        var c: [Character: Color] = ["k": ink, "w": .white, "b": p.body, "s": p.shade, "p": pink, "a": p.accent, "m": p.second, "g": grey]
        if form == 1 {
            c["a"] = Color(hex: 0xFFC83D)
            c["m"] = Color(hex: 0xFFE680)
        } else if form == 2 {
            c["b"] = p.shade
            c["s"] = grey
            c["p"] = Color(hex: 0xC9A6B0)
        }
        return c
    }

    /// Colours for the small things (food, poop, egg…), which use their own fixed colours.
    static func iconColors(accent: Color = Color(hex: 0xF7A04D), second: Color = Color(hex: 0x82C8FF)) -> [Character: Color] {
        ["k": ink, "w": .white, "p": pink, "a": accent, "m": second, "g": grey, "b": .white, "s": Color(hex: 0xE8E2F0),
         "y": Color(hex: 0xFFD45C), "r": Color(hex: 0xEE6B6E), "n": Color(hex: 0xA8714A), "e": Color(hex: 0x7CCB7A),
         "l": Color(hex: 0x9D8CF5)]
    }

    static func pet(_ s: Species, _ stage: Stage, _ mood: Mood) -> [String] {
        let st = stage == .egg ? Stage.baby : stage
        return SpriteData.pets[s.rawValue]?[st.rawValue]?[mood.rawValue] ?? SpriteData.pets["cat"]!["baby"]!["idle"]!
    }

    static func icon(_ name: String) -> [String] { SpriteData.icons[name] ?? [] }

    /// The pet's head seen from above (for Maze and Bounce).
    static func top(_ s: Species) -> [String] { SpriteData.tops[s.rawValue] ?? SpriteData.tops["cat"] ?? [] }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

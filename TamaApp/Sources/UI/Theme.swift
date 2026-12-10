import SwiftUI

/// Kibi's colours: a warm oat page, an olive LCD screen for the pet, navy ink for every outline,
/// and four bright accents (cornflower, marigold, coral, teal). The names are the roles they
/// had at first (yellow is marigold now, pink is coral, mint is teal, lilac is cornflower).
enum Theme {
    static let ink = Art.ink                          // navy
    static let paper = Color(hex: 0xF8F2E7)          // the page (oat)
    static let sky = Color(hex: 0xDDE7C7)            // the pet's screen (retro LCD)
    static let skyGrid = Color(hex: 0xCCD9AF)
    static let night = Color(hex: 0x22304F)
    static let nightGrid = Color(hex: 0x2C3B5F)
    static let lilac = Color(hex: 0x6E9BF5)          // cornflower: main buttons
    static let yellow = Color(hex: 0xFFBE45)         // marigold
    static let pink = Color(hex: 0xFF8C6E)           // coral
    static let mint = Color(hex: 0x5CCAB6)           // teal
    static let peach = Color(hex: 0xF7D3A6)          // sand
    static let lavender = Color(hex: 0xD6E6FA)        // ice: Kibi Plus, secrets
    static let white = Color.white
    static let muted = Color(hex: 0x75809A)          // secondary text (slate)

    static let border: CGFloat = 3
    static let shadow: CGFloat = 4

    static func label(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func body(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
}

/// A card with a thick outline and a hard shadow straight below it.
struct Chunky: ViewModifier {
    var fill: Color = Theme.white
    var radius: CGFloat = 16
    var shadow: CGFloat = Theme.shadow

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.ink).offset(y: shadow))
    }
}

extension View {
    func chunky(_ fill: Color = Theme.white, radius: CGFloat = 16, shadow: CGFloat = Theme.shadow) -> some View {
        modifier(Chunky(fill: fill, radius: radius, shadow: shadow))
    }
}

/// A chunky button: it sinks into its shadow when pressed.
struct ChunkyStyle: ButtonStyle {
    var fill: Color = Theme.yellow
    var radius: CGFloat = 14

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .foregroundStyle(Theme.ink)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
            .offset(y: down ? 3 : 0)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.ink).offset(y: Theme.shadow))
            .animation(.easeOut(duration: 0.06), value: down)
    }
}

/// A small coloured tag in pixel letters, like "GEN.5".
struct Badge: View {
    let text: String
    var fill: Color = Theme.yellow

    var body: some View {
        PixelText(text, dot: 2)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .chunky(fill, radius: 8, shadow: 3)
    }
}

/// A rounded tag with words.
struct Chip: View {
    let text: String
    var fill: Color = Theme.paper
    var icon: String?

    var body: some View {
        HStack(spacing: 5) {
            if let icon { PixelArt(rows: Art.icon(icon), colors: Art.iconColors(), pixel: 1.6) }
            Text(text).font(Theme.label(12)).lineLimit(1)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(fill))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
    }
}

/// A bar of square segments, like the old LCD screens.
struct PixelBar: View {
    let value: Double          // 0…100
    var fill: Color = Theme.lilac
    var segments = 10
    var height: CGFloat = 14

    var body: some View {
        let lit = Int((value / 100 * Double(segments)).rounded(.up))
        HStack(spacing: 3) {
            ForEach(0..<segments, id: \.self) { i in
                Rectangle()
                    .fill(i < lit ? (lit <= 2 ? Theme.pink : fill) : Theme.paper)
                    .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 2))
                    .frame(height: height)
            }
        }
        .accessibilityElement()
        .accessibilityValue("\(Int(value)) percent")
    }
}

/// A pixel icon at a given dot size.
struct Icon: View {
    let name: String
    var dot: CGFloat = 3

    init(_ name: String, dot: CGFloat = 3) {
        self.name = name
        self.dot = dot
    }

    var body: some View {
        PixelArt(rows: Art.icon(name), colors: Art.iconColors(), pixel: dot)
    }
}

/// The pale sky with its grid lines, by day or by night.
struct GridSky: View {
    var night = false
    var cell: CGFloat = 22

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(night ? Theme.night : Theme.sky))
            var path = Path()
            // A soft dot pattern rather than grid lines.
            let d: CGFloat = 3
            var y: CGFloat = cell / 2
            while y < size.height {
                var x: CGFloat = cell / 2
                while x < size.width { path.addRect(CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)); x += cell }
                y += cell
            }
            ctx.fill(path, with: .color(night ? Theme.nightGrid : Theme.skyGrid))
        }
    }
}

/// A sheet's title row with a close button.
struct SheetHeader: View {
    let title: String
    var close: () -> Void

    var body: some View {
        HStack {
            Text(title).font(Theme.label(24))
            Spacer()
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 15, weight: .black)).frame(width: 40, height: 40)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 12))
            .accessibilityLabel("Close")
        }
        .foregroundStyle(Theme.ink)
    }
}

/// The app's screens are made for a phone. On an iPad, or the big inside screen of a foldable,
/// they stay phone-sized in the middle with the paper background all around; when a screen is too
/// short for them (a phone on its side, the small outside screen of a foldable) they scroll.
struct AppColumn: ViewModifier {
    static let maxWidth: CGFloat = 460
    static let maxHeight: CGFloat = 960
    static let minHeight: CGFloat = 640

    func body(content: Content) -> some View {
        GeometryReader { geo in
            let wide = geo.size.width > 600
            let w = wide ? min(geo.size.width - 48, Self.maxWidth) : geo.size.width
            let h = wide ? min(geo.size.height - 24, Self.maxHeight) : geo.size.height
            if h < Self.minHeight {
                ScrollView(showsIndicators: false) {
                    content
                        .frame(width: w, height: Self.minHeight)
                        .frame(maxWidth: .infinity)
                }
            } else {
                content
                    .frame(width: w, height: h)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background {
            ZStack {
                Theme.paper
                GridSky(cell: 26).opacity(0.35)
            }
            .ignoresSafeArea()
        }
    }
}

extension View {
    func appColumn() -> some View { modifier(AppColumn()) }
}

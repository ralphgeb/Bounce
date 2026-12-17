import SwiftUI

/// The opening screen, shown for a moment at launch: the Kibi logo in a pixel sky, every pet in a
/// row on the grass (the same picture as the App Store header). Fills any screen, either way up.
struct SplashView: View {
    private static let pets: [(Species, String)] = [
        (.cat, "hat_crown"), (.rabbit, "hat_bow"), (.dog, "hat_cap"), (.bear, "hat_beanie"),
        (.unicorn, "hat_party"), (.chick, "hat_flower"), (.fox, "hat_witch"), (.penguin, "hat_santa"),
    ]
    @State private var hop = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let ground = h * (w > h ? 0.70 : 0.68)
            // The row of pets: as big as fits across, never huge on an iPad.
            let pitch = min(w * 0.88 / 8, 120)
            let px = min(pitch / 18, 6.5)
            // The logo: from the shorter side, so it suits a phone, an iPad and a Duo alike.
            let unit = min(min(w, h) * 0.018, 11)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(hex: 0xC7E3F6), Color(hex: 0xE4F1EC)], startPoint: .top, endPoint: .bottom)
                Dots().opacity(0.5)
                ForEach(Array(Self.clouds.enumerated()), id: \.offset) { _, c in
                    Cloud(width: w * c.2).position(x: w * c.0, y: ground * c.1)
                }
                ForEach(Array(Self.sparkles.enumerated()), id: \.offset) { _, s in
                    Icon("sparkle", dot: max(2, unit * 0.45)).position(x: w * s.0, y: ground * s.1)
                }
                // The grass, with its dashed path.
                VStack(spacing: 0) {
                    Rectangle().fill(Theme.ink).frame(height: max(3, unit * 0.5))
                    ZStack(alignment: .top) {
                        Theme.mint
                        Dashes().frame(height: max(4, unit * 0.6)).padding(.top, unit * 2)
                    }
                }
                .frame(height: h - ground + 2)
                .offset(y: ground - 1)
                HStack(spacing: 0) {
                    ForEach(Array(Self.pets.enumerated()), id: \.offset) { i, p in
                        PetSprite(species: p.0, stage: .adult, mood: .happy, hat: p.1, pixel: px)
                            .offset(y: hop && i % 2 == 0 ? -px * 2 : 0)
                            .frame(width: pitch)
                    }
                }
                .frame(width: w)
                .offset(y: ground - 16 * px + px)
                Logo(unit: unit)
                    .position(x: w / 2, y: ground * 0.42)
            }
            .frame(width: w, height: h)
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kibi")
        .onAppear {
            withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) { hop = true }
        }
    }

    /// (x, y as a share of the sky, width as a share of the screen)
    private static let clouds: [(CGFloat, CGFloat, CGFloat)] = [
        (0.2, 0.16, 0.16), (0.86, 0.12, 0.22), (0.06, 0.48, 0.12), (0.74, 0.5, 0.14), (0.3, 0.72, 0.1),
    ]
    private static let sparkles: [(CGFloat, CGFloat)] = [
        (0.23, 0.1), (0.43, 0.06), (0.67, 0.08), (0.06, 0.3), (0.92, 0.6), (0.56, 0.74),
    ]
}

/// "Kibi" in chunky pixel letters on a marigold tile, with a heart either side.
private struct Logo: View {
    let unit: CGFloat
    private static let glyphs: [[String]] = [
        ["##...##", "##..##.", "##.##..", "####...", "###....", "####...", "##.##..", "##..##.", "##...##"],
        ["##", "##", "..", "##", "##", "##", "##", "##", "##"],
        ["##.....", "##.....", "##.....", "######.", "##...##", "##...##", "##...##", "##...##", "######."],
        ["##", "##", "..", "##", "##", "##", "##", "##", "##"],
    ]

    var body: some View {
        let d = unit
        HStack(spacing: d * 3) {
            Icon("heart", dot: d * 0.75)
            HStack(alignment: .bottom, spacing: d) {
                ForEach(0..<Self.glyphs.count, id: \.self) { i in
                    let g = Self.glyphs[i]
                    Canvas { ctx, _ in
                        for (y, row) in g.enumerated() {
                            for (x, ch) in row.enumerated() where ch == "#" {
                                ctx.fill(Path(CGRect(x: CGFloat(x) * d, y: CGFloat(y) * d, width: d + 0.5, height: d + 0.5)), with: .color(Theme.ink))
                            }
                        }
                    }
                    .frame(width: CGFloat(g[0].count) * d, height: CGFloat(g.count) * d)
                }
            }
            .padding(.horizontal, d * 4.5)
            .padding(.vertical, d * 3.5)
            .background(RoundedRectangle(cornerRadius: d * 3.5, style: .continuous).fill(Theme.yellow))
            .overlay(RoundedRectangle(cornerRadius: d * 3.5, style: .continuous).strokeBorder(Theme.ink, lineWidth: d * 0.9))
            .background(RoundedRectangle(cornerRadius: d * 3.5, style: .continuous).fill(Theme.ink).offset(y: d * 1.2))
            Icon("heart", dot: d * 0.75)
        }
    }
}

/// A flat pixel cloud: two white bars.
private struct Cloud: View {
    let width: CGFloat
    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(.white).frame(width: width * 0.8, height: width * 0.16).offset(x: width * 0.2)
            Rectangle().fill(.white).frame(width: width * 0.75, height: width * 0.2).offset(y: width * 0.12)
        }
        .frame(width: width, height: width * 0.32, alignment: .topLeading)
        .opacity(0.9)
    }
}

/// The faint dot grid over the sky.
private struct Dots: View {
    var body: some View {
        Canvas { ctx, s in
            let step: CGFloat = 14
            var y: CGFloat = step / 2
            while y < s.height {
                var x: CGFloat = step / 2
                while x < s.width {
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(.white))
                    x += step
                }
                y += step
            }
        }
    }
}

/// The dashed path along the grass.
private struct Dashes: View {
    var body: some View {
        Canvas { ctx, s in
            let dash = s.height * 3
            var x: CGFloat = 0
            while x < s.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: dash, height: s.height)), with: .color(Theme.ink.opacity(0.12)))
                x += dash * 2
            }
        }
    }
}

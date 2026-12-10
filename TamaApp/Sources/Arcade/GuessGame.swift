import SwiftUI

/// Left or right: the pet is about to hop one way. Guess which, five times; three right wins.
struct GuessGame: View {
    let pet: Pet
    let finish: (Bool, Int) -> Void

    @State private var round = 0
    @State private var hits: [Bool] = []
    @State private var side = 0          // -1 left, 1 right, 0 middle
    @State private var busy = false
    @State private var mood: Mood = .idle

    var body: some View {
        VStack(spacing: 16) {
            GeometryReader { geo in
                let u = max(3, (geo.size.width / 64).rounded(.down))
                ZStack(alignment: .bottom) {
                    GridSky(cell: u * 4)
                    PixelGround(unit: u).frame(height: u * 12)
                    PetSprite(species: pet.species, stage: pet.stage, mood: mood, hat: pet.hat,
                              pixel: u * 1.5, flipped: side < 0, form: pet.form)
                        .offset(x: CGFloat(side) * geo.size.width * 0.3, y: -u * 11)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .gameScreen()
            HStack(spacing: 8) {
                HudText("ROUND \(min(5, round + 1))/5")
                Spacer()
                ForEach(0..<5, id: \.self) { i in
                    if i < hits.count && hits[i] {
                        Icon("heart", dot: 2.5)
                    } else {
                        PixelArt(rows: Art.icon("heart_empty"), colors: ["k": .white], pixel: 2.5)
                            .opacity(i < hits.count ? 1 : 0.4)
                    }
                }
            }
            HStack(spacing: 14) {
                pick(-1)
                pick(1)
            }
            .disabled(busy)
        }
    }

    private func pick(_ dir: Int) -> some View {
        Button { guess(dir) } label: {
            HStack(spacing: 10) {
                if dir < 0 { PixelArrow(way: .left, dot: 3) }
                Text(dir < 0 ? L.t("left") : L.t("right")).font(Theme.label(18))
                if dir > 0 { PixelArrow(way: .right, dot: 3) }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 16)
        }
        .buttonStyle(RetroButtonStyle(fill: dir < 0 ? Theme.lilac : Theme.yellow))
    }

    private func guess(_ dir: Int) {
        busy = true
        Sound.shared.play("tap")
        let way = Bool.random() ? -1 : 1
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.2))
            // Hop over in two pixel steps, no easing.
            side = way
            let hit = way == dir
            hits.append(hit)
            mood = hit ? .happy : .sad
            Sound.shared.play(hit ? "yes" : "no")
            Haptics.tap(hit ? .medium : .light)
            try? await Task.sleep(for: .seconds(0.8))
            side = 0
            mood = .idle
            round += 1
            busy = false
            if round >= 5 {
                let score = hits.filter { $0 }.count
                finish(score >= 3, score)
            }
        }
    }
}

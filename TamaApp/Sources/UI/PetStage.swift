import SwiftUI

/// Draws a pet (or its egg) with its hat. Sizes are in sprite cells, so the pet grows on screen.
struct PetSprite: View {
    let species: Species
    let stage: Stage
    var mood: Mood = .idle
    var hat: String?
    var pixel: CGFloat
    var flipped = false
    var cracking = false
    var form: Int?

    /// The top row of the head, in cells (the head sits at the bottom of the 16 × 16 sprite).
    static func headTop(_ stage: Stage) -> Int {
        switch stage {
        case .egg, .baby: return 8
        case .child: return 7
        case .teen: return 6
        case .adult: return 5
        case .senior: return 6
        }
    }

    var body: some View {
        if stage == .egg {
            PixelArt(rows: Art.icon(cracking ? "egg_crack" : "egg"), colors: Art.iconColors(), pixel: pixel)
                .frame(width: 16 * pixel, height: 16 * pixel, alignment: .bottom)
        } else {
            ZStack(alignment: .topLeading) {
                PixelArt(rows: Art.pet(species, stage, mood), colors: Art.colors(species, form: form), pixel: pixel, flipped: flipped)
                if form == 1 {
                    Icon("sparkle", dot: pixel * 0.4)
                        .offset(x: pixel * 13, y: CGFloat(Self.headTop(stage)) * pixel)
                }
                if let hat {
                    let rows = Art.icon(hat)
                    let w = rows.map(\.count).max() ?? 0
                    let lift = (hat == "hat_bow" || hat == "hat_flower") ? 0 : 1
                    let top = Self.headTop(stage) - rows.count + 1 - lift
                    let hx = CGFloat(8 - w / 2) * pixel
                    let hy = CGFloat(top) * pixel
                    PixelArt(rows: rows, colors: Art.iconColors(accent: Theme.yellow, second: Theme.lilac), pixel: pixel)
                        .offset(x: hx, y: hy)
                }
            }
            .frame(width: 16 * pixel, height: 16 * pixel, alignment: .topLeading)
        }
    }
}

/// The pet's little world: the grid sky, the pet wandering about in pixel steps, its mess, the
/// thing it's calling for, night, and the lights.
struct PetStage: View {
    @Bindable var game: Game
    let pixel: CGFloat

    @State private var x = 0          // cells from the middle
    @State private var hop = false
    @State private var facingLeft = false
    @State private var blink = false
    @State private var beat = 0
    @State private var wobble = false

    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        let p = game.pet
        let night = Sim.isNight(p.stage == .egg ? .child : p.stage, game.simNow, zone: p.zone)
        let dark = p.lightsOff
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                GridSky(night: night, cell: pixel * 2)
                if night { stars(geo.size) }
                ground(geo.size)
                poops(geo.size)
                pet
                    .offset(x: CGFloat(x) * pixel, y: (hop ? -pixel : 0) - pixel * 1.5)
                    .onTapGesture {
                        if p.stage == .egg { game.warmEgg(); wobble.toggle() } else { game.pat() }
                    }
                bubble(geo.size)
                if dark {
                    Rectangle().fill(Theme.ink.opacity(0.78)).allowsHitTesting(false)
                    if p.asleep { zzz(geo.size) }
                }
                if let r = game.reaction, !dark { reactionText(r, geo.size) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
        .onReceive(timer) { _ in step() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    private var accessibility: String {
        let p = game.pet
        if p.stage == .egg { return L.t("st.egg") }
        return "\(p.name), \(L.species(p.species)), \(L.stage(p.stage)). \(L.t(Sim.status(p, now: game.simNow)))"
    }

    private var mood: Mood {
        let p = game.pet
        if let r = game.reaction, r.until > Date() { return r.mood }
        if !p.alive { return .dead }
        if p.asleep { return .sleep }
        if p.sick { return .sick }
        if p.isHungry || p.isBored || p.isWeak || p.tantrum || p.isLonely(game.simNow) { return .sad }
        return blink ? .blink : .idle
    }

    @ViewBuilder private var pet: some View {
        let p = game.pet
        PetSprite(species: p.species, stage: p.stage, mood: mood, hat: p.sage == true && p.hat == nil ? "hat_sage" : p.hat, pixel: pixel,
                  flipped: facingLeft, cracking: p.stage == .egg && game.simNow.timeIntervalSince(p.stageStart) > Sim.duration(.egg) * 0.6,
                  form: p.form)
            .offset(x: p.stage == .egg ? (beat % 4 == 0 ? -pixel : beat % 4 == 2 ? pixel : 0) : 0)
            .contentShape(Rectangle())
    }

    /// One beat of movement: a step, a turn, a hop or a pause, in whole pixels.
    private func step() {
        let p = game.pet
        beat += 1
        blink = beat % 7 == 0
        if game.reaction.map({ $0.until < Date() }) == true { game.reaction = nil }
        guard p.alive, p.stage != .egg, !p.asleep, !p.lightsOff else { hop = false; return }
        if game.reaction != nil { hop = beat % 2 == 0 && game.reaction?.mood == .happy; return }
        let limit = p.stage == .baby ? 9 : p.stage == .child ? 7 : 5
        // Keeps clear of its mess in the corner.
        let right = p.poops > 0 ? max(-limit, limit - 3 * p.poops) : limit
        if x > right {
            facingLeft = true
            x -= 1
            hop = false
            return
        }
        let slow = p.isWeak || p.sick || p.isTired
        let r = Int.random(in: 0..<100)
        hop = false
        if slow && r < 70 { return }
        if r < 45 {
            x += facingLeft ? -1 : 1
            if x > right { x = right; facingLeft = true } else if x < -limit { x = -limit; facingLeft = false }
        } else if r < 60 {
            facingLeft.toggle()
        } else if r < 72 && p.happy > 50 {
            hop = true
        }
    }

    private func ground(_ size: CGSize) -> some View {
        Rectangle()
            .fill(Theme.mint)
            .frame(height: pixel * 1.5)
            .overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
    }

    private func poops(_ size: CGSize) -> some View {
        HStack(alignment: .bottom, spacing: pixel * 0.5) {
            ForEach(0..<game.pet.poops, id: \.self) { i in
                Icon("poop", dot: pixel * 0.45)
                    .offset(y: beat % 4 == i % 4 ? -1 : 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, pixel)
        .padding(.bottom, pixel * 1.5)
    }

    /// The speech bubble with the thing it needs.
    @ViewBuilder private func bubble(_ size: CGSize) -> some View {
        let p = game.pet
        if let need = calling(p), !p.lightsOff || need == .sleepyLight {
            ZStack {
                Icon("bubble", dot: pixel * 0.55)
                Icon(icon(for: need), dot: pixel * 0.42).offset(y: -pixel * 0.4)
            }
            .offset(y: beat % 2 == 0 ? 0 : -2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(pixel * 0.8)
        }
    }

    private func calling(_ p: Pet) -> Need? {
        let order: [Need] = [.sick, .sleepyLight, .hungry, .dirty, .tantrum, .bored]
        // Only while the need is still there: a cured pet drops the thermometer at once.
        return order.first { p.calls[$0.rawValue] != nil && Sim.isCalling(p, $0, now: game.simNow) }
    }

    private func icon(for n: Need) -> String {
        switch n {
        case .hungry: return "onigiri"
        case .bored: return "heart_empty"
        case .dirty: return "poop"
        case .sick: return "thermo"
        case .sleepyLight: return "bulb"
        case .tantrum: return "tantrum"
        }
    }

    private func stars(_ size: CGSize) -> some View {
        Canvas { ctx, s in
            let spots: [(CGFloat, CGFloat)] = [(0.12, 0.14), (0.3, 0.3), (0.55, 0.1), (0.8, 0.22), (0.9, 0.45), (0.2, 0.5), (0.68, 0.38)]
            for (i, sp) in spots.enumerated() {
                let on = (beat + i) % 5 != 0
                let d = pixel * (on ? 0.5 : 0.25)
                ctx.fill(Path(CGRect(x: sp.0 * s.width, y: sp.1 * s.height, width: d, height: d)), with: .color(Theme.yellow))
            }
            // the moon
            let m = pixel * 2
            let mx = s.width * 0.82, my = s.height * 0.06
            ctx.fill(Path(ellipseIn: CGRect(x: mx, y: my, width: m, height: m)), with: .color(Theme.yellow))
            ctx.fill(Path(ellipseIn: CGRect(x: mx + m * 0.35, y: my - m * 0.1, width: m, height: m)), with: .color(Theme.night))
        }
        .allowsHitTesting(false)
    }

    private func zzz(_ size: CGSize) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Icon("z", dot: pixel * 0.35).colorInvert()
            Icon("z", dot: pixel * 0.5).colorInvert().offset(y: beat % 2 == 0 ? -6 : -10)
        }
        .opacity(0.9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .offset(x: pixel * 4, y: -pixel * 3)
        .allowsHitTesting(false)
    }

    private func reactionText(_ r: Reaction, _ size: CGSize) -> some View {
        VStack(spacing: 6) {
            if let icon = r.icon { Icon(icon, dot: pixel * 0.45).offset(y: beat % 2 == 0 ? 0 : -3) }
            Text(r.text)
                .font(Theme.label(13))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Theme.white))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, pixel * 0.8)
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

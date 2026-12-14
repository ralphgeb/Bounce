import SwiftUI

/// The rarest moment in Kibi: a pet that lived its whole life without a single care mistake
/// becomes a Wise Elder. A full-screen page with its badge, which you can share.
struct SageCard: View {
    @Bindable var game: Game
    @State private var beat = 0
    @State private var badge: Image?
    private let timer = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()

    var body: some View {
        let p = game.pet
        VStack(spacing: 16) {
            PixelText("WISE ELDER", dot: 3.2, color: Theme.yellow)
                .padding(.top, 4)
            SageBadge(pet: p, days: p.ageDays(game.simNow), beat: beat)
            Text(L.t("sage_title", p.name)).font(Theme.label(22)).multilineTextAlignment(.center)
                .foregroundStyle(Theme.white)
            Text(L.t("sage_body", p.name, Int(Sim.sageDays))).font(Theme.body(15)).multilineTextAlignment(.center)
                .foregroundStyle(Theme.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            if let badge {
                ShareLink(item: badge, subject: Text("Kibi"), message: Text(L.t("sage_share", p.name)),
                          preview: SharePreview(L.t("sage"), image: badge)) {
                    Label(L.t("sage_share_button"), systemImage: "square.and.arrow.up")
                        .font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.yellow))
            }
            BigButton(title: L.t("sage_ok"), fill: Theme.white) {
                withAnimation { game.overlay = nil }
            }
        }
        .padding(22)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.night)
                Sparkles(beat: beat).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Theme.yellow, lineWidth: 4))
        .onReceive(timer) { _ in beat += 1 }
        .onAppear {
            Haptics.notify(.success)
            // The badge as a picture, for Messages, Instagram and the rest.
            let r = ImageRenderer(content: SageBadge(pet: p, days: p.ageDays(game.simNow), beat: 0, forShare: true))
            r.scale = 3
            if let ui = r.uiImage { badge = Image(uiImage: ui) }
        }
    }
}

/// The badge: the pet in its laurel, on a starry medal, with its name and how long it lived.
struct SageBadge: View {
    let pet: Pet
    let days: Double
    var beat = 0
    var forShare = false

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(Theme.yellow)
                Circle().strokeBorder(Theme.ink, lineWidth: 4)
                Circle().inset(by: 12).fill(Theme.night)
                Circle().inset(by: 12).strokeBorder(Theme.ink, lineWidth: 3)
                ForEach(0..<8, id: \.self) { i in
                    let a = Double(i) / 8 * 2 * .pi + Double(beat) * 0.05
                    Image(systemName: "sparkle").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.yellow.opacity(0.8))
                        .offset(x: cos(a) * 72, y: sin(a) * 72)
                }
                PetSprite(species: pet.species, stage: pet.stage, mood: .happy, hat: "hat_sage", pixel: 6, form: pet.form)
                    .offset(y: beat % 2 == 0 ? 2 : -2)
            }
            .frame(width: 190, height: 190)
            VStack(spacing: 4) {
                Text(pet.name.isEmpty ? L.species(pet.species) : pet.name).font(Theme.label(20))
                Text(L.t("sage_badge_line", lived(days))).font(Theme.label(13)).foregroundStyle(Theme.muted)
                PixelText("KIBI", dot: 1.6, color: Theme.muted)
            }
        }
        .padding(18)
        .frame(width: forShare ? 280 : nil)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
        .foregroundStyle(Theme.ink)
        .padding(forShare ? 16 : 0)
        .background(forShare ? Theme.night : .clear)
    }
}

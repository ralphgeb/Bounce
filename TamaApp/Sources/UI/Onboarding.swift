import SwiftUI

/// The first thing a new player sees: what Kibi is, in five swipeable pages, ending with your
/// name (for friends) and the reminders. The how-to cards come after, on top of the egg.
struct Onboarding: View {
    @Bindable var game: Game
    var done: () -> Void

    @State private var page = 0
    @State private var beat = 0
    @State private var name = CoParent.shared.myName
    @State private var asked = false
    @FocusState private var typing: Bool
    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    static let keys = ["ob1", "ob2", "ob3", "ob3b", "ob4", "ob5"]
    static var pages: Int { keys.count }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                PixelText("KIBI", dot: 3)
                Spacer()
                if page < Self.pages - 1 {
                    Button(L.t("skip")) { finish() }
                        .font(Theme.label(15)).foregroundStyle(Theme.muted)
                }
            }
            .frame(height: 44)
            .padding(.horizontal, 24)

            TabView(selection: $page) {
                ForEach(0..<Self.pages, id: \.self) { i in
                    pageView(i).tag(i).padding(.horizontal, 24)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeOut(duration: 0.25), value: page)

            VStack(spacing: 16) {
                HStack(spacing: 6) {
                    ForEach(0..<Self.pages, id: \.self) { i in
                        Rectangle().fill(i == page ? Theme.ink : Theme.ink.opacity(0.2))
                            .frame(width: i == page ? 18 : 8, height: 8)
                    }
                }
                BigButton(title: page < Self.pages - 1 ? L.t("next") : L.t("ob_start")) {
                    Sound.shared.play("tap")
                    if page < Self.pages - 1 {
                        withAnimation(.easeOut(duration: 0.25)) { page += 1 }
                    } else {
                        finish()
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Theme.ink)
        .background {
            ZStack { Theme.paper; GridSky(cell: 26).opacity(0.35) }.ignoresSafeArea()
        }
        .onReceive(timer) { _ in beat += 1 }
        .onChange(of: page) { _, p in typing = false; Stats.shared.tap("onboarding_\(p + 1)") }
    }

    private func finish() {
        typing = false
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty { CoParent.shared.myName = n }
        Stats.shared.tap(page < Self.pages - 1 ? "onboarding_skip" : "onboarding_done")
        done()
    }

    @ViewBuilder private func pageView(_ i: Int) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                SkyWindow(night: i == 1) { picture(i).frame(maxWidth: .infinity) }
                Text(L.t(Self.keys[i] + "_t")).font(Theme.label(26)).multilineTextAlignment(.center)
                Text(L.t(Self.keys[i] + "_b")).font(Theme.body(16)).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if i == Self.pages - 1 { lastPage }
            }
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// Your name for friends, and the reminders.
    private var lastPage: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("your_name")).font(Theme.label(14))
                TextField(L.t("your_name_hint"), text: $name)
                    .font(Theme.body(17))
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($typing)
                    .onSubmit { typing = false }
                    .padding(.horizontal, 14).frame(height: 48)
                    .chunky(Theme.white, radius: 12, shadow: 3)
            }
            Button {
                Sound.shared.play("tap", volume: 0.6)
                Task {
                    let ok = await Notify.ask()
                    Prefs.shared.notifications = ok
                    asked = true
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: asked ? (Prefs.shared.notifications ? "checkmark" : "bell.slash") : "bell.fill")
                        .font(.system(size: 16, weight: .bold))
                    Text(L.t(asked ? (Prefs.shared.notifications ? "ob_bell_on" : "ob_bell_off") : "ob_bell"))
                        .font(Theme.label(16))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 13)
            }
            .buttonStyle(ChunkyStyle(fill: asked ? Theme.white : Theme.mint, radius: 14))
            .disabled(asked)
        }
    }

    @ViewBuilder private func picture(_ i: Int) -> some View {
        let up: CGFloat = beat % 2 == 0 ? 0 : -6
        switch i {
        case 0:
            // An egg, and everyone who might be inside.
            VStack(spacing: 10) {
                PetSprite(species: .cat, stage: .egg, pixel: 7).offset(x: beat % 2 == 0 ? -3 : 3)
                HStack(spacing: 6) {
                    ForEach(Array(Species.common.enumerated()), id: \.offset) { n, s in
                        PetSprite(species: s, stage: .baby, mood: (beat + n) % 3 == 0 ? .happy : .idle, pixel: 2.4)
                            .offset(y: (beat + n) % 2 == 0 ? 0 : -3)
                    }
                }
            }
        case 1:
            // It lives on at night, while the phone is in your pocket.
            HStack(alignment: .bottom, spacing: 16) {
                PetSprite(species: .rabbit, stage: .child, mood: beat % 4 < 2 ? .sleep : .idle, pixel: 7)
                VStack(spacing: 8) {
                    Icon("bubble", dot: 4)
                        .overlay(Icon(beat % 4 < 2 ? "onigiri" : "bulb", dot: 3).offset(y: -2))
                    Spacer(minLength: 0).frame(height: 40)
                }
                .offset(y: up)
            }
        case 2:
            // Growing up.
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(TutorialCard.grownStages.enumerated()), id: \.offset) { n, s in
                    PetSprite(species: .fox, stage: s, mood: beat % 5 == n ? .happy : .idle, pixel: 2.6 + CGFloat(n) * 0.5)
                }
            }
        case 3:
            // A life: young to old, and the potion that buys time back.
            HStack(alignment: .bottom, spacing: 14) {
                PetSprite(species: .bear, stage: .senior, mood: beat % 4 == 0 ? .blink : .idle, pixel: 5)
                Icon("p_mend", dot: 4).offset(y: -30 + up)
                Icon("heart", dot: 4).offset(y: -60)
            }
        case 4:
            // Friends: a play date, and one pet looked after by several people.
            HStack(alignment: .bottom, spacing: 8) {
                PetSprite(species: .dog, stage: .child, mood: .happy, pixel: 5).offset(y: up)
                Icon(beat % 2 == 0 ? "heart" : "sparkle", dot: 4).offset(y: -50)
                PetSprite(species: .penguin, stage: .child, mood: .happy, pixel: 5, flipped: true).offset(y: beat % 2 == 0 ? -6 : 0)
            }
        default:
            HStack(alignment: .bottom, spacing: 12) {
                PetSprite(species: .chick, stage: .baby, mood: beat % 2 == 0 ? .happy : .idle, pixel: 7)
                Icon("note", dot: 4).offset(y: -50 + up)
            }
        }
    }
}

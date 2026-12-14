import SwiftUI

// The first-launch tour: the home screen itself, dimmed, with one part lit up at a time and a
// note saying what it's for (the pet, the care buttons, Teach, Play, Friends, the bars, the top
// row), ending with your name and reminders. Shown once; "How to play" in Settings has the cards.

/// Where each part of the home screen is, for the tour to light it up.
struct CoachKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks a part of the home screen the tour can point at.
    func coach(_ id: String) -> some View {
        // Added to what's inside (the care buttons each have a spot within "actions").
        transformAnchorPreference(key: CoachKey.self, value: .bounds) { $0[id] = $1 }
    }
}

struct Tour: View {
    let anchors: [String: Anchor<CGRect>]
    let proxy: GeometryProxy
    var done: () -> Void

    /// Each stop: the part lit up (nil: a card in the middle) and its words.
    static let stops: [(spot: String?, key: String)] = [
        (nil, "tour_hi"),
        ("pet", "tour_pet"),
        ("actions", "tour_care"),
        ("teach", "tour_teach"),
        ("play", "tour_play"),
        ("friends", "tour_friends"),
        ("pets", "tour_pets"),
        ("bars", "tour_bars"),
        ("top", "tour_top"),
        (nil, "tour_ready"),
    ]

    /// Screenshots start partway through.
    static var startStep = 0
    @State private var step = Tour.startStep
    @State private var name = CoParent.shared.myName
    @State private var asked = false
    @FocusState private var typing: Bool

    var body: some View {
        let stop = Self.stops[step]
        let hole: CGRect? = stop.spot.flatMap { anchors[$0] }.map { proxy[$0].insetBy(dx: -6, dy: -6) }
        ZStack(alignment: .topLeading) {
            // The dim, with a window over the part being shown.
            Path { p in
                p.addRect(CGRect(origin: .zero, size: proxy.size).insetBy(dx: -400, dy: -400))
                if let hole { p.addRoundedRect(in: hole, cornerSize: CGSize(width: 18, height: 18), style: .continuous) }
            }
            .fill(Theme.ink.opacity(0.62), style: FillStyle(eoFill: true))
            .contentShape(Rectangle())
            .onTapGesture { next() }
            if let hole {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.yellow, lineWidth: 4)
                    .frame(width: hole.width, height: hole.height)
                    .offset(x: hole.minX, y: hole.minY)
                    .allowsHitTesting(false)
            }
            note(stop.key, hole: hole)
        }
        .animation(.snappy(duration: 0.3), value: step)
        .onChange(of: step) { _, s in typing = false; Stats.shared.tap("tour_\(s + 1)") }
    }

    /// The note: under the lit part if there's room, otherwise above it; in the middle for cards.
    @ViewBuilder private func note(_ key: String, hole: CGRect?) -> some View {
        let w = min(proxy.size.width - 32, 420)
        let x = (proxy.size.width - w) / 2
        let card = VStack(alignment: .leading, spacing: 10) {
            HStack {
                PixelText("\(step + 1)/\(Self.stops.count)", dot: 2, color: Theme.muted)
                Spacer()
                if step < Self.stops.count - 1 {
                    Button(L.t("skip")) { finish(skipped: true) }
                        .font(Theme.label(14)).foregroundStyle(Theme.muted)
                }
            }
            Text(L.t(key + "_t")).font(Theme.label(20))
            Text(L.t(key + "_b")).font(Theme.body(15)).fixedSize(horizontal: false, vertical: true)
            if key == "tour_ready" { ready }
            HStack(spacing: 10) {
                if step > 0 {
                    Button {
                        Sound.shared.play("tap", volume: 0.6)
                        step -= 1
                    } label: {
                        Image(systemName: "chevron.left").font(.system(size: 15, weight: .black)).frame(width: 44, height: 44)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 12))
                }
                Button { next() } label: {
                    Text(L.t(step == Self.stops.count - 1 ? "tour_go" : "next")).font(Theme.label(17))
                        .frame(maxWidth: .infinity).frame(height: 44)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.yellow, radius: 12))
            }
        }
        .padding(16)
        .frame(width: w)
        .foregroundStyle(Theme.ink)
        .chunky(Theme.white, radius: 20)

        if let hole {
            let below = hole.maxY + 14
            let roomBelow = proxy.size.height - below
            if roomBelow > 230 {
                card.offset(x: x, y: below)
            } else {
                card.frame(height: max(0, hole.minY - 14), alignment: .bottom).offset(x: x)
            }
        } else {
            card.offset(y: typing ? -110 : 0)       // above the keyboard while typing your name
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    /// Last stop: your name for friends, and the reminders.
    private var ready: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(L.t("your_name_hint"), text: $name)
                .font(Theme.body(16))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($typing)
                .onSubmit { typing = false }
                .padding(.horizontal, 12).frame(height: 44)
                .chunky(Theme.paper, radius: 12, shadow: 3)
            Button {
                Sound.shared.play("tap", volume: 0.6)
                Task {
                    let ok = await Notify.ask()
                    Prefs.shared.notifications = ok
                    asked = true
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: asked ? (Prefs.shared.notifications ? "checkmark" : "bell.slash") : "bell.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text(L.t(asked ? (Prefs.shared.notifications ? "ob_bell_on" : "ob_bell_off") : "ob_bell")).font(Theme.label(15))
                }
                .frame(maxWidth: .infinity).frame(height: 44)
            }
            .buttonStyle(ChunkyStyle(fill: asked ? Theme.white : Theme.mint, radius: 12))
            .disabled(asked)
        }
    }

    private func next() {
        Sound.shared.play("tap", volume: 0.6)
        if step < Self.stops.count - 1 { step += 1 } else { finish(skipped: false) }
    }

    private func finish(skipped: Bool) {
        typing = false
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty && CoParent.shared.myName.isEmpty { CoParent.shared.myName = n }
        Stats.shared.tap(skipped ? "tour_skip" : "tour_done")
        // One introduction only: the how-to cards don't pop up again when the egg hatches.
        Prefs.shared.tutorialSeen = true
        done()
        // Game Center's sign-in waits until the tour is over.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { GameCenter.shared.start() }
    }
}

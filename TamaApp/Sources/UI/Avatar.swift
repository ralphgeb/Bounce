import SwiftUI

/// Your face for friends: a little pixel person you put together in Settings (face, skin, hair,
/// hair colour, eyes, mouth, hat, background and top). Friends see it next to your name on a pet
/// you look after together. It travels as a short code ("0.2.1.3.0.0.4.1.2"). About half of each
/// kind of part comes with Kibi Plus. The art lives in AvatarArt.swift (tools/make_avatars.py).
struct Avatar: Equatable {
    var face = 0, skin = 0, hair = 1, hairColor = 1, eyes = 0, mouth = 0, hat = 0, back = 0, shirt = 0

    enum Part: String, CaseIterable, Identifiable {
        case face, skin, hair, hairColor, eyes, mouth, hat, back, shirt
        var id: String { rawValue }
        var count: Int {
            switch self {
            case .face: return AvatarArt.faces.count
            case .skin: return AvatarArt.skins.count
            case .hair: return AvatarArt.hair.count
            case .hairColor: return AvatarArt.hairColors.count
            case .eyes: return AvatarArt.eyes.count
            case .mouth: return AvatarArt.mouths.count
            case .hat: return AvatarArt.hats.count
            case .back: return AvatarArt.backs.count
            case .shirt: return AvatarArt.shirts.count
            }
        }
        /// The first ones are free; the rest come with Kibi Plus.
        var free: Int { AvatarArt.free[rawValue] ?? count }
        @MainActor var title: String { L.t("avatar_" + rawValue) }
    }

    subscript(part: Part) -> Int {
        get {
            switch part {
            case .face: return face
            case .skin: return skin
            case .hair: return hair
            case .hairColor: return hairColor
            case .eyes: return eyes
            case .mouth: return mouth
            case .hat: return hat
            case .back: return back
            case .shirt: return shirt
            }
        }
        set {
            let v = ((newValue % part.count) + part.count) % part.count
            switch part {
            case .face: face = v
            case .skin: skin = v
            case .hair: hair = v
            case .hairColor: hairColor = v
            case .eyes: eyes = v
            case .mouth: mouth = v
            case .hat: hat = v
            case .back: back = v
            case .shirt: shirt = v
            }
        }
    }

    static func locked(_ part: Part, _ i: Int) -> Bool { i >= part.free }

    /// Whether this face uses anything from Kibi Plus.
    var usesPlus: Bool { Part.allCases.contains { Self.locked($0, self[$0]) } }

    var code: String { Part.allCases.map { String(self[$0]) }.joined(separator: ".") }

    init() {}
    init?(code: String?) {
        guard let parts = code?.split(separator: ".").compactMap({ Int($0) }) else { return nil }
        if parts.count == Part.allCases.count {
            for (p, v) in zip(Part.allCases, parts) { self[p] = v }
        } else if parts.count == 6 {
            // The first avatars (shape, colour, eyes, mouth, top, background): kept as close as we can.
            face = parts[0] % 3
            skin = parts[1] % AvatarArt.skins.count
            eyes = parts[2] % AvatarArt.eyes.count
            mouth = parts[3] % AvatarArt.mouths.count
            hat = [0, 5, 6, 0, 0, 0, 3, 4][parts[4] % 8]
            back = parts[5] % AvatarArt.backs.count
        } else {
            return nil
        }
    }

    /// A random face: with Kibi Plus from everything, otherwise from the free parts.
    @MainActor
    static func random(plus: Bool? = nil) -> Avatar {
        let plus = plus ?? Plus.shared.active
        var a = Avatar()
        for p in Part.allCases { a[p] = .random(in: 0..<(plus ? p.count : p.free)) }
        // Most people have hair.
        if a.hair == 0 && Bool.random() { a.hair = 1 }
        return a
    }

    /// Yours, if you've made one.
    static var mine: Avatar? {
        get { Avatar(code: UserDefaults.standard.string(forKey: "me.avatar")) }
        set { UserDefaults.standard.set(newValue?.code, forKey: "me.avatar") }
    }

    // MARK: Drawing (20 × 20)

    /// Each cell's colour, row by row, with nil where the background shows.
    func pixels() -> [[Color?]] {
        var g = [[Color?]](repeating: [Color?](repeating: nil, count: 20), count: 20)
        let skinC = AvatarArt.skins[skin], hairC = AvatarArt.hairColors[hairColor], shirtC = AvatarArt.shirts[shirt]
        func colour(_ ch: Character) -> Color? {
            switch ch {
            case "s": return Color(hex: skinC)
            case "d": return Color(hex: Self.scale(skinC, 0.85))
            case "h": return Color(hex: hairC)
            case "H": return Color(hex: Self.lift(hairC))
            case "c": return Color(hex: shirtC)
            case "C": return Color(hex: Self.scale(shirtC, 0.8))
            default: return AvatarArt.fixed[ch].map { Color(hex: $0) }
            }
        }
        var layers = [AvatarArt.body, AvatarArt.faces[face], AvatarArt.cheeks, AvatarArt.eyes[eyes], AvatarArt.mouths[mouth]]
        if !AvatarArt.hair[hair].isEmpty { layers.append(AvatarArt.hair[hair]) }
        if !AvatarArt.hats[hat].isEmpty { layers.append(AvatarArt.hats[hat]) }
        for layer in layers {
            for (y, row) in layer.enumerated() where y < 20 {
                for (x, ch) in row.enumerated() where x < 20 && ch != "." {
                    if let c = colour(ch) { g[y][x] = c }
                }
            }
        }
        return g
    }

    private static func scale(_ c: UInt32, _ f: Double) -> UInt32 {
        let r = UInt32(Double((c >> 16) & 255) * f), g = UInt32(Double((c >> 8) & 255) * f), b = UInt32(Double(c & 255) * f)
        return r << 16 | g << 8 | b
    }

    private static func lift(_ c: UInt32) -> UInt32 {
        let r = min(255, ((c >> 16) & 255) + 60), g = min(255, ((c >> 8) & 255) + 60), b = min(255, (c & 255) + 60)
        return r << 16 | g << 8 | b
    }
}

/// An avatar drawn as pixels on its background, in a rounded square.
struct AvatarView: View {
    var avatar: Avatar
    var size: CGFloat = 40

    var body: some View {
        let px = avatar.pixels()
        Canvas { ctx, s in
            let p = s.width / 20
            for (y, row) in px.enumerated() {
                for (x, c) in row.enumerated() {
                    guard let c else { continue }
                    ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p + 0.35, height: p + 0.35)), with: .color(c))
                }
            }
        }
        .frame(width: size, height: size)
        .background(Color(hex: AvatarArt.backs[avatar.back]))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).strokeBorder(Theme.ink, lineWidth: max(1.5, size / 22)))
    }
}

/// Settings: make your avatar. Each row shows its choices drawn on your current face; the ones
/// with a lock come with Kibi Plus (you can try them on, and keep them once you have Plus).
struct AvatarEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var a = Avatar.mine ?? Avatar.random()
    @State private var plus = Plus.shared
    @State private var showPlus = false
    var saved: (Avatar) -> Void = { _ in }

    /// The rows, in the order you'd build a face.
    private static let rows: [Avatar.Part] = [.hair, .hairColor, .hat, .eyes, .mouth, .skin, .face, .shirt, .back]

    var body: some View {
        let needsPlus = a.usesPlus && !plus.active
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("avatar_title")) { dismiss() }
                HStack {
                    Spacer()
                    AvatarView(avatar: a, size: 150)
                        .overlay(alignment: .topTrailing) {
                            if needsPlus { plusBadge.offset(x: 8, y: -8) }
                        }
                        .animation(.snappy(duration: 0.2), value: a)
                    Spacer()
                }
                HStack(spacing: 10) {
                    Button {
                        Sound.shared.play("select", volume: 0.6)
                        withAnimation(.snappy) { a = .random() }
                    } label: {
                        Label(L.t("avatar_shuffle"), systemImage: "dice.fill").font(Theme.label(15))
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.white))
                    Button {
                        if needsPlus { showPlus = true; return }
                        Avatar.mine = a
                        CloudSave.shared.profileChanged()
                        saved(a)
                        Sound.shared.play("win", volume: 0.6)
                        dismiss()
                    } label: {
                        HStack(spacing: 6) {
                            if needsPlus { Image(systemName: "lock.fill").font(.system(size: 13, weight: .black)) }
                            Text(L.t("save")).font(Theme.label(15))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.yellow))
                }
                if needsPlus {
                    Text(L.t("avatar_plus_note")).font(Theme.body(13)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(Self.rows) { part in picker(part) }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationBackground(Theme.paper)
        .presentationCornerRadius(28)
        .sheet(isPresented: $showPlus) {
            ScrollView { PlusCard().padding(20) }
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.paper)
        }
    }

    private var plusBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: "lock.fill").font(.system(size: 10, weight: .black))
            Text("Plus").font(Theme.label(11))
        }
        .padding(.horizontal, 7).frame(height: 22)
        .background(Capsule().fill(Theme.yellow))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
    }

    private func picker(_ part: Avatar.Part) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(part.title).font(Theme.label(15))
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(0..<part.count, id: \.self) { i in
                            option(part, i)
                        }
                    }
                    .padding(.vertical, 4).padding(.horizontal, 2)
                }
                .onAppear { reader.scrollTo(a[part], anchor: .center) }
            }
        }
    }

    private func option(_ part: Avatar.Part, _ i: Int) -> some View {
        var option = a
        option[part] = i
        let locked = Avatar.locked(part, i) && !plus.active
        return Button {
            Sound.shared.play("tap", volume: 0.5)
            Haptics.tap(.light)
            a = option
        } label: {
            AvatarView(avatar: option, size: 56)
                .overlay(alignment: .bottomTrailing) {
                    if locked {
                        Image(systemName: "lock.fill").font(.system(size: 9, weight: .black))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Theme.yellow))
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
                            .offset(x: 4, y: 4)
                    }
                }
                .padding(4)
                .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .strokeBorder(a[part] == i ? Theme.yellow : .clear, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .id(i)
        .accessibilityLabel("\(part.title) \(i + 1)" + (locked ? ", Kibi Plus" : ""))
    }
}

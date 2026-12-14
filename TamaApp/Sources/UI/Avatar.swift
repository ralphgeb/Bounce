import SwiftUI

/// Your face for friends: a little pixel creature you put together in Settings (head shape,
/// colour, eyes, mouth, what's on top and the background). Friends see it next to your name on a
/// pet you look after together. It travels as a short code ("2.5.1.3.4.0").
struct Avatar: Equatable {
    var shape = 0, color = 0, eyes = 0, mouth = 0, top = 0, back = 0

    static let shapes = 4, colors = 10, eyeKinds = 6, mouths = 6, tops = 8, backs = 8

    static let palette: [Color] = [0xFFD9B3, 0xF2B48C, 0xB97A52, 0x7A4A2E, 0xFFBE45, 0xFF8C6E,
                                   0x5CCAB6, 0x6E9BF5, 0xB79CF2, 0xF0F0EA].map { Color(hex: $0) }
    static let backgrounds: [Color] = [0xDDE7C7, 0xD6E6FA, 0xF7D3A6, 0xFFD6CC, 0xCDEFE8, 0xE9DDFB,
                                       0xFFF0B8, 0x22304F].map { Color(hex: $0) }

    var code: String { [shape, color, eyes, mouth, top, back].map(String.init).joined(separator: ".") }

    init() {}
    init?(code: String?) {
        guard let parts = code?.split(separator: ".").compactMap({ Int($0) }), parts.count == 6 else { return nil }
        shape = parts[0] % Self.shapes; color = parts[1] % Self.colors; eyes = parts[2] % Self.eyeKinds
        mouth = parts[3] % Self.mouths; top = parts[4] % Self.tops; back = parts[5] % Self.backs
    }

    static func random() -> Avatar {
        var a = Avatar()
        a.shape = .random(in: 0..<shapes); a.color = .random(in: 0..<colors); a.eyes = .random(in: 0..<eyeKinds)
        a.mouth = .random(in: 0..<mouths); a.top = .random(in: 0..<tops); a.back = .random(in: 0..<backs)
        return a
    }

    /// Yours, if you've made one.
    static var mine: Avatar? {
        get { Avatar(code: UserDefaults.standard.string(forKey: "me.avatar")) }
        set { UserDefaults.standard.set(newValue?.code, forKey: "me.avatar") }
    }

    // MARK: Drawing (a 16 × 16 grid)

    enum Cell { case ink, skin, shade, white, pink, accent }

    /// The cells, row by row from the top, for the face.
    func cells() -> [[Cell?]] {
        var g = [[Cell?]](repeating: [Cell?](repeating: nil, count: 16), count: 16)
        func put(_ x: Int, _ y: Int, _ c: Cell) { if (0..<16).contains(x) && (0..<16).contains(y) { g[y][x] = c } }
        // Head: rows 5…14, a shape per kind (left edge for each row; mirrored).
        let rows: [Int]
        switch shape {
        case 1: rows = [3, 2, 2, 2, 2, 2, 2, 2, 2, 3]          // square
        case 2: rows = [5, 4, 3, 3, 3, 3, 3, 3, 4, 5]          // tall (narrow)
        case 3: rows = [3, 2, 1, 1, 1, 1, 1, 1, 2, 3]          // wide
        default: rows = [5, 3, 2, 2, 1, 1, 2, 2, 3, 5]         // round
        }
        for (i, l) in rows.enumerated() {
            let y = 5 + i, r = 15 - l
            for x in l...r { put(x, y, (x == l || x == r) ? .ink : .skin) }
            if i == 0 || i == rows.count - 1 { for x in l...r { put(x, y, .ink) } }
        }
        // A bit of shade along the bottom.
        for x in (rows[8] + 1)...(14 - rows[8]) { put(x, 13, .shade) }
        // Top: none, cat ears, bunny ears, antenna, tuft, horn, crown, bow.
        let lx = rows[0], rx = 15 - rows[0]
        switch top {
        case 1: for (x, y) in [(lx, 4), (lx, 3), (lx + 1, 4), (rx, 4), (rx, 3), (rx - 1, 4)] { put(x, y, .ink) }
            put(lx + 1, 5, .pink); put(rx - 1, 5, .pink)
        case 2: for y in 0...4 { put(5, y, .ink); put(10, y, .ink) }
            for y in 1...4 { put(6, y, .pink); put(9, y, .pink) }
            put(6, 0, .ink); put(9, 0, .ink)
        case 3: for y in 2...4 { put(8, y, .ink) }; put(7, 1, .accent); put(8, 1, .accent); put(7, 2, .accent)
        case 4: for (x, y) in [(6, 4), (7, 3), (8, 4), (8, 2), (9, 3), (10, 4)] { put(x, y, .ink) }
        case 5: put(7, 4, .accent); put(8, 4, .accent); put(7, 3, .accent); put(8, 2, .accent); put(8, 3, .ink)
        case 6: for x in 5...10 { put(x, 4, .accent) }; for x in [5, 7, 8, 10] { put(x, 3, .accent) }; put(5, 2, .accent); put(10, 2, .accent); put(7, 2, .accent)
        case 7: for (x, y) in [(9, 3), (9, 4), (10, 4), (11, 3), (11, 4), (12, 4), (12, 3), (10, 3)] { put(x, y, .pink) }; put(10, 4, .ink)
        default: break
        }
        // Eyes.
        switch eyes {
        case 1: for x in [5, 6, 9, 10] { put(x, 9, .ink) }                                // sleepy lines
        case 2: put(5, 8, .ink); put(6, 9, .ink); put(10, 8, .ink); put(9, 9, .ink)        // happy arcs
        case 3: for (x, y) in [(5, 8), (6, 8), (5, 9), (6, 9), (9, 8), (10, 8), (9, 9), (10, 9)] { put(x, y, .ink) }
            put(5, 8, .white); put(9, 8, .white)                                           // big shiny
        case 4: put(5, 9, .ink); put(10, 9, .ink); put(6, 8, .ink); put(9, 8, .ink)        // determined
        case 5: put(5, 8, .ink); put(5, 9, .ink); put(10, 9, .ink); put(9, 9, .ink)        // wink
        default: put(5, 8, .ink); put(5, 9, .ink); put(10, 8, .ink); put(10, 9, .ink)     // dots
        }
        // Mouth.
        switch mouth {
        case 1: for x in 7...8 { put(x, 11, .ink) }; put(6, 10, .ink); put(9, 10, .ink)   // big smile
        case 2: put(7, 11, .ink); put(8, 11, .ink); put(7, 12, .pink); put(8, 12, .pink)  // tongue
        case 3: put(7, 11, .ink); put(8, 11, .ink); put(7, 10, .ink); put(8, 10, .ink)    // o
        case 4: put(6, 11, .ink); put(7, 10, .ink); put(8, 11, .ink); put(9, 10, .ink)    // cat w
        case 5: for x in 6...9 { put(x, 11, .ink) }                                       // flat
        default: put(7, 11, .ink); put(8, 11, .ink); put(6, 10, .ink); put(9, 10, .ink)   // smile
        }
        // Cheeks.
        put(4, 10, .pink); put(11, 10, .pink)
        return g
    }
}

/// An avatar drawn as pixels on its background, in a rounded square.
struct AvatarView: View {
    var avatar: Avatar
    var size: CGFloat = 40

    var body: some View {
        let cells = avatar.cells()
        let skin = Avatar.palette[avatar.color]
        Canvas { ctx, s in
            let p = s.width / 16
            for (y, row) in cells.enumerated() {
                for (x, c) in row.enumerated() {
                    guard let c else { continue }
                    let color: Color
                    switch c {
                    case .ink: color = Theme.ink
                    case .skin: color = skin
                    case .shade: color = skin.opacity(0.75)
                    case .white: color = .white
                    case .pink: color = Theme.pink
                    case .accent: color = Theme.yellow
                    }
                    ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p + 0.3, height: p + 0.3)), with: .color(color))
                }
            }
        }
        .padding(size * 0.06)
        .frame(width: size, height: size)
        .background(Avatar.backgrounds[avatar.back])
        .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).strokeBorder(Theme.ink, lineWidth: max(1.5, size / 22)))
    }
}

/// Settings: make your avatar. Each row shows the choices drawn on your current face.
struct AvatarEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var a = Avatar.mine ?? Avatar.random()
    var saved: (Avatar) -> Void = { _ in }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("avatar_title")) { dismiss() }
                HStack {
                    Spacer()
                    AvatarView(avatar: a, size: 150)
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
                        Avatar.mine = a
                        saved(a)
                        Sound.shared.play("win", volume: 0.6)
                        dismiss()
                    } label: {
                        Text(L.t("save")).font(Theme.label(15)).frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.yellow))
                }
                picker("avatar_shape", Avatar.shapes) { var x = a; x.shape = $0; return x }
                picker("avatar_color", Avatar.colors) { var x = a; x.color = $0; return x }
                picker("avatar_eyes", Avatar.eyeKinds) { var x = a; x.eyes = $0; return x }
                picker("avatar_mouth", Avatar.mouths) { var x = a; x.mouth = $0; return x }
                picker("avatar_top", Avatar.tops) { var x = a; x.top = $0; return x }
                picker("avatar_back", Avatar.backs) { var x = a; x.back = $0; return x }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationBackground(Theme.paper)
        .presentationCornerRadius(28)
    }

    private func picker(_ key: String, _ count: Int, _ make: @escaping (Int) -> Avatar) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t(key)).font(Theme.label(15))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(0..<count, id: \.self) { i in
                        let option = make(i)
                        Button {
                            Sound.shared.play("tap", volume: 0.5)
                            Haptics.tap(.light)
                            a = option
                        } label: {
                            AvatarView(avatar: option, size: 54)
                                .padding(3)
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(option == a ? Theme.yellow : .clear, lineWidth: 3))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}

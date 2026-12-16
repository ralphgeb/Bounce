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

/// The app's screens are made for a phone. On a big portrait screen (an iPad, a foldable opened
/// upright) they stay phone-shaped in the middle with the paper background all around; opened
/// sideways they get the whole screen, which HomeView splits in two (the pet on the left,
/// everything else on the right). When a screen is too short (a phone on its side) they scroll.
struct AppColumn: ViewModifier {
    static let maxWidth: CGFloat = 460
    /// An upright iPad: the phone layout, as big as the screen allows.
    static let portraitWidth: CGFloat = 760
    static let maxHeight: CGFloat = 1240
    static let minHeight: CGFloat = 640
    @Environment(\.inPane) private var inPane
    /// Bumped when the device turns, so the layout is worked out again from the window.
    @State private var turns = 0

    func body(content: Content) -> some View {
        GeometryReader { geo in
            // Never wider or taller than the window: turning an iPad upright once left the old
            // sideways size here, and the two-pane layout ran off the edge of the portrait screen.
            let size = inPane ? geo.size : Layout.windowSize(geo.size, turns)
            let full = (size: size, safeAreaInsets: geo.safeAreaInsets)
            // Measured edge to edge, so the two panes can sit an even gap from the glass.
            let glass = inPane ? full.safeAreaInsets : Layout.insets(full.safeAreaInsets)
            let room = CGSize(width: max(0, full.size.width - glass.leading - glass.trailing),
                              height: max(0, full.size.height - glass.top - glass.bottom))
            let split = Layout.split(room)
            // The Duo's rounded corners: the phone column keeps a little further in from the glass.
            let edge = Layout.duo && !split && !inPane ? EdgeInsets(top: 6, leading: 14, bottom: 8, trailing: 14) : EdgeInsets()
            let safe = EdgeInsets(top: glass.top + edge.top, leading: glass.leading + edge.leading,
                                  bottom: glass.bottom + edge.bottom, trailing: glass.trailing + edge.trailing)
            let inner = CGSize(width: max(0, room.width - edge.leading - edge.trailing),
                               height: max(0, room.height - edge.top - edge.bottom))
            let wide = inner.width > 600
            // Sideways and wide (a foldable opened, an iPad): the whole screen, in two panes.
            // Otherwise a phone-shaped column, a little wider on a big portrait screen.
            let w = split ? full.size.width : wide ? min(inner.width - 48, Self.portraitWidth) : inner.width
            let h = split ? (Layout.forced ? min(full.size.height, full.size.width * 0.7) : full.size.height)
                : wide ? min(inner.height - 24, Self.maxHeight) : inner.height
            let scroll = h < Self.minHeight && !split
            // One view tree whatever the size: switching trees (the keyboard shrinking the screen
            // used to do it) rebuilt the home screen and closed the sheet that was open.
            let page = ScrollView(showsIndicators: false) {
                content
                    // Turning the device starts the screen afresh in its new shape (nothing left
                    // half-swiped or sized for the old way round).
                    .id(inPane ? 0 : (split ? 1 : 2))
                    .environment(\.screenInsets, split ? safe : EdgeInsets())
                    .frame(width: w, height: scroll ? Self.minHeight : h)
                    .frame(maxWidth: .infinity, minHeight: split ? full.size.height : inner.height)
            }
            .scrollDisabled(!scroll)
            .scrollBounceBehavior(.basedOnSize)
            .padding(split ? EdgeInsets() : safe)
            // Exactly the window's size, from its top-left corner: after a turn the space we're
            // given can still be the old sideways shape for a while, and centring in that pushed
            // everything off to the right of an upright iPad.
            page
                .frame(width: size.width, height: size.height)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .ignoresSafeArea(.container)
        .ignoresSafeArea(.keyboard)
        .background {
            ZStack {
                Theme.paper
                GridSky(cell: 26).opacity(0.35)
            }
            .ignoresSafeArea()
        }
        .onReceive(NotificationCenter.default.publisher(for: Layout.reshaped)) { _ in turns += 1 }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            // Once now, and once more after the turn has settled.
            turns += 1
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                turns += 1
                try? await Task.sleep(for: .milliseconds(800))
                turns += 1
            }
        }
    }
}

extension View {
    func appColumn() -> some View { modifier(AppColumn()) }
}

// MARK: Two panes (a foldable opened sideways)

private struct PaneCloseKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
private struct InPaneKey: EnvironmentKey { static let defaultValue = false }
private struct ScreenInsetsKey: EnvironmentKey { static let defaultValue = EdgeInsets() }

extension EnvironmentValues {
    /// Set when a screen is shown in the right-hand pane instead of a sheet: how to close it.
    var paneClose: (() -> Void)? {
        get { self[PaneCloseKey.self] }
        set { self[PaneCloseKey.self] = newValue }
    }
    /// True inside the right-hand pane: games open there too, not full screen.
    var inPane: Bool {
        get { self[InPaneKey.self] }
        set { self[InPaneKey.self] = newValue }
    }
    /// The two-pane layout runs edge to edge: the status bar, camera and home bar it must clear.
    var screenInsets: EdgeInsets {
        get { self[ScreenInsetsKey.self] }
        set { self[ScreenInsetsKey.self] = newValue }
    }
}

enum Layout {
    /// Screenshots: the sideways layout on an upright simulator (debug builds only).
    /// Read from the launch arguments, so it holds from the very first layout.
    static var forced = UserDefaults.standard.string(forKey: "demo")?.hasPrefix("split") ?? false

    /// Wide enough, and sideways: the pet on the left, everything else on the right (an iPad or an
    /// unfolded iPhone Duo on its side). Upright (an iPad or an open Duo held portrait) is never
    /// split, whatever size comes in: it gets the phone column, as big as fits. A Duo's cover
    /// screen is a phone.
    @MainActor static func split(_ size: CGSize) -> Bool {
        if forced { return size.width >= 700 }
        if upright { return false }
        return size.width >= 760 && size.width > size.height * 1.05
    }

    /// The app's window is upright (portrait), as iOS says, not as a size might suggest.
    @MainActor static var activeScene: UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }

    /// An iPhone (a Duo's screens included) lays out from its own geometry, as Jeroboam does. An iPad
    /// goes by its window: after a turn its geometry kept the old upright size, and the sideways
    /// iPad got one long column running off the bottom instead of the two panes.
    static let local = UIDevice.current.userInterfaceIdiom != .pad

    /// Posted when the window changes shape without the device turning (a Duo folding or unfolding).
    static let reshaped = Notification.Name("kibi.layout.reshaped")

    @MainActor static var upright: Bool {
        // An iPhone goes by the size it is given (split() already wants it wider than tall).
        if Self.local { return false }
        guard let scene = activeScene else { return false }
        // The window's own shape decides (an unfolded iPhone Duo can be wide while iOS still calls
        // it portrait); only a square window falls back on what iOS says.
        let b = scene.coordinateSpace.bounds.size
        if abs(b.width - b.height) > 2 { return b.height > b.width }
        return scene.effectiveGeometry.interfaceOrientation.isPortrait
    }

    /// The gap between the panes and the edge of the glass. Any phone's two panes (an unfolded Duo,
    /// a big iPhone on its side) keep well in from its rounded corners.
    @MainActor static var gap: CGFloat {
        UIDevice.current.userInterfaceIdiom == .phone ? max(24, screenCorner * 0.42) : 14
    }

    /// An iPhone Duo (either screen): nearly as wide as it is tall, with big rounded corners, so
    /// everything keeps further from the edges than on a plain iPhone. Judged by the screen and
    /// by the window itself (no plain iPhone, upright or sideways, is ever this square).
    @MainActor static var duo: Bool {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return false }
        func square(_ b: CGSize) -> Bool { b.width > 0 && b.height > 0 && max(b.width, b.height) / min(b.width, b.height) < 1.7 }
        if square(UIScreen.main.bounds.size) || square(UIScreen.main.nativeBounds.size) { return true }
        return square(activeScene?.coordinateSpace.bounds.size ?? .zero)
    }

    /// The rounding of the screen itself (0 when iOS doesn't say).
    static let screenCorner: CGFloat = {
        let key = ["_display", "Corner", "Radius"].joined()
        guard UIScreen.main.responds(to: NSSelectorFromString(key)) else { return 0 }
        return (UIScreen.main.value(forKey: key) as? CGFloat) ?? 0
    }()

    /// A pane's corners: the screen's own curve, less the gap, so the two run side by side
    /// (the way an iPhone's sheets follow its corners).
    @MainActor static var paneRadius: CGFloat { screenCorner > 0 ? max(18, screenCorner - gap) : (duo ? 30 : 26) }

    /// The size of the app's window (the geometry's when there is no window yet). `turns` is
    /// only there so a turn of the device works this out again.
    @MainActor static func windowSize(_ fallback: CGSize, _ turns: Int) -> CGSize {
        _ = turns
        // An iPhone (an iPhone Duo's screens included) trusts its own geometry, as Jeroboam does: the
        // app-wide window and scene sizes didn't match the screen the app was on after a fold, and
        // the home column was laid out too wide and pushed to the right.
        if Self.local { return fallback }
        // The scene's own bounds: a window can still hold its old shape for a moment after an
        // iPhone Duo folds, unfolds or turns, and a column centred in that ran off to the right.
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        let sceneSize = activeScene?.coordinateSpace.bounds.size
        guard let b = sceneSize ?? window?.bounds.size, b.width > 0, b.height > 0 else { return fallback }
        // Still the old shape, turned on its side: the window is the truth.
        let wasSideways = abs(fallback.width - b.height) < 2 && abs(fallback.height - b.width) < 2 && abs(b.width - b.height) > 2
        if wasSideways { return b }
        // Otherwise never bigger than the window (a sheet is smaller, and keeps its own size).
        return CGSize(width: min(fallback.width, b.width), height: min(fallback.height, b.height))
    }

    /// The safe area as the geometry gave it, or from the window when it came back empty.
    @MainActor static func insets(_ e: EdgeInsets) -> EdgeInsets {
        if e.top + e.bottom + e.leading + e.trailing > 0 { return e }
        // Always asked of the window when the geometry says nothing (the column ignores the safe
        // area, so it usually does): without this an iPhone's page ran under the clock and off the
        // bottom. Only the window's size is left to the geometry.
        let window = activeScene?.keyWindow
            ?? UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        guard let i = window?.safeAreaInsets else { return e }
        return EdgeInsets(top: i.top, leading: i.left, bottom: i.bottom, trailing: i.right)
    }
}

/// Arabic reads right to left: the sheets, tour and pop-ups mirror. The home screen and the games
/// keep their left-to-right layout (arrows, swipes and pixel scenes stay where they are).
private struct ReadingDirection: ViewModifier {
    func body(content: Content) -> some View {
        content.environment(\.layoutDirection, Prefs.shared.rtl ? .rightToLeft : .leftToRight)
    }
}

extension View {
    func readingDirection() -> some View { modifier(ReadingDirection()) }
}

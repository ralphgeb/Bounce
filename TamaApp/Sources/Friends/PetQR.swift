import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

/// A QR code drawn the friendly way: round dots instead of squares, soft rounded corner eyes in
/// the pet's colour, and the pet itself sitting in the middle (the code's highest error
/// correction leaves room for it).
struct PetQR: View {
    let text: String
    let pet: Pet
    var size: CGFloat = 240

    var body: some View {
        let m = QRMatrix.make(text)
        let colors = pet.species.palette
        ZStack {
            Canvas { ctx, s in
                guard let m else { return }
                let n = m.size
                let cell = s.width / CGFloat(n)
                let hole = Self.hole(n)
                for y in 0..<n {
                    for x in 0..<n where m.dark(x, y) {
                        if Self.inEye(x, y, n) || hole.contains(CGPoint(x: x, y: y)) { continue }
                        let r = CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell).insetBy(dx: cell * 0.1, dy: cell * 0.1)
                        ctx.fill(Path(ellipseIn: r), with: .color(Theme.ink))
                    }
                }
                for (ex, ey) in [(0, 0), (n - 7, 0), (0, n - 7)] {
                    let outer = CGRect(x: CGFloat(ex) * cell, y: CGFloat(ey) * cell, width: cell * 7, height: cell * 7)
                    ctx.stroke(Path(roundedRect: outer.insetBy(dx: cell / 2, dy: cell / 2), cornerRadius: cell * 2),
                               with: .color(Theme.ink), lineWidth: cell)
                    let inner = outer.insetBy(dx: cell * 2, dy: cell * 2)
                    ctx.fill(Path(roundedRect: inner, cornerRadius: cell * 1.1), with: .color(pet.species == .fox ? colors.body : colors.accent))
                    ctx.stroke(Path(roundedRect: inner, cornerRadius: cell * 1.1), with: .color(Theme.ink), lineWidth: cell * 0.35)
                }
            }
            .frame(width: size, height: size)
            if let m {
                let cell = size / CGFloat(m.size)
                let w = CGFloat(Self.holeSide(m.size)) * cell
                ZStack {
                    RoundedRectangle(cornerRadius: w * 0.26).fill(Theme.sky)
                    RoundedRectangle(cornerRadius: w * 0.26).strokeBorder(Theme.ink, lineWidth: 3)
                    PetSprite(species: pet.species, stage: pet.stage == .egg ? .baby : pet.stage, mood: .happy, hat: pet.hat,
                              pixel: (w * 0.8 / 16).rounded(.down), form: pet.form)
                }
                .frame(width: w * 0.92, height: w * 0.92)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("QR code")
    }

    private static func inEye(_ x: Int, _ y: Int, _ n: Int) -> Bool {
        (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7)
    }

    /// The middle, kept clear for the pet: about a fifth of the side, well inside what level H
    /// error correction can lose.
    static func holeSide(_ n: Int) -> Int {
        var s = Int((Double(n) * 0.26).rounded())
        if s % 2 != n % 2 { s += 1 }
        return s
    }

    private static func hole(_ n: Int) -> CGRect {
        let s = holeSide(n)
        let o = (n - s) / 2
        return CGRect(x: o, y: o, width: s - 1, height: s - 1)
    }
}

/// The dark and light squares of a QR code, read from Core Image.
struct QRMatrix {
    let size: Int
    private let bits: [Bool]

    func dark(_ x: Int, _ y: Int) -> Bool { bits[y * size + x] }

    static func make(_ text: String) -> QRMatrix? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "H"
        guard let out = f.outputImage else { return nil }
        let ctx = CIContext(options: [.useSoftwareRenderer: false])
        let w = Int(out.extent.width), h = Int(out.extent.height)
        guard let cg = ctx.createCGImage(out, from: out.extent) else { return nil }
        var pixels = [UInt8](repeating: 255, count: w * h)
        guard let space = CGColorSpace(name: CGColorSpace.linearGray),
              let bmp = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                  space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        bmp.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        // Core Image may add a margin: the code starts at the first dark square on the diagonal
        // (the corner of the top-left eye).
        var m = 0
        while m < w / 2 && pixels[m * w + m] >= 128 { m += 1 }
        let n = w - 2 * m
        guard n > 0 else { return nil }
        var b = [Bool](repeating: false, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                b[y * n + x] = pixels[(y + m) * w + (x + m)] < 128
            }
        }
        return QRMatrix(size: n, bits: b)
    }
}

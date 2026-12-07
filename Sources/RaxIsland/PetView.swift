import SwiftUI

/// Especies de mascota. Todas son sprites de 14×10 que comparten la misma lógica de caras;
/// cada una define dónde van los ojos, la boca y las mejillas.
enum PetSpecies: String, CaseIterable, Identifiable {
    case gato, fantasma, rana, robot, pulpo
    var id: String { rawValue }

    var label: String {
        switch self {
        case .gato: return "Gato"
        case .fantasma: return "Fantasma"
        case .rana: return "Rana"
        case .robot: return "Robot"
        case .pulpo: return "Pulpo"
        }
    }

    /// Fotogramas del sprite. b = cuerpo, v = pantalla oscura, a = luz de antena.
    var frames: [[String]] {
        switch self {
        case .gato:
            return [[
                ".b..........b.",
                ".bb........bb.",
                ".bbbbbbbbbbbb.",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                ".bbbbbbbbbbbb.",
                "..bb......bb..",
            ]]
        case .fantasma:
            let top = [
                "....bbbbbb....",
                "..bbbbbbbbbb..",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
            ]
            return [top + [".bb.bb..bb.bb."], top + [".b.bb.bb.bb.b."]]
        case .rana:
            return [[
                ".bbbb....bbbb.",
                "bbbbbb..bbbbbb",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                "bbbbbbbbbbbbbb",
                ".bbbbbbbbbbbb.",
                "..bbbbbbbbbb..",
                ".bbb......bbb.",
            ]]
        case .robot:
            return [[
                "......aa......",
                ".......b......",
                ".bbbbbbbbbbbb.",
                "bbvvvvvvvvvvbb",
                "bbvvvvvvvvvvbb",
                "bbvvvvvvvvvvbb",
                "bbvvvvvvvvvvbb",
                "bbvvvvvvvvvvbb",
                ".bbbbbbbbbbbb.",
                "..bb......bb..",
            ]]
        case .pulpo:
            let head = [
                "....bbbbbb....",
                "..bbbbbbbbbb..",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
                ".bbbbbbbbbbbb.",
            ]
            return [head + [".bb.bb..bb.bb.", "bb..b....b..bb"],
                    head + [".bb.bb..bb.bb.", ".bb.b....b.bb."]]
        }
    }

    /// Columna izquierda de cada ojo (los ojos miden 2×2).
    var eyeCols: (l: Int, r: Int) {
        switch self {
        case .rana: return (2, 10)
        default: return (3, 9)
        }
    }
    var eyeRow: Int {
        switch self {
        case .rana: return 1
        case .pulpo: return 2
        case .fantasma: return 3
        default: return 4
        }
    }
    var mouthRow: Int {
        switch self {
        case .rana: return 5
        case .pulpo: return 5
        case .fantasma: return 6
        default: return 7
        }
    }
    var cheeks: (row: Int, l: Int, r: Int)? {
        switch self {
        case .gato: return (6, 1, 12)
        case .fantasma: return (5, 2, 11)
        case .rana: return (4, 1, 12)
        case .pulpo: return (4, 2, 11)
        case .robot: return nil
        }
    }
    var animationSpeed: Double { self == .pulpo ? 2.5 : 3.5 }

    static var current: PetSpecies {
        PetSpecies(rawValue: Pref.d.string(forKey: Pref.petSpecies) ?? "") ?? .gato
    }
}

/// Mascota pixel art que cambia según su estado de ánimo.
struct PetView: View {
    let mood: PetMood
    var pixel: CGFloat = 1.6
    /// Fuerza una especie (para las vistas previas); si es nil usa la de los ajustes.
    var species: PetSpecies? = nil

    @Environment(\.raxIslandPaused) private var paused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Pref.petColor) private var petColor = PetPalette.crema.rawValue
    @AppStorage(Pref.petSpecies) private var petSpecies = PetSpecies.gato.rawValue

    static let cols = 14
    static let rows = 10

    var body: some View {
        // Dormida se mueve poco: 5 fps bastan. En pausa (pantalla apagada/bloqueada) no redibuja.
        TimelineView(.animation(minimumInterval: mood == .sleeping ? 1.0 / 5.0 : 1.0 / 15.0, paused: paused)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            Canvas { gc, _ in draw(in: &gc, t: t) }
        }
        // Margen extra arriba/derecha para las "z", corazones, confeti…
        .frame(width: CGFloat(Self.cols + 4) * pixel, height: CGFloat(Self.rows + 4) * pixel)
    }

    private var kind: PetSpecies { species ?? PetSpecies(rawValue: petSpecies) ?? .gato }

    private var bodyColor: Color {
        switch mood {
        case .stressed: return Color(red: 1.0, green: 0.72, blue: 0.64)
        case .frustrated: return Color(red: 1.0, green: 0.66, blue: 0.58)
        case .worried: return Color(red: 0.78, green: 0.86, blue: 1.0)
        case .sad: return Color(red: 0.8, green: 0.82, blue: 0.9)
        case .sleeping: return Color(red: 0.78, green: 0.74, blue: 0.68)
        default: return (PetPalette(rawValue: petColor) ?? .crema).color
        }
    }

    /// Azar estable: el mismo número da siempre el mismo resultado (0..<1000).
    private static func noise(_ n: Int) -> Int {
        var x = UInt64(bitPattern: Int64(n)) &+ 0x9E37_79B9_7F4A_7C15
        x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
        x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int((x ^ (x >> 31)) % 1000)
    }

    /// Pequeñas acciones al azar cuando está tranquilo, para que parezca vivo.
    private enum IdleAction { case none, lookLeft, lookRight, hop, stretch }
    private func idleAction(_ t: Double) -> (IdleAction, Double) {
        let slot = Int(t / 5)
        let local = t - Double(slot) * 5
        guard local < 1.6 else { return (.none, local) }
        switch Self.noise(slot) % 7 {
        case 0: return (.lookLeft, local)
        case 1: return (.lookRight, local)
        case 2: return (.hop, local)
        case 3: return (.stretch, local)
        default: return (.none, local)
        }
    }

    private func draw(in gc: inout GraphicsContext, t rawT: Double) {
        // "Reducir movimiento": congelamos el tiempo salvo para parpadear de vez en cuando
        let t = reduceMotion ? 0.5 : rawT
        let p = pixel
        let k = kind
        let (idle, idleT) = mood == .idle ? idleAction(t) : (.none, 0)

        // Movimiento por estado
        var dx = 0, dy = 0
        switch mood {
        case .idle:
            switch idle {
            case .hop: dy = -Int((abs(sin(idleT / 0.8 * .pi)) * 2).rounded())
            case .stretch: dy = -1
            default: dy = sin(t * 2.2) > 0.6 ? -1 : 0
            }
        case .curious: dy = sin(t * 2.2) > 0.6 ? -1 : 0
        case .focused: dy = Int(t * 8) % 2 == 0 ? -1 : 0
        case .working: dy = Int(t * 3) % 2 == 0 ? 0 : -1
        case .happy:
            let ph = (t * 2.5).truncatingRemainder(dividingBy: 1)
            dy = -Int((sin(ph * .pi) * 3).rounded())
        case .celebrating:
            let ph = (t * 3.2).truncatingRemainder(dividingBy: 1)
            dy = -Int((sin(ph * .pi) * 3).rounded())
            dx = Int(t * 3.2) % 2 == 0 ? -1 : 1
        case .love: dy = sin(t * 3) > 0 ? -1 : 0
        case .stressed: dx = Int(t * 14) % 2 == 0 ? -1 : 1
        case .frustrated:
            // Resopla cada poco: un temblor corto
            if t.truncatingRemainder(dividingBy: 1.8) < 0.3 { dx = Int(t * 20) % 2 == 0 ? -1 : 1 }
        case .sad: dy = 1
        case .worried: dx = sin(t * 3) > 0.7 ? 1 : 0
        case .sleeping: dy = sin(t * 1.2) > 0 ? 1 : 0
        case .sleepy: dy = sin(t * 0.9) > 0 ? 1 : 0
        }
        // El fantasma siempre flota
        if k == .fantasma && mood != .happy && mood != .celebrating {
            dy += Int((sin(t * 1.8) * 1.2).rounded()) - 1
        }

        let ox = 1 + dx, oy = 3 + dy  // origen del sprite en la rejilla
        func px(_ c: Int, _ r: Int, _ color: Color) {
            gc.fill(Path(CGRect(x: CGFloat(ox + c) * p, y: CGFloat(oy + r) * p, width: p, height: p)), with: .color(color))
        }
        /// Píxel en coordenadas absolutas del lienzo (no se mueve con la mascota)
        func ap(_ c: Double, _ r: Double, _ color: Color) {
            gc.fill(Path(CGRect(x: CGFloat(c) * p, y: CGFloat(r) * p, width: p, height: p)), with: .color(color))
        }

        // Cuerpo (los sprites animados alternan fotograma; más rápido si está contento)
        let frames = k.frames
        let fast: Set<PetMood> = [.happy, .focused, .celebrating, .working]
        let speed = mood == .sleeping || mood == .sleepy ? 1.0 : (fast.contains(mood) ? k.animationSpeed * 2 : k.animationSpeed)
        let sprite = frames[Int(t * speed) % frames.count]
        let visor = Color(red: 0.12, green: 0.13, blue: 0.16)
        let antennaOn = Int(t * (mood == .working ? 5 : 1.6)) % 2 == 0
        let antenna: Color = mood == .stressed || mood == .frustrated ? .red
            : mood == .working ? Color(red: 1, green: 0.8, blue: 0.3) : Color(red: 0.4, green: 1, blue: 0.6)
        for (r, line) in sprite.enumerated() {
            for (c, ch) in line.enumerated() {
                switch ch {
                case "b": px(c, r, bodyColor)
                case "v": px(c, r, visor)
                case "a": px(c, r, antennaOn ? antenna : antenna.opacity(0.3))
                default: break
                }
            }
        }

        // El robot "dibuja" la cara con luz cian sobre su pantalla
        let ink = k == .robot ? Color(red: 0.4, green: 0.95, blue: 1) : Color(red: 0.1, green: 0.1, blue: 0.12)
        let shine: Color = k == .robot ? visor : .white
        let blinking = (rawT.truncatingRemainder(dividingBy: 3.7)) < 0.14
        let er = k.eyeRow, m = k.mouthRow
        let L = k.eyeCols.l, R = k.eyeCols.r

        // Hacia dónde mira (desplaza los ojos una columna)
        var look = 0
        if idle == .lookLeft { look = -1 }
        if idle == .lookRight { look = 1 }
        if mood == .working { look = [-1, 0, 1, 0][Int(t * 1.5) % 4] }  // "lee" de lado a lado
        let eyes = [L + look, R + look]

        // Bostezo: cada ~5 s durante 1,2 s
        let yawning = mood == .sleepy && t.truncatingRemainder(dividingBy: 5) < 1.2

        // Ojos
        func fullEyes(shineAt: Int?) {
            for e in eyes {
                px(e, er, ink); px(e + 1, er, ink); px(e, er + 1, ink); px(e + 1, er + 1, ink)
                if let s = shineAt { px(e + s, er, shine) }
            }
        }
        func closedEyes(_ color: Color? = nil) {
            for e in eyes { px(e, er + 1, color ?? ink); px(e + 1, er + 1, color ?? ink) }
        }
        func happyEyes() {
            for c in [L, R + 1] { px(c - 1, er + 1, ink); px(c, er, ink); px(c + 1, er + 1, ink) }
        }
        switch mood {
        case .sleeping:
            closedEyes()
        case .sleepy:
            if yawning || blinking { closedEyes() } else {
                closedEyes()
                for e in eyes { px(e, er, ink.opacity(0.45)); px(e + 1, er, ink.opacity(0.45)) }
            }
        case .happy, .love, .celebrating:
            happyEyes()
        case .sad:
            closedEyes()
            px(L - 1, er - 1, ink); px(L, er - 1, ink)
            px(R + 1, er - 1, ink); px(R + 2, er - 1, ink)
        case .frustrated:
            // Párpados en diagonal hacia el centro: cara de enfado
            px(L + 1, er, ink); px(L, er + 1, ink); px(L + 1, er + 1, ink)
            px(R, er, ink); px(R, er + 1, ink); px(R + 1, er + 1, ink)
        case .focused:
            for e in eyes {
                px(e, er + 1, ink); px(e + 1, er + 1, ink)
                px(e, er, ink.opacity(0.35)); px(e + 1, er, ink.opacity(0.35))
            }
        case .working:
            fullEyes(shineAt: look >= 0 ? 1 : 0)
        case .stressed, .worried:
            fullEyes(shineAt: 0)
        case .idle, .curious:
            if blinking || idle == .stretch { closedEyes() } else {
                fullEyes(shineAt: mood == .curious ? 1 : nil)
            }
        }

        // Boca
        switch mood {
        case .happy, .curious, .love:
            px(5, m, ink); px(6, m + 1, ink); px(7, m + 1, ink); px(8, m, ink)
        case .celebrating:
            for c in 5...8 { px(c, m, ink) }
            px(6, m + 1, ink); px(7, m + 1, ink)
        case .sad, .worried:
            px(5, m + 1, ink); px(6, m, ink); px(7, m, ink); px(8, m + 1, ink)
        case .stressed:
            px(5, m + 1, ink); px(6, m, ink); px(7, m + 1, ink); px(8, m, ink)
        case .frustrated:
            for c in 5...8 { px(c, m + 1, ink) }
        case .sleeping:
            px(6, m, ink.opacity(0.6))
        case .sleepy:
            if yawning { px(6, m, ink); px(7, m, ink); px(6, m + 1, ink); px(7, m + 1, ink) }
            else { px(6, m, ink.opacity(0.6)) }
        case .working:
            // Murmura: la boca cambia de tamaño
            px(6, m, ink); if Int(t * 4) % 2 == 0 { px(7, m, ink) }
        case .idle, .focused:
            px(6, m, ink); px(7, m, ink)
        }

        // Mejillas
        if [.happy, .curious, .love, .celebrating].contains(mood), let ch = k.cheeks {
            let blush = Color(red: 1.0, green: 0.55, blue: 0.6)
            px(ch.l, ch.row, blush); px(ch.r, ch.row, blush)
        }

        // Extras
        switch mood {
        case .stressed, .worried:
            let drop = Color(red: 0.5, green: 0.8, blue: 1.0)
            let fall = Int(t * 3) % 3
            px(13, 1 + fall, drop); px(13, 2 + fall, drop)
        case .sleeping:
            for i in 0..<2 {
                let ph = (t * 0.6 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                let x = (CGFloat(ox + 12) + CGFloat(ph) * 3) * p
                let y = (CGFloat(oy) - CGFloat(ph) * 3) * p
                gc.draw(Text("z").font(.system(size: max(6, p * 4), weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(1 - ph)),
                        at: CGPoint(x: x, y: y))
            }
        case .working:
            // Puntos suspensivos "pensando", arriba a la derecha
            let active = Int(t * 3) % 3
            for i in 0..<3 {
                ap(Double(12 + i * 2), 1, .white.opacity(i == active ? 1 : 0.35))
            }
        case .love:
            for i in 0..<2 {
                let ph = (t * 0.7 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                let x = (CGFloat(i == 0 ? ox + 1 : ox + 12) + CGFloat(sin((ph + Double(i)) * 6)) * 0.6) * p
                let y = (CGFloat(oy + 2) - CGFloat(ph) * 4) * p
                gc.draw(Text("♥").font(.system(size: max(6, p * 4), weight: .bold))
                            .foregroundColor(Color(red: 1, green: 0.4, blue: 0.55).opacity(1 - ph)),
                        at: CGPoint(x: x, y: y))
            }
        case .celebrating:
            let colors: [Color] = [.pink, .yellow, .mint, .cyan, .orange, .purple]
            let w = Double(Self.cols + 4), h = Double(Self.rows + 4)
            for i in 0..<10 {
                let n = Self.noise(i * 31 + 7)
                let fallSpeed = 0.5 + Double(n % 5) / 10
                let ph = (t * fallSpeed + Double(n) / 1000).truncatingRemainder(dividingBy: 1)
                let x = (Double(n % 18) + sin(t * 2 + Double(i)) * 0.8).truncatingRemainder(dividingBy: w)
                ap(x.rounded(), (ph * h).rounded(), colors[i % colors.count])
            }
        case .frustrated:
            // Humo saliendo de la cabeza
            let puff = Color(white: 0.92)
            for i in 0..<2 {
                let ph = (t * 1.4 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                let c = Double(ox + (i == 0 ? 2 : 11)) + (ph > 0.5 ? (i == 0 ? -1 : 1) : 0)
                ap(c, (Double(oy) - 0.5 - ph * 3).rounded(), puff.opacity(1 - ph * 0.7))
            }
        default:
            break
        }
    }
}

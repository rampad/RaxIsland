// Genera el icono de RaxIsland (1024×1024 PNG): la mascota bajo un notch, sobre un fondo oscuro.
// Uso: swift scripts/make_icon.swift salida.png
import AppKit

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
// Coordenadas con origen arriba a la izquierda
ctx.translateBy(x: 0, y: S); ctx.scaleBy(x: 1, y: -1)

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }

// Fondo: squircle con degradado (rejilla de iconos de macOS: 824 px con margen de 100)
let card = CGRect(x: 100, y: 100, width: 824, height: 824)
let cardPath = CGPath(roundedRect: card, cornerWidth: 186, cornerHeight: 186, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: rgb(0, 0, 0, 0.45))
ctx.addPath(cardPath); ctx.setFillColor(rgb(0.1, 0.1, 0.13)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(cardPath); ctx.clip()
let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                      colors: [rgb(0.20, 0.19, 0.27), rgb(0.07, 0.07, 0.09)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
// Resplandor verde suave detrás de la mascota
let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                      colors: [rgb(0.35, 0.9, 0.65, 0.22), rgb(0.35, 0.9, 0.65, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 600), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: 600), endRadius: 380, options: [])

// Notch negro pegado arriba
let nw: CGFloat = 400, nh: CGFloat = 120, nr: CGFloat = 52
let notch = CGMutablePath()
let nx = 512 - nw / 2
notch.move(to: CGPoint(x: nx, y: 100))
notch.addLine(to: CGPoint(x: nx + nw, y: 100))
notch.addLine(to: CGPoint(x: nx + nw, y: 100 + nh - nr))
notch.addQuadCurve(to: CGPoint(x: nx + nw - nr, y: 100 + nh), control: CGPoint(x: nx + nw, y: 100 + nh))
notch.addLine(to: CGPoint(x: nx + nr, y: 100 + nh))
notch.addQuadCurve(to: CGPoint(x: nx, y: 100 + nh - nr), control: CGPoint(x: nx, y: 100 + nh))
notch.closeSubpath()
ctx.addPath(notch); ctx.setFillColor(rgb(0, 0, 0)); ctx.fillPath()
// Latido verde en el notch
ctx.setFillColor(rgb(0.35, 0.9, 0.65, 0.3)); ctx.fillEllipse(in: CGRect(x: nx + nw - 92, y: 136, width: 48, height: 48))
ctx.setFillColor(rgb(0.35, 0.9, 0.65)); ctx.fillEllipse(in: CGRect(x: nx + nw - 80, y: 148, width: 24, height: 24))
ctx.restoreGState()

// Mascota (mismo sprite que la app), cara contenta
let sprite = [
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
]
let p: CGFloat = 40
let ox = 512 - 7 * p, oy: CGFloat = 400
func px(_ c: Int, _ r: Int, _ col: CGColor) {
    ctx.setFillColor(col)
    ctx.fill(CGRect(x: ox + CGFloat(c) * p, y: oy + CGFloat(r) * p, width: p + 0.5, height: p + 0.5))
}
// Sombra en el suelo
ctx.setFillColor(rgb(0, 0, 0, 0.35))
ctx.fillEllipse(in: CGRect(x: 512 - 230, y: oy + 10 * p + 14, width: 460, height: 44))

let bodyC = rgb(0.97, 0.91, 0.82), ink = rgb(0.1, 0.1, 0.12), blush = rgb(1, 0.55, 0.6)
for (r, line) in sprite.enumerated() { for (c, ch) in line.enumerated() where ch == "b" { px(c, r, bodyC) } }
// Brillo superior
for c in 3...5 { px(c, 3, rgb(1, 1, 1, 0.35)) }
for e in [3, 10] { px(e - 1, 5, ink); px(e, 4, ink); px(e + 1, 5, ink) }      // ojos ^ ^
px(5, 7, ink); px(6, 8, ink); px(7, 8, ink); px(8, 7, ink)                   // sonrisa
px(1, 6, blush); px(12, 6, blush)                                            // mejillas

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Icono: \(out)")

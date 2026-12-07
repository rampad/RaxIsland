import SwiftUI

/// Forma del notch: esquinas superiores que se curvan hacia fuera (se funden con la barra de menús)
/// y esquinas inferiores redondeadas.
struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { topRadius = newValue.first; bottomRadius = newValue.second }
    }

    func path(in r: CGRect) -> Path {
        let t = topRadius, b = bottomRadius
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX + t, y: r.minY + t), control: CGPoint(x: r.minX + t, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + t, y: r.maxY - b))
        p.addQuadCurve(to: CGPoint(x: r.minX + t + b, y: r.maxY), control: CGPoint(x: r.minX + t, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - t - b, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX - t, y: r.maxY - b), control: CGPoint(x: r.maxX - t, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - t, y: r.minY + t))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.maxX - t, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// true cuando nadie puede ver la isla (pantalla apagada o sesión bloqueada): se congelan las animaciones.
struct RaxIslandPausedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var raxIslandPaused: Bool {
        get { self[RaxIslandPausedKey.self] }
        set { self[RaxIslandPausedKey.self] = newValue }
    }
}

struct NotchView: View {
    @ObservedObject var model: IslandModel
    var onSettings: () -> Void
    @AppStorage(Pref.showGlow) private var showGlow = true

    private let topR: CGFloat = 8

    var body: some View {
        let size = model.currentSize
        let bottomR: CGFloat = model.mode == .collapsed ? 10 : 22

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                NotchShape(topRadius: topR, bottomRadius: bottomR)
                    .fill(Color.black)
                    .shadow(color: glowColor, radius: glowRadius, y: 2)

                content
                    .padding(.horizontal, topR)
                    .frame(width: size.width + topR * 2, height: size.height, alignment: .top)
                    .clipped()
            }
            .frame(width: size.width + topR * 2, height: size.height)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .environment(\.raxIslandPaused, model.paused)
    }

    // El halo aparece cuando el sistema va forzado ("respira" más rápido cuanto peor)
    private var glowColor: Color {
        showGlow && model.strain >= 0.5 ? model.healthColor.opacity(0.75) : .clear
    }
    private var glowRadius: CGFloat { showGlow && model.strain >= 0.5 ? 6 + 8 * model.strain : 0 }

    @ViewBuilder private var content: some View {
        switch model.mode {
        case .collapsed:
            topRow
        case .peek:
            VStack(spacing: 0) {
                topRow
                if let e = model.peekEvent {
                    PeekRow(event: e, pending: model.peekPending).id(e.id).transition(.opacity)
                }
            }
        case .expanded:
            VStack(spacing: 0) {
                Color.clear.frame(height: model.notchHeight)
                ExpandedPanel(model: model, onSettings: onSettings).transition(.opacity)
            }
        }
    }

    /// Fila a la altura del notch: mascota a la izquierda, latido a la derecha.
    private var topRow: some View {
        HStack(spacing: 0) {
            PetView(mood: model.mood, pixel: 1.6)
                .frame(width: model.earWidth, height: model.notchHeight)
            Spacer(minLength: model.notchWidth)
            Heartbeat(color: model.healthColor, cpu: model.snapshot.cpu)
                .frame(width: model.earWidth, height: model.notchHeight)
        }
        .frame(height: model.notchHeight)
    }
}

/// Punto que late: color = salud del sistema, velocidad = uso de CPU.
struct Heartbeat: View {
    let color: Color
    let cpu: Double
    @Environment(\.raxIslandPaused) private var paused

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: paused)) { ctx in
            let period = 1.6 - 1.2 * min(1, cpu)
            let ph = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            let beat = pow(max(0, sin(ph * .pi * 2)), 3)
            ZStack {
                Circle().fill(color.opacity(0.25)).frame(width: 7 + 7 * beat, height: 7 + 7 * beat)
                Circle().fill(color).frame(width: 7, height: 7)
            }
        }
    }
}

struct PeekRow: View {
    let event: DevEvent
    var pending = 0

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: event.kind.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(event.kind.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).font(.system(size: 13, weight: .semibold, design: .rounded)).lineLimit(1)
                if !event.body.isEmpty {
                    Text(event.body).font(.system(size: 11, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if pending > 0 {
                Text("+\(pending)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Color.white.opacity(0.15), in: Capsule())
                    .help("Avisos en cola")
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .frame(height: 54)
    }
}

struct ExpandedPanel: View {
    @ObservedObject var model: IslandModel
    var onSettings: () -> Void
    @AppStorage(Pref.petName) private var petName = "Isla"

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            // Mascota
            VStack(spacing: 6) {
                PetView(mood: model.mood, pixel: 4.5)
                    .contentShape(Rectangle())
                    .onTapGesture { model.pet() }
                    .help("Hazle un mimo")
                Text(petName).font(.system(size: 12, weight: .semibold, design: .rounded)).lineLimit(1)
                Text(model.mood.label)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 100)

            // Sistema
            VStack(alignment: .leading, spacing: 7) {
                MeterRow(label: "CPU", value: model.snapshot.cpu)
                MeterRow(label: "Mem", value: model.snapshot.memory)
                    .help("Presión de memoria (como memory_pressure). La caché no cuenta.")
                if let b = model.snapshot.battery {
                    MeterRow(label: model.snapshot.charging ? "Bat ⚡" : "Bat", value: b, invert: true)
                }
                HStack {
                    Text("Temp").frame(width: 38, alignment: .leading).foregroundStyle(.secondary)
                    Text(model.thermalLabel).foregroundStyle(model.snapshot.thermal.rawValue >= 2 ? .orange : .white)
                }
                .font(.system(size: 11, design: .rounded))
            }
            .frame(width: 160)

            // Avisos
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Avisos").font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                    Spacer()
                    if !model.events.isEmpty {
                        Button("Limpiar") { model.clearEvents() }
                            .buttonStyle(.plain).font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                    Button(action: onSettings) { Image(systemName: "gearshape.fill") }
                        .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
                        .help("Ajustes")
                }
                ForEach(model.tasks) { task in
                    HStack(spacing: 6) {
                        Image(systemName: "hourglass").foregroundStyle(.yellow).font(.system(size: 10))
                        Text(task.title).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(task.since, style: .timer).foregroundStyle(.tertiary).monospacedDigit().fixedSize()
                    }
                    .font(.system(size: 11, design: .rounded))
                }
                if model.events.isEmpty && model.tasks.isEmpty {
                    Text("Sin avisos.\nPrueba: raxisland run -- make")
                        .font(.system(size: 10, design: .monospaced)).foregroundStyle(.tertiary)
                } else if !model.events.isEmpty {
                    ForEach(model.events.prefix(max(1, 4 - model.tasks.count))) { e in
                        HStack(spacing: 6) {
                            Image(systemName: e.kind.icon).foregroundStyle(e.kind.color).font(.system(size: 10))
                            Text(e.title).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(e.date, style: .relative).foregroundStyle(.tertiary).lineLimit(1).fixedSize()
                        }
                        .font(.system(size: 11, design: .rounded))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }
}

struct MeterRow: View {
    let label: String
    let value: Double
    var invert = false   // para la batería: poco = malo

    var body: some View {
        let v = min(1, max(0, value))
        let bad = invert ? 1 - v : v
        let color: Color = bad < 0.5 ? Color(red: 0.35, green: 0.9, blue: 0.65) : bad < 0.8 ? .orange : .red
        HStack(spacing: 6) {
            Text(label).frame(width: 38, alignment: .leading).foregroundStyle(.secondary)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule().fill(color).frame(width: max(4, g.size.width * v))
                }
            }
            .frame(height: 6)
            Text("\(Int(v * 100))%").frame(width: 32, alignment: .trailing).monospacedDigit()
        }
        .font(.system(size: 11, design: .rounded))
        .animation(.easeOut(duration: 0.5), value: v)
    }
}

extension DevEvent.Kind {
    var icon: String {
        switch self {
        case .success: return "checkmark.circle.fill"
        case .error: return "xmark.octagon.fill"
        case .info: return "info.circle.fill"
        }
    }
    var color: Color {
        switch self {
        case .success: return Color(red: 0.35, green: 0.9, blue: 0.5)
        case .error: return Color(red: 1, green: 0.35, blue: 0.35)
        case .info: return Color(red: 0.45, green: 0.7, blue: 1)
        }
    }
}

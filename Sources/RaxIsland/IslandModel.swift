import AppKit
import SwiftUI

enum PetMood: String, CaseIterable {
    case sleeping, sleepy, idle, focused, working, curious, happy, love, celebrating
    case sad, frustrated, stressed, worried

    var label: String {
        switch self {
        case .sleeping: return "Durmiendo"
        case .sleepy: return "Con sueño"
        case .idle: return "Tranquilo"
        case .focused: return "Concentrado"
        case .working: return "Trabajando…"
        case .curious: return "¡Hola!"
        case .happy: return "¡Contento!"
        case .love: return "Mimado"
        case .celebrating: return "¡De fiesta!"
        case .sad: return "Triste"
        case .frustrated: return "Frustrado"
        case .stressed: return "Agobiado"
        case .worried: return "Preocupado"
        }
    }
}

/// Algo que está en marcha (un `raxisland run`, un turno de Claude…).
struct ActiveTask: Identifiable, Equatable {
    let id: String
    let title: String
    let since: Date
}

@MainActor
final class IslandModel: ObservableObject {
    enum Mode { case collapsed, peek, expanded }

    // Geometría del notch (puntos)
    @Published var notchWidth: CGFloat = 185
    @Published var notchHeight: CGFloat = 32
    let earWidth: CGFloat = 38

    @Published private(set) var mode: Mode = .collapsed
    @Published private(set) var snapshot = SystemMonitor.Snapshot()
    @Published private(set) var events: [DevEvent] = []
    @Published private(set) var peekEvent: DevEvent?
    /// Avisos esperando turno detrás del que se está mostrando
    @Published private(set) var peekPending = 0
    @Published private(set) var mood: PetMood = .idle
    @Published private(set) var tasks: [ActiveTask] = []

    /// Pantalla apagada o sesión bloqueada
    @Published var paused = false

    var hovering = false {
        didSet {
            guard hovering != oldValue else { return }
            // Saluda al pasar el ratón (y se despierta), pero solo un momento
            if hovering && reaction == nil { react(.curious, for: 1.6) }
            updateMode()
        }
    }

    private var reaction: (mood: PetMood, until: Date)?
    private var reactionTask: Task<Void, Never>?
    private var peekTask: Task<Void, Never>?
    private var peekQueue: [DevEvent] = []
    private var peekShownAt = Date()
    private var cpuHighSince: Date?
    private var cpuAlerted = false
    private var batteryAlerted = false
    /// Racha de resultados de tareas (+n éxitos seguidos, -n fallos seguidos)
    private var streak = 0
    private var lastResult = Date.distantPast

    // MARK: Tamaños por modo

    var collapsedSize: CGSize { CGSize(width: notchWidth + earWidth * 2, height: notchHeight) }
    var peekSize: CGSize { CGSize(width: max(collapsedSize.width, 400), height: notchHeight + 58) }
    var expandedSize: CGSize { CGSize(width: 540, height: notchHeight + 148) }

    var currentSize: CGSize {
        switch mode {
        case .collapsed: return collapsedSize
        case .peek: return peekSize
        case .expanded: return expandedSize
        }
    }

    // MARK: Salud del sistema

    /// 0 = todo bien, 1 = al límite
    var strain: Double {
        var s = snapshot.cpu
        s = max(s, (snapshot.memory - 0.6) / 0.4)
        switch snapshot.thermal {
        case .fair: s = max(s, 0.55)
        case .serious: s = max(s, 0.85)
        case .critical: s = 1
        default: break
        }
        return min(1, max(0, s))
    }

    var healthColor: Color {
        let s = strain
        if s < 0.5 { return Color(red: 0.35, green: 0.9, blue: 0.65) }
        if s < 0.8 { return Color(red: 1.0, green: 0.72, blue: 0.25) }
        return Color(red: 1.0, green: 0.32, blue: 0.3)
    }

    var thermalLabel: String {
        switch snapshot.thermal {
        case .nominal: return "Normal"
        case .fair: return "Templado"
        case .serious: return "Caliente"
        case .critical: return "Crítico"
        @unknown default: return "?"
        }
    }

    // MARK: Entradas

    func update(_ new: SystemMonitor.Snapshot) {
        let old = snapshot
        snapshot = new
        let alerts = Pref.d.bool(forKey: Pref.systemAlerts)

        // Se enchufó el cargador: ¡comida!
        if !old.onAC && new.onAC { react(.love, for: 3) }

        // Batería baja
        if let b = new.battery, !new.onAC, b <= 0.15 {
            if !batteryAlerted && alerts {
                batteryAlerted = true
                receive(DevEvent(kind: .info, title: "Batería baja", body: "Queda un \(Int(b * 100))%. ¡Dame de comer!"), reactTo: .worried)
            }
        } else { batteryAlerted = false }

        // Se calentó
        if old.thermal.rawValue < ProcessInfo.ThermalState.serious.rawValue,
           new.thermal.rawValue >= ProcessInfo.ThermalState.serious.rawValue, alerts {
            receive(DevEvent(kind: .error, title: "El Mac está caliente", body: "Estado térmico: \(thermalLabel)"), reactTo: .stressed)
        }

        // CPU alta sostenida
        if new.cpu > 0.85 {
            if cpuHighSince == nil { cpuHighSince = Date() }
            if !cpuAlerted, alerts, let since = cpuHighSince, Date().timeIntervalSince(since) > 12 {
                cpuAlerted = true
                receive(DevEvent(kind: .info, title: "CPU al \(Int(new.cpu * 100))%", body: "Algo está trabajando muy duro"), reactTo: .stressed)
            }
        } else if new.cpu < 0.6 {
            cpuHighSince = nil
            cpuAlerted = false
        }

        // Tareas huérfanas (p. ej. se cerró la terminal y nunca llegó el "fin")
        let stale = Date().addingTimeInterval(-2 * 3600)
        if tasks.contains(where: { $0.since < stale }) { tasks.removeAll { $0.since < stale } }

        recomputeMood()
    }

    /// `forced` = reacción fija (avisos del sistema); si es nil, la reacción depende del tipo y de la racha.
    func receive(_ event: DevEvent, reactTo forced: PetMood? = nil) {
        if Pref.d.bool(forKey: Pref.playSound) && !event.quiet {
            let name: String
            switch event.kind {
            case .success: name = "Glass"
            case .error: name = "Basso"
            case .info: name = "Pop"
            }
            NSSound(named: NSSound.Name(name))?.play()
        }
        events.insert(event, at: 0)
        if events.count > 20 { events.removeLast(events.count - 20) }

        if let forced {
            react(forced, for: 5)
        } else {
            // Las rachas caducan si pasa media hora sin resultados
            if Date().timeIntervalSince(lastResult) > 1800 { streak = 0 }
            switch event.kind {
            case .success:
                streak = max(1, streak + 1)
                lastResult = Date()
                react(streak >= 3 ? .celebrating : .happy, for: streak >= 3 ? 6 : 5)
            case .error:
                streak = min(-1, streak - 1)
                lastResult = Date()
                react(streak <= -3 ? .frustrated : .sad, for: 6)
            case .info:
                react(.curious, for: 4)
            }
        }

        if !event.quiet { enqueuePeek(event) }
    }

    func clearEvents() { events.removeAll() }

    /// Clic sobre la mascota
    func pet() { react(.love, for: 3) }

    func taskStarted(id: String, title: String) {
        tasks.removeAll { $0.id == id }
        tasks.append(ActiveTask(id: id, title: title, since: Date()))
        recomputeMood()
    }

    func taskEnded(id: String) {
        tasks.removeAll { $0.id == id }
        recomputeMood()
    }

    // MARK: Cola de avisos

    private func enqueuePeek(_ event: DevEvent) {
        guard peekEvent != nil else { showPeek(event); return }
        peekQueue.append(event)
        peekPending = peekQueue.count
        // Hay cola: el aviso actual se queda como mucho 2 s más
        let remaining = peekDuration(full: true) - Date().timeIntervalSince(peekShownAt)
        schedulePeekEnd(after: max(0.8, min(remaining, 2)))
    }

    private func showPeek(_ event: DevEvent) {
        peekEvent = event
        peekShownAt = Date()
        updateMode()
        schedulePeekEnd(after: peekDuration(full: peekQueue.isEmpty))
    }

    private func peekDuration(full: Bool) -> TimeInterval {
        let base = max(1, Pref.d.double(forKey: Pref.peekSeconds))
        return full ? base : min(base, 2.5)
    }

    private func schedulePeekEnd(after secs: TimeInterval) {
        peekTask?.cancel()
        peekTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(secs * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            if self.peekQueue.isEmpty {
                self.peekEvent = nil
                self.updateMode()
            } else {
                let next = self.peekQueue.removeFirst()
                self.peekPending = self.peekQueue.count
                self.showPeek(next)
            }
        }
    }

    // MARK: Ánimo

    private func react(_ m: PetMood, for secs: TimeInterval) {
        reaction = (m, Date().addingTimeInterval(secs))
        recomputeMood()
        reactionTask?.cancel()
        reactionTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((secs + 0.05) * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.reaction = nil
            self.recomputeMood()
        }
    }

    private func recomputeMood() {
        let s = snapshot
        let hour = Calendar.current.component(.hour, from: Date())
        let lateNight = hour >= 23 || hour < 6
        let new: PetMood
        if let r = reaction, r.until > Date() {
            new = r.mood
        } else if strain >= 0.8 {
            new = .stressed
        } else if let b = s.battery, b <= 0.15, !s.onAC {
            new = .worried
        } else if !tasks.isEmpty {
            new = .working
        } else if s.idleSeconds > Pref.d.double(forKey: Pref.sleepAfter) {
            new = .sleeping
        } else if s.typing {
            new = .focused
        } else if lateNight {
            new = .sleepy
        } else {
            new = .idle
        }
        if new != mood { mood = new }
    }

    private func updateMode() {
        let new: Mode = hovering ? .expanded : (peekEvent != nil ? .peek : .collapsed)
        if new != mode {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) { mode = new }
        }
        recomputeMood()
    }
}

import SwiftUI
import ServiceManagement

/// Claves de preferencias (UserDefaults).
enum Pref {
    static let petName = "petName"
    static let petColor = "petColor"
    static let petSpecies = "petSpecies"
    static let sleepAfter = "sleepAfter"
    static let peekSeconds = "peekSeconds"
    static let playSound = "playSound"
    static let systemAlerts = "systemAlerts"
    static let showGlow = "showGlow"
    static let hoverDelay = "hoverDelay"
    static let minSeconds = "minSeconds"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            petName: "Isla",
            petColor: PetPalette.crema.rawValue,
            petSpecies: PetSpecies.gato.rawValue,
            sleepAfter: 90.0,
            peekSeconds: 5.0,
            playSound: false,
            systemAlerts: true,
            showGlow: true,
            hoverDelay: 0.0,
            minSeconds: 15.0,
        ])
    }

    static var d: UserDefaults { .standard }
}

enum PetPalette: String, CaseIterable, Identifiable {
    case crema, menta, rosa, cielo, limon, lila
    var id: String { rawValue }

    var color: Color {
        switch self {
        case .crema: return Color(red: 0.97, green: 0.91, blue: 0.82)
        case .menta: return Color(red: 0.66, green: 0.94, blue: 0.80)
        case .rosa: return Color(red: 1.00, green: 0.76, blue: 0.82)
        case .cielo: return Color(red: 0.70, green: 0.85, blue: 1.00)
        case .limon: return Color(red: 0.98, green: 0.93, blue: 0.55)
        case .lila: return Color(red: 0.82, green: 0.74, blue: 1.00)
        }
    }

    var label: String {
        switch self {
        case .crema: return "Crema"
        case .menta: return "Menta"
        case .rosa: return "Rosa"
        case .cielo: return "Cielo"
        case .limon: return "Limón"
        case .lila: return "Lila"
        }
    }

    static var current: PetPalette {
        PetPalette(rawValue: Pref.d.string(forKey: Pref.petColor) ?? "") ?? .crema
    }
}

/// Estado local de la ventana (sin @State: las Command Line Tools no traen el plugin de macros de SwiftUI).
final class SettingsUI: ObservableObject {
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var loginError: String?
    @Published var previewMood: PetMood = .happy
    @Published var copied = false
}

struct SettingsView: View {
    @ObservedObject var model: IslandModel

    @AppStorage(Pref.petName) private var petName = "Isla"
    @AppStorage(Pref.petColor) private var petColor = PetPalette.crema.rawValue
    @AppStorage(Pref.petSpecies) private var petSpecies = PetSpecies.gato.rawValue
    @AppStorage(Pref.sleepAfter) private var sleepAfter = 90.0
    @AppStorage(Pref.peekSeconds) private var peekSeconds = 5.0
    @AppStorage(Pref.playSound) private var playSound = false
    @AppStorage(Pref.systemAlerts) private var systemAlerts = true
    @AppStorage(Pref.showGlow) private var showGlow = true
    @AppStorage(Pref.hoverDelay) private var hoverDelay = 0.0
    @AppStorage(Pref.minSeconds) private var minSeconds = 15.0

    @StateObject private var ui = SettingsUI()

    /// Línea para ~/.zshrc, apuntando al raxisland.zsh que viaja dentro de esta copia de la app.
    private let hookLine: String = {
        let path = Bundle.main.path(forResource: "raxisland", ofType: "zsh") ?? "<ruta de RaxIsland.app>/Contents/Resources/raxisland.zsh"
        let home = NSHomeDirectory()
        let short = path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
        return "source \(short.replacingOccurrences(of: " ", with: "\\ "))"
    }()

    var body: some View {
        Form {
            Section("Mascota") {
                HStack(spacing: 10) {
                    ForEach(PetSpecies.allCases) { s in
                        VStack(spacing: 4) {
                            PetView(mood: petSpecies == s.rawValue ? .happy : .idle, pixel: 2.6, species: s)
                                .padding(6)
                                .background(Color.black, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.accentColor, lineWidth: petSpecies == s.rawValue ? 2.5 : 0))
                            Text(s.label).font(.caption)
                                .foregroundStyle(petSpecies == s.rawValue ? .primary : .secondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { petSpecies = s.rawValue }
                    }
                }
                .frame(maxWidth: .infinity)
                HStack(alignment: .center, spacing: 16) {
                    PetView(mood: ui.previewMood, pixel: 5)
                        .padding(8)
                        .background(Color.black, in: RoundedRectangle(cornerRadius: 12))
                        .onTapGesture { cycleMood() }
                        .help("Haz clic para ver otros estados")
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Nombre", text: $petName)
                        HStack(spacing: 8) {
                            ForEach(PetPalette.allCases) { p in
                                Circle()
                                    .fill(p.color)
                                    .frame(width: 22, height: 22)
                                    .overlay(Circle().stroke(Color.accentColor, lineWidth: petColor == p.rawValue ? 3 : 0).padding(-3))
                                    .onTapGesture { petColor = p.rawValue }
                                    .help(p.label)
                            }
                        }
                        Text(ui.previewMood.label).font(.caption).foregroundStyle(.secondary)
                    }
                }
                LabeledContent("Se duerme tras") {
                    HStack {
                        Slider(value: $sleepAfter, in: 30...600, step: 30)
                        Text(DevEvent.format(sleepAfter)).monospacedDigit().frame(width: 56, alignment: .trailing)
                    }
                }
            }

            Section("Avisos") {
                LabeledContent("Avisar si un comando tarda más de") {
                    Stepper(DevEvent.format(minSeconds), value: $minSeconds, in: 5...600, step: 5)
                }
                .help("Para la terminal y para Claude Code. La variable RAXISLAND_MIN_SECONDS, si la defines, manda sobre esto.")
                LabeledContent("Duración del aviso") {
                    Stepper("\(Int(peekSeconds)) s", value: $peekSeconds, in: 2...20)
                }
                Toggle("Sonido al recibir un aviso", isOn: $playSound)
                Toggle("Avisos del sistema (CPU alta, calor, batería baja)", isOn: $systemAlerts)
                HStack {
                    Button("Probar éxito") { model.receive(DevEvent(kind: .success, title: "Prueba", body: "Todo salió bien")) }
                    Button("Probar error") { model.receive(DevEvent(kind: .error, title: "Prueba", body: "Algo falló")) }
                }
            }

            Section("RaxIsland") {
                Toggle("Halo cuando el sistema va forzado", isOn: $showGlow)
                LabeledContent("Retraso al abrir con el ratón") {
                    HStack {
                        Slider(value: $hoverDelay, in: 0...1, step: 0.1)
                        Text(String(format: "%.1f s", hoverDelay)).monospacedDigit().frame(width: 40, alignment: .trailing)
                    }
                }
                Toggle("Abrir al iniciar sesión", isOn: $ui.launchAtLogin)
                    .onChange(of: ui.launchAtLogin) { _, on in setLaunchAtLogin(on) }
                if let err = ui.loginError {
                    Text(err).font(.caption).foregroundStyle(.red)
                }
            }

            Section {
                HStack {
                    Text(hookLine).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    Spacer()
                    Button(ui.copied ? "¡Copiado!" : "Copiar") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(hookLine, forType: .string)
                        ui.copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [ui] in ui.copied = false }
                    }
                }
            } header: {
                Text("Terminal")
            } footer: {
                Text("Añade esa línea a ~/.zshrc para recibir un aviso cuando un comando tarde más de \(DevEvent.format(minSeconds)). Si estás mirando la terminal, el aviso se guarda sin interrumpirte. También puedes usar `raxisland run -- <comando>`.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Salir de RaxIsland", role: .destructive) { NSApp.terminate(nil) }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func cycleMood() {
        let all = PetMood.allCases
        let i = all.firstIndex(of: ui.previewMood) ?? 0
        ui.previewMood = all[(i + 1) % all.count]
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            ui.loginError = nil
        } catch {
            ui.loginError = "No se pudo cambiar: \(error.localizedDescription)"
            ui.launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

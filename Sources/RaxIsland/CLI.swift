import AppKit

enum CLI {
    static let bundleID = "com.raxorin.raxisland"

    static func run(_ args: [String]) -> Int32 {
        let rest = Array(args.dropFirst())
        switch args.first {
        case "notify": return notify(rest)
        case "run": return runCommand(rest)
        case "shell-done": return shellDone(rest)
        case "claude-hook": return claudeHook()
        case "config":
            let env = ProcessInfo.processInfo.environment["RAXISLAND_MIN_SECONDS"]
            print("Mínimo para avisar: \(DevEvent.format(minSeconds()))" + (env != nil ? " (de RAXISLAND_MIN_SECONDS)" : " (de los ajustes)"))
            print("RaxIsland abierta: \(raxIslandRunning ? "sí" : "no")")
            print("Terminal en primer plano: \(terminalFocused() ? "sí" : "no")")
            return 0
        default:
            print("""
            Uso:
              raxisland notify [--kind success|error|info] [--title T] [--body B] [--quiet-if-focused]
              raxisland run -- <comando> [args...]
              raxisland shell-done --cmd C --secs N --code N   (lo usa el hook de zsh)
              raxisland claude-hook                            (hooks de Claude Code; JSON por stdin)
              raxisland config                                 muestra los ajustes que usa el CLI
            """)
            return 0
        }
    }

    // MARK: Subcomandos

    static func notify(_ args: [String]) -> Int32 {
        let n = parseNotify(args)
        deliver(kind: n.kind, title: n.title, body: n.body, quiet: n.quietIfFocused && terminalFocused())
        return 0
    }

    /// Lo llama el hook de zsh tras cada comando largo. Aquí se decide si avisar.
    static func shellDone(_ args: [String]) -> Int32 {
        let o = parseOptions(args)
        guard let secs = Double(o["--secs"] ?? ""), let code = Int32(o["--code"] ?? "") else { return 2 }
        guard let msg = shellMessage(cmd: o["--cmd"] ?? "", secs: secs, code: code, minSeconds: minSeconds()) else { return 0 }
        deliver(kind: msg.kind, title: msg.title, body: msg.body, quiet: terminalFocused())
        return 0
    }

    /// Hook de Claude Code. Se engancha a UserPromptSubmit, Stop y Notification.
    /// - UserPromptSubmit: apunta la hora en que empezó el turno y pone a la mascota a trabajar.
    /// - Stop: la mascota deja de trabajar; avisa si el turno duró al menos el mínimo de los ajustes.
    /// - Notification: avisa cuando Claude pide permiso o te necesita.
    /// Si estás mirando la terminal, el aviso queda en el historial pero no salta.
    /// Nunca falla: un hook que devuelve error molestaría a Claude Code.
    static func claudeHook() -> Int32 {
        let data = FileHandle.standardInput.readDataToEndOfFile()
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return 0 }
        let event = json["hook_event_name"] as? String ?? ""
        let session = (json["session_id"] as? String ?? "default").filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let project = (json["cwd"] as? String).map { URL(fileURLWithPath: $0).lastPathComponent } ?? ""
        let label = "Claude" + (project.isEmpty ? "" : " · \(project)")
        let stamp = FileManager.default.temporaryDirectory.appendingPathComponent("raxisland-claude-\(session)")

        switch event {
        case "UserPromptSubmit":
            try? String(Date().timeIntervalSince1970).write(to: stamp, atomically: true, encoding: .utf8)
            DevEvent.postTask(id: "claude-\(session)", started: true, title: label)
        case "Stop":
            DevEvent.postTask(id: "claude-\(session)", started: false)
            guard let s = try? String(contentsOf: stamp, encoding: .utf8), let start = Double(s) else { return 0 }
            try? FileManager.default.removeItem(at: stamp)
            let secs = Date().timeIntervalSince1970 - start
            guard secs >= minSeconds() else { return 0 }
            deliver(kind: "success", title: "Claude terminó" + (project.isEmpty ? "" : " · \(project)"),
                    body: "Tras \(DevEvent.format(secs))", quiet: terminalFocused())
        case "Notification":
            // "idle_prompt" llega ~1 min después de Stop: sería un aviso repetido.
            if json["notification_type"] as? String == "idle_prompt" { return 0 }
            let msg = json["message"] as? String ?? "Claude te necesita"
            deliver(kind: "info", title: label, body: msg, quiet: terminalFocused())
        default:
            break
        }
        return 0
    }

    static func runCommand(_ args: [String]) -> Int32 {
        var cmd = args
        if cmd.first == "--" { cmd.removeFirst() }
        guard !cmd.isEmpty else {
            FileHandle.standardError.write("raxisland run: falta el comando\n".data(using: .utf8)!)
            return 2
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = cmd
        let start = Date()
        let name = cmd.joined(separator: " ")
        let taskID = "run-\(ProcessInfo.processInfo.processIdentifier)"
        DevEvent.postTask(id: taskID, started: true, title: name)
        defer { DevEvent.postTask(id: taskID, started: false) }
        do { try p.run() } catch {
            deliver(kind: "error", title: "No se pudo ejecutar \(cmd[0])", body: error.localizedDescription)
            return 127
        }
        p.waitUntilExit()
        let secs = Date().timeIntervalSince(start)
        let code = p.terminationStatus
        // `raxisland run` es una petición explícita: siempre avisa, sin mínimo de tiempo.
        let msg = shellMessage(cmd: name, secs: secs, code: code, minSeconds: 0)!
        deliver(kind: msg.kind, title: msg.title, body: msg.body)
        return code
    }

    // MARK: Lógica pura (cubierta por los tests)

    struct NotifyArgs: Equatable {
        var kind = "info", title = "", body = ""
        var quietIfFocused = false
    }

    static func parseNotify(_ args: [String]) -> NotifyArgs {
        var n = NotifyArgs()
        var loose: [String] = []
        var i = 0
        while i < args.count {
            let a = args[i]
            let next = i + 1 < args.count ? args[i + 1] : ""
            switch a {
            case "--kind", "-k": n.kind = next; i += 2
            case "--title", "-t": n.title = next; i += 2
            case "--body", "-b": n.body = next; i += 2
            case "--quiet-if-focused": n.quietIfFocused = true; i += 1
            default: loose.append(a); i += 1
            }
        }
        if n.title.isEmpty { n.title = loose.joined(separator: " ") }
        if n.title.isEmpty { n.title = "Aviso" }
        return n
    }

    /// `--clave valor` → diccionario
    static func parseOptions(_ args: [String]) -> [String: String] {
        var o: [String: String] = [:]
        var i = 0
        while i < args.count {
            if args[i].hasPrefix("--"), i + 1 < args.count { o[args[i]] = args[i + 1]; i += 2 } else { i += 1 }
        }
        return o
    }

    struct Message: Equatable { let kind, title, body: String }

    /// Qué decir cuando termina un comando. nil = no avisar.
    static func shellMessage(cmd: String, secs: Double, code: Int32, minSeconds: Double) -> Message? {
        guard secs >= minSeconds else { return nil }
        if code == 130 { return nil } // Ctrl-C: lo has parado tú, no es un fallo
        let t = DevEvent.format(secs)
        return code == 0
            ? Message(kind: "success", title: cmd, body: "Terminó bien en \(t)")
            : Message(kind: "error", title: cmd, body: "Falló (código \(code)) tras \(t)")
    }

    // MARK: Entrega

    /// Mínimo de segundos para avisar: RAXISLAND_MIN_SECONDS si está definida, si no el de los ajustes.
    static func minSeconds() -> Double {
        if let env = ProcessInfo.processInfo.environment["RAXISLAND_MIN_SECONDS"], let v = Double(env) { return v }
        return (defaults.object(forKey: Pref.minSeconds) as? Double) ?? 15
    }

    /// Ajustes de la app. Desde dentro de RaxIsland.app son los "standard"; desde otra ruta
    /// (p. ej. una copia suelta del binario) hay que pedirlos por su dominio.
    static var defaults: UserDefaults {
        Bundle.main.bundleIdentifier == bundleID ? .standard : (UserDefaults(suiteName: bundleID) ?? .standard)
    }

    /// ¿Está en primer plano la app de terminal desde la que nos llamaron?
    /// macOS pone __CFBundleIdentifier en el entorno de los procesos lanzados desde una app.
    static func terminalFocused() -> Bool {
        guard let mine = ProcessInfo.processInfo.environment["__CFBundleIdentifier"],
              let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return false }
        return mine == front
    }

    static var raxIslandRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    /// Envía el aviso a la isla; si RaxIsland no está abierta, usa una notificación normal de macOS
    /// (no la abrimos nosotros: si la cerraste, sería por algo).
    static func deliver(kind: String, title: String, body: String, quiet: Bool = false) {
        if raxIslandRunning {
            DevEvent.post(kind: kind, title: title, body: body, quiet: quiet)
        } else if !quiet {
            let icon = kind == "success" ? "✅ " : kind == "error" ? "❌ " : ""
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            // Texto por argv: nada de interpolar en el script (comillas, inyección…)
            p.arguments = ["-e", "on run argv", "-e", "display notification (item 2 of argv) with title (item 1 of argv)",
                           "-e", "end run", icon + title, body]
            try? p.run()
            p.waitUntilExit()
        }
    }
}

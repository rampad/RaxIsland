import AppKit

// El mismo binario hace dos cosas:
//   RaxIsland                      -> arranca la isla en el notch
//   RaxIsland notify [opciones]    -> envía un aviso a la isla que ya está corriendo
//   RaxIsland run -- <comando>     -> ejecuta un comando y avisa al terminar
//   RaxIsland claude-hook          -> hook de Claude Code (JSON por stdin)

let args = Array(CommandLine.arguments.dropFirst())

if let sub = args.first, sub == "notify" || sub == "run" || sub == "claude-hook" || sub == "shell-done" || sub == "config" || sub == "help" || sub == "--help" {
    exit(CLI.run(args))
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}

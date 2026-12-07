import Foundation
import Testing
@testable import RaxIsland

@Suite struct FormatTests {
    @Test func duraciones() {
        #expect(DevEvent.format(0) == "0s")
        #expect(DevEvent.format(59.4) == "59s")
        #expect(DevEvent.format(60) == "1m 0s")
        #expect(DevEvent.format(3725) == "1h 2m")
    }
}

@Suite struct CLITests {
    @Test func notifyConOpciones() {
        let n = CLI.parseNotify(["--kind", "error", "-t", "Build", "--body", "falló", "--quiet-if-focused"])
        #expect(n == CLI.NotifyArgs(kind: "error", title: "Build", body: "falló", quietIfFocused: true))
    }

    @Test func notifySueltoYVacio() {
        #expect(CLI.parseNotify(["hola", "mundo"]).title == "hola mundo")
        #expect(CLI.parseNotify([]).title == "Aviso")
        #expect(CLI.parseNotify(["--title"]).title == "Aviso") // opción sin valor
    }

    @Test func opciones() {
        let o = CLI.parseOptions(["--cmd", "make build", "--secs", "20", "--suelto"])
        #expect(o == ["--cmd": "make build", "--secs": "20"])
    }

    @Test func mensajeDeTerminal() {
        #expect(CLI.shellMessage(cmd: "make", secs: 5, code: 0, minSeconds: 15) == nil)
        #expect(CLI.shellMessage(cmd: "make", secs: 30, code: 130, minSeconds: 15) == nil) // Ctrl-C
        #expect(CLI.shellMessage(cmd: "make", secs: 30, code: 0, minSeconds: 15)
                == .init(kind: "success", title: "make", body: "Terminó bien en 30s"))
        #expect(CLI.shellMessage(cmd: "make", secs: 90, code: 2, minSeconds: 15)?.kind == "error")
    }
}

@Suite struct DevEventTests {
    @Test func desdeUserInfo() {
        let e = DevEvent(userInfo: ["kind": "success", "title": "T", "body": "B", "quiet": "1"])
        #expect(e?.kind == .success && e?.title == "T" && e?.quiet == true)
        #expect(DevEvent(userInfo: ["kind": "rarísimo"])?.kind == .info)
        #expect(DevEvent(userInfo: ["task": "x", "phase": "start"]) == nil) // las tareas no son avisos
        #expect(DevEvent(userInfo: nil) == nil)
    }
}

@MainActor @Suite(.serialized) struct MoodTests {
    init() {
        Pref.registerDefaults()
        UserDefaults.standard.set(false, forKey: Pref.playSound)
    }

    @Test func tresExitosSeguidosEsFiesta() {
        let m = IslandModel()
        m.receive(DevEvent(kind: .success, title: "1", body: ""))
        #expect(m.mood == .happy)
        m.receive(DevEvent(kind: .success, title: "2", body: ""))
        m.receive(DevEvent(kind: .success, title: "3", body: ""))
        #expect(m.mood == .celebrating)
    }

    @Test func tresFallosSeguidosEsFrustrado() {
        let m = IslandModel()
        m.receive(DevEvent(kind: .error, title: "1", body: ""))
        #expect(m.mood == .sad)
        m.receive(DevEvent(kind: .error, title: "2", body: ""))
        m.receive(DevEvent(kind: .error, title: "3", body: ""))
        #expect(m.mood == .frustrated)
    }

    @Test func unExitoCortaLaRachaDeFallos() {
        let m = IslandModel()
        for i in 0..<2 { m.receive(DevEvent(kind: .error, title: "\(i)", body: "")) }
        m.receive(DevEvent(kind: .success, title: "ok", body: ""))
        m.receive(DevEvent(kind: .error, title: "otra", body: ""))
        #expect(m.mood == .sad)
    }

    @Test func avisosSilenciososNoSaltan() {
        let m = IslandModel()
        var e = DevEvent(kind: .success, title: "q", body: "")
        e.quiet = true
        m.receive(e)
        #expect(m.peekEvent == nil)
        #expect(m.events.count == 1)
    }

    @Test func colaDeAvisos() {
        let m = IslandModel()
        for i in 0..<3 { m.receive(DevEvent(kind: .info, title: "\(i)", body: "")) }
        #expect(m.peekEvent?.title == "0")
        #expect(m.peekPending == 2)
    }

    @Test func tareasPonenATrabajar() {
        let m = IslandModel()
        m.taskStarted(id: "a", title: "Claude")
        #expect(m.mood == .working)
        m.taskStarted(id: "a", title: "Claude") // repetido no duplica
        #expect(m.tasks.count == 1)
        m.taskEnded(id: "a")
        #expect(m.mood != .working)
    }

    @Test func pasarElRatonNoDejaCuriosoParaSiempre() async throws {
        let m = IslandModel()
        m.hovering = true
        #expect(m.mood == .curious)
        try await Task.sleep(nanoseconds: 1_800_000_000)
        #expect(m.mood != .curious)
        #expect(m.hovering)
    }
}

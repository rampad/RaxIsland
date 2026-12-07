import AppKit
import SwiftUI

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class ClickThroughHostingView<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = IslandModel()
    private let monitor = SystemMonitor()
    private var panel: NotchPanel!
    private var timers: [Timer] = []
    private var settingsWindow: NSWindow?
    private var hoverStart: Date?
    private var mouseMonitors: [Any] = []
    private var screensAsleep = false
    private var screenLocked = false

    /// Tamaño fijo de la ventana (transparente); la forma negra se anima dentro.
    private let canvas = CGSize(width: 700, height: 260)

    func applicationDidFinishLaunching(_ notification: Notification) {
        Pref.registerDefaults()
        panel = NotchPanel(contentRect: .zero,
                           styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar + 1
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true

        let root = NotchView(model: model, onSettings: { [weak self] in self?.openSettings() })
        panel.contentView = ClickThroughHostingView(rootView: root)

        layout()
        panel.orderFrontRegardless()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.layout() }
        }

        DistributedNotificationCenter.default().addObserver(forName: DevEvent.notificationName,
                                                            object: nil, queue: .main) { [weak self] note in
            let info = note.userInfo ?? [:]
            let event = DevEvent(userInfo: info)
            let task = info["task"] as? String
            let started = (info["phase"] as? String) == "start"
            let title = info["title"] as? String ?? ""
            MainActor.assumeIsolated {
                guard let model = self?.model else { return }
                if let task {
                    started ? model.taskStarted(id: task, title: title) : model.taskEnded(id: task)
                } else if let event {
                    model.receive(event)
                }
            }
        }

        _ = monitor.sample() // primera lectura para calcular deltas de CPU
        timers.append(Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.model.update(self.monitor.sample())
            }
        })

        // Ratón: en vez de sondear a 30 Hz, reaccionamos a los movimientos.
        // Global = fuera de nuestra ventana; local = encima de la isla abierta.
        let mouseEvents: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mouseEvents, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.trackMouse() }
        }) { mouseMonitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: mouseEvents, handler: { [weak self] e in
            MainActor.assumeIsolated { self?.trackMouse() }
            return e
        }) { mouseMonitors.append(m) }

        observeVisibility()
    }

    /// Congela las animaciones cuando nadie puede ver la isla.
    private func observeVisibility() {
        let ws = NSWorkspace.shared.notificationCenter
        let pairs: [(NotificationCenter, Notification.Name, (AppDelegate) -> Void)] = [
            (ws, NSWorkspace.screensDidSleepNotification, { $0.screensAsleep = true }),
            (ws, NSWorkspace.screensDidWakeNotification, { $0.screensAsleep = false }),
            (DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsLocked"), { $0.screenLocked = true }),
            (DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsUnlocked"), { $0.screenLocked = false }),
        ]
        for (center, name, apply) in pairs {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    apply(self)
                    self.model.paused = self.screensAsleep || self.screenLocked
                }
            }
        }
    }

    // Abrir RaxIsland.app otra vez mientras corre -> ajustes
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            w.title = "Ajustes de RaxIsland"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private var screen: NSScreen? {
        NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main
    }

    private func layout() {
        guard let screen else { return }
        let f = screen.frame
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            model.notchWidth = f.width - left.width - right.width
            model.notchHeight = screen.safeAreaInsets.top
        } else {
            // Pantalla sin notch: imitamos uno del alto de la barra de menús
            model.notchWidth = 180
            model.notchHeight = max(24, f.maxY - screen.visibleFrame.maxY)
        }
        panel.setFrame(NSRect(x: f.midX - canvas.width / 2, y: f.maxY - canvas.height,
                              width: canvas.width, height: canvas.height), display: true)
    }

    /// Rectángulo (en coordenadas de pantalla) que ocupa ahora la isla.
    private func islandRect(for size: CGSize, padding: CGFloat = 0) -> NSRect {
        guard let screen else { return .zero }
        let f = screen.frame
        return NSRect(x: f.midX - size.width / 2 - padding, y: f.maxY - size.height - padding,
                      width: size.width + padding * 2, height: size.height + padding)
    }

    private func trackMouse() {
        let p = NSEvent.mouseLocation
        let inside: Bool
        if model.hovering {
            inside = islandRect(for: model.expandedSize, padding: 10).contains(p)
        } else {
            inside = islandRect(for: model.collapsedSize, padding: 2).contains(p)
        }
        // Retraso opcional antes de abrir
        var want = inside
        if inside && !model.hovering {
            let delay = Pref.d.double(forKey: Pref.hoverDelay)
            if hoverStart == nil {
                hoverStart = Date()
                // Si el ratón se queda quieto no llegan más eventos: volvemos a mirar al acabar el retraso.
                if delay > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay + 0.02) { [weak self] in
                        MainActor.assumeIsolated { self?.trackMouse() }
                    }
                }
            }
            want = Date().timeIntervalSince(hoverStart!) >= delay
        } else if !inside {
            hoverStart = nil
        }
        if want != model.hovering {
            model.hovering = want
            panel.ignoresMouseEvents = !want
        }
    }
}

import Foundation

struct DevEvent: Identifiable, Equatable {
    enum Kind: String { case success, error, info }

    let id = UUID()
    let kind: Kind
    let title: String
    let body: String
    let date: Date
    /// Silencioso: entra en el historial y la mascota reacciona, pero no salta ni suena
    /// (p. ej. porque ya estás mirando la terminal).
    var quiet = false

    static let notificationName = Notification.Name("com.raxorin.raxisland.devEvent")

    static func post(kind: String, title: String, body: String, quiet: Bool = false) {
        DistributedNotificationCenter.default().postNotificationName(
            notificationName,
            object: nil,
            userInfo: ["kind": kind, "title": title, "body": body, "quiet": quiet ? "1" : "0"],
            deliverImmediately: true
        )
    }

    /// Avisa de que algo empieza o termina (la mascota se pone a "trabajar" mientras tanto).
    static func postTask(id: String, started: Bool, title: String = "") {
        DistributedNotificationCenter.default().postNotificationName(
            notificationName,
            object: nil,
            userInfo: ["task": id, "phase": started ? "start" : "end", "title": title],
            deliverImmediately: true
        )
    }

    init(kind: Kind, title: String, body: String, date: Date = Date()) {
        self.kind = kind
        self.title = title
        self.body = body
        self.date = date
    }

    init?(userInfo: [AnyHashable: Any]?) {
        guard let info = userInfo, info["task"] == nil else { return nil }
        let kind = Kind(rawValue: (info["kind"] as? String) ?? "info") ?? .info
        self.init(kind: kind,
                  title: (info["title"] as? String) ?? "Aviso",
                  body: (info["body"] as? String) ?? "")
        quiet = (info["quiet"] as? String) == "1"
    }

    static func format(_ secs: TimeInterval) -> String {
        let s = Int(secs.rounded())
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m \(s % 60)s" }
        return "\(s / 3600)h \((s % 3600) / 60)m"
    }
}

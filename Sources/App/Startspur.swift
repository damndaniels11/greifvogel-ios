import Foundation

/// Merkt sich auf der Platte, wie weit ein Start gekommen ist. Endet er vorzeitig, zeigt der naechste Ladebildschirm die Stelle an
enum Startspur {
    private static let ort = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("startspur.txt")
    /// Wo der vorige Start haengen blieb; nil, wenn er durchlief
    static let voriger: String? = { let t = (try? String(contentsOf: ort, encoding: .utf8)) ?? ""; return t.isEmpty || t == "fertig" ? nil : t }()
    static func setze(_ t: String) { _ = voriger; try? t.write(to: ort, atomically: true, encoding: .utf8) }
    static func beginne() { _ = voriger
        #if canImport(UIKit)
        NSSetUncaughtExceptionHandler { e in Startspur.setze("Ausnahme \(e.name.rawValue): \(e.reason ?? "")") }
        #endif
    }
}

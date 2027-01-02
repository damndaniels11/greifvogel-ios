import Foundation

/// Ein Punkt auf der grossen Karte
struct Kartenmarke {
    enum Sorte: Int, CaseIterable { case kasten, falken, hoehle, obst, revier }
    let sorte: Sorte, x: Float, n: Float, text: String
}

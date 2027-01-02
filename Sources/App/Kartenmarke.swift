import Foundation

/// Ein Punkt auf der grossen Karte
struct Kartenmarke {
    enum Sorte: Int, CaseIterable { case kasten, falken, hoehle, obst, revier, depot, fund }
    let sorte: Sorte, x: Float, n: Float, text: String
}

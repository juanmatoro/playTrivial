//
//  Player.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation

struct Player: Codable {
    let name: String
    var wonCategories: Set<Category> = []
    var stats = GameStats()
    
    var hasWon: Bool {
        return wonCategories.count == Category.allCases.count
    }
    
    // Nombres divertidos (con su emoji) que se reparten al azar entre los jugadores
    static let funNames = [
        "🦉 Búho Sabelotodo",
        "🐙 Pulpo Pensador",
        "🦊 Zorro Listillo",
        "🐢 Tortuga Erudita",
        "🦄 Unicornio Curioso",
        "🐧 Pingüino Preguntón"
    ]
    
    /// Crea los jugadores de una partida nueva con nombres aleatorios sin repetir.
    static func randomPlayers(count: Int) -> [Player] {
        return funNames.shuffled().prefix(count).map { name in
            Player(name: name)
        }
    }
}

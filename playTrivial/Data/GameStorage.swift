//
//  GameStorage.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation

/// Estado de una partida pausada.
struct SavedGame: Codable {
    let players: [Player]
    let currentPlayerIndex: Int
    // Límite de tiempo de la partida y tiempo restante, en segundos (nil = sin límite)
    var timeLimit: Int? = nil
    var remainingSeconds: Int? = nil
    // Límite de tiempo para responder cada pregunta, en segundos (nil = sin límite)
    var questionTimeLimit: Int? = nil
    // Preguntas que ya le han salido a cada jugador (por nombre), para no repetirlas
    var askedQuestions: [String: [String]]? = nil
    
    var currentPlayer: Player {
        return players[currentPlayerIndex]
    }
}

/// Guarda la partida pausada en UserDefaults como JSON.
class GameStorage {
    
    static let key = "savedGame"
    
    static func save(_ game: SavedGame) {
        if let data = try? JSONEncoder().encode(game) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
    
    static func load() -> SavedGame? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SavedGame.self, from: data)
    }
    
    static func delete() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

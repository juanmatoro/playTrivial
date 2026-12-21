//
//  NetworkMessage.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation

/// Mensaje que se envía entre dispositivos en la partida en red.
/// Es un objeto JSON con "type" y solo los campos que use cada tipo
/// (el mismo formato que la versión Android, no se debe cambiar por separado).
struct NetworkMessage: Codable {
    
    enum MessageType: String, Codable {
        case hello          // cliente → anfitrión al conectar
        case welcome        // anfitrión → cliente: nombre asignado (playerName)
        case lobby          // anfitrión → todos: jugadores en la sala (players)
        case rejected       // anfitrión → cliente: partida llena o empezada (reason)
        case snapshot       // anfitrión → todos: estado completo de la partida (snapshot)
        case rollDice       // cliente → anfitrión: tirar el dado
        case answer         // cliente → anfitrión: responder (index)
        case continueTurn   // cliente → anfitrión: continuar tras ver el resultado
    }
    
    var type: MessageType
    var playerName: String? = nil
    var players: [String]? = nil
    var reason: String? = nil
    var snapshot: GameSnapshot? = nil
    var index: Int? = nil
}

/// Estado completo de la partida que el anfitrión envía a todos los jugadores.
struct GameSnapshot: Codable {
    
    struct PlayerState: Codable {
        let name: String
        let wonCategories: [Int]
        // Aciertos y fallos indexados por el id de la categoría (6 valores)
        let correct: [Int]
        let wrong: [Int]
        let disconnected: Bool
        
        init(player: Player, disconnected: Bool) {
            name = player.name
            wonCategories = player.wonCategories.map { $0.rawValue }.sorted()
            correct = Category.allCases.map { player.stats.stats(for: $0).correct }
            wrong = Category.allCases.map { player.stats.stats(for: $0).wrong }
            self.disconnected = disconnected
        }
        
        var player: Player {
            return Player(
                name: name,
                wonCategories: Set(wonCategories.compactMap { Category(rawValue: $0) }),
                stats: GameStats(correct: correct, wrong: wrong)
            )
        }
    }
    
    var players: [PlayerState]
    var currentPlayerIndex: Int
    var question: Question? = nil
    var selectedAnswer: Int? = nil
    var remainingSeconds: Int? = nil
    var questionRemainingSeconds: Int? = nil
    var isTimeUp: Bool
    var resultMessage: String? = nil
    var isFinished: Bool
}

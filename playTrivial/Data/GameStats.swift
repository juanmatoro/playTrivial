//
//  GameStats.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import Foundation

struct CategoryStats: Codable {
    var correct = 0
    var wrong = 0
    
    var total: Int {
        return correct + wrong
    }
}

/// Datos de la partida: respuestas acertadas y falladas por categoría.
struct GameStats: Codable {
    private(set) var byCategory: [Category: CategoryStats] = [:]
    
    mutating func register(category: Category, correct: Bool) {
        var stats = byCategory[category] ?? CategoryStats()
        if correct {
            stats.correct += 1
        } else {
            stats.wrong += 1
        }
        byCategory[category] = stats
    }
    
    func stats(for category: Category) -> CategoryStats {
        return byCategory[category] ?? CategoryStats()
    }
    
    var totalCorrect: Int {
        return byCategory.values.reduce(0) { $0 + $1.correct }
    }
    
    var totalWrong: Int {
        return byCategory.values.reduce(0) { $0 + $1.wrong }
    }
    
    var totalAnswered: Int {
        return totalCorrect + totalWrong
    }
}

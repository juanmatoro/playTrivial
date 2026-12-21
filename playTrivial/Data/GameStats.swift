//
//  GameStats.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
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

extension GameStats {
    /// Crea las estadísticas a partir de los aciertos y fallos indexados por categoría (para la partida en red).
    init(correct: [Int], wrong: [Int]) {
        self.init()
        for category in Category.allCases {
            let index = category.rawValue
            let stats = CategoryStats(
                correct: index < correct.count ? correct[index] : 0,
                wrong: index < wrong.count ? wrong[index] : 0
            )
            if stats.total > 0 {
                byCategory[category] = stats
            }
        }
    }
}

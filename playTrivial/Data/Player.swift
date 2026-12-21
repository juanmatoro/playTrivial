//
//  Player.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import Foundation

struct Player: Codable {
    let name: String
    var wonCategories: Set<Category> = []
    var stats = GameStats()
    
    var hasWon: Bool {
        return wonCategories.count == Category.allCases.count
    }
}

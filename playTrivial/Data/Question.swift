//
//  Question.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation

struct Question: Codable {
    let category: Category
    let text: String
    let answers: [String]
    let correctAnswer: Int
    
    func isCorrect(answer index: Int) -> Bool {
        return index == correctAnswer
    }
}

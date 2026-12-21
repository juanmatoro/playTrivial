//
//  Category.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import UIKit

enum Category: Int, CaseIterable, Codable {
    case geography
    case artAndLiterature
    case history
    case entertainment
    case science
    case sports
    
    var name: String {
        switch self {
        case .geography: return "Geografía"
        case .artAndLiterature: return "Arte y Literatura"
        case .history: return "Historia"
        case .entertainment: return "Entretenimiento"
        case .science: return "Ciencias y Naturaleza"
        case .sports: return "Deportes y Pasatiempos"
        }
    }
    
    var color: UIColor {
        switch self {
        case .geography: return .systemBlue
        case .artAndLiterature: return .systemPurple
        case .history: return .systemYellow
        case .entertainment: return .systemPink
        case .science: return .systemGreen
        case .sports: return .systemOrange
        }
    }
    
    var icon: String {
        switch self {
        case .geography: return "globe.europe.africa.fill"
        case .artAndLiterature: return "paintpalette.fill"
        case .history: return "building.columns.fill"
        case .entertainment: return "film.fill"
        case .science: return "leaf.fill"
        case .sports: return "soccerball"
        }
    }
}

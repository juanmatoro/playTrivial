//
//  TrivialRepository.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import Foundation

// Preguntas obtenidas de https://psicologiaymente.com/cultura/preguntas-trivial
class TrivialRepository {
    
    static let questions: [Question] = [
        // Geografía
        Question(category: .geography, text: "¿Cuál es el río más caudaloso del mundo?",
                 answers: ["Nilo", "Amazonas", "Yangtsé", "Misisipi"], correctAnswer: 1),
        Question(category: .geography, text: "¿Cuál es la capital de Brasil?",
                 answers: ["Río de Janeiro", "São Paulo", "Brasilia", "Salvador"], correctAnswer: 2),
        Question(category: .geography, text: "¿Qué cordillera separa Europa de Asia?",
                 answers: ["Los Urales", "Los Alpes", "El Cáucaso", "Los Cárpatos"], correctAnswer: 0),
        
        // Arte y Literatura
        Question(category: .artAndLiterature, text: "¿Quién pintó el «Guernica»?",
                 answers: ["Salvador Dalí", "Joan Miró", "Diego Velázquez", "Pablo Picasso"], correctAnswer: 3),
        Question(category: .artAndLiterature, text: "¿Cómo se llama el caballo de Don Quijote?",
                 answers: ["Babieca", "Rocinante", "Bucéfalo", "Rucio"], correctAnswer: 1),
        Question(category: .artAndLiterature, text: "¿Quién escribió «La colmena»?",
                 answers: ["Camilo José Cela", "Miguel Delibes", "Benito Pérez Galdós", "Pío Baroja"], correctAnswer: 0),
        
        // Historia
        Question(category: .history, text: "¿En qué año llegó el hombre a la Luna por primera vez?",
                 answers: ["1965", "1972", "1969", "1959"], correctAnswer: 2),
        Question(category: .history, text: "¿Quién fue el primer presidente de los Estados Unidos?",
                 answers: ["Abraham Lincoln", "George Washington", "Thomas Jefferson", "John Adams"], correctAnswer: 1),
        Question(category: .history, text: "¿En qué isla estuvo confinado Napoleón hasta su muerte?",
                 answers: ["Elba", "Córcega", "Malta", "Santa Elena"], correctAnswer: 3),
        
        // Entretenimiento
        Question(category: .entertainment, text: "¿Quién era el cantante de Queen?",
                 answers: ["Freddie Mercury", "Brian May", "Mick Jagger", "David Bowie"], correctAnswer: 0),
        Question(category: .entertainment, text: "¿Cómo se llama el personaje de John Travolta en «Grease»?",
                 answers: ["Tony Manero", "Danny Zuko", "Vincent Vega", "Kenickie"], correctAnswer: 1),
        Question(category: .entertainment, text: "¿Qué grupo cantaba «Smells Like Teen Spirit»?",
                 answers: ["Pearl Jam", "Metallica", "Nirvana", "Soundgarden"], correctAnswer: 2),
        
        // Ciencias y Naturaleza
        Question(category: .science, text: "¿Qué gas de la atmósfera filtra la radiación ultravioleta?",
                 answers: ["Ozono", "Oxígeno", "Nitrógeno", "Dióxido de carbono"], correctAnswer: 0),
        Question(category: .science, text: "¿Cuál es la principal célula del sistema nervioso?",
                 answers: ["Glóbulo rojo", "Neurona", "Hepatocito", "Osteocito"], correctAnswer: 1),
        Question(category: .science, text: "¿A qué planeta pertenecen las lunas Ío, Europa, Ganímedes y Calisto?",
                 answers: ["Saturno", "Marte", "Neptuno", "Júpiter"], correctAnswer: 3),
        
        // Deportes y Pasatiempos
        Question(category: .sports, text: "¿Cada cuántos años se celebran los Juegos Olímpicos de verano?",
                 answers: ["Cada 2 años", "Cada 4 años", "Cada 5 años", "Cada 3 años"], correctAnswer: 1),
        Question(category: .sports, text: "¿Qué selección ha ganado más Mundiales de fútbol?",
                 answers: ["Alemania", "Italia", "Argentina", "Brasil"], correctAnswer: 3),
        Question(category: .sports, text: "¿Quién es el único piloto español campeón del mundo de Fórmula 1?",
                 answers: ["Fernando Alonso", "Carlos Sainz", "Pedro de la Rosa", "Jaime Alguersuari"], correctAnswer: 0),
    ]
    
    /// Simula la tirada del dado: devuelve una categoría aleatoria.
    static func randomCategory() -> Category {
        return Category.allCases.randomElement()!
    }
    
    /// Devuelve una pregunta aleatoria de la categoría indicada.
    static func randomQuestion(of category: Category) -> Question {
        let categoryQuestions = questions.filter { question in
            question.category == category
        }
        return categoryQuestions.randomElement()!
    }
}

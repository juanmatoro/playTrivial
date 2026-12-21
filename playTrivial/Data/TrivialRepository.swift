//
//  TrivialRepository.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import Foundation

// Las 3 primeras preguntas de cada categoría están obtenidas de https://psicologiaymente.com/cultura/preguntas-trivial
class TrivialRepository {
    
    /// Preguntas propias más las de Open Trivia DB traducidas (scripts/opentdb).
    static let questions: [Question] = localQuestions + openTriviaQuestions()

    static let localQuestions: [Question] = [
        // Geografía
        Question(category: .geography, text: "¿Cuál es el río más caudaloso del mundo?",
                 answers: ["Nilo", "Amazonas", "Yangtsé", "Misisipi"], correctAnswer: 1),
        Question(category: .geography, text: "¿Cuál es la capital de Brasil?",
                 answers: ["Río de Janeiro", "São Paulo", "Brasilia", "Salvador"], correctAnswer: 2),
        Question(category: .geography, text: "¿Qué cordillera separa Europa de Asia?",
                 answers: ["Los Urales", "Los Alpes", "El Cáucaso", "Los Cárpatos"], correctAnswer: 0),
        Question(category: .geography, text: "¿Cuál es el océano más grande del mundo?",
                 answers: ["Atlántico", "Índico", "Pacífico", "Ártico"], correctAnswer: 2),
        Question(category: .geography, text: "¿Cuál es la capital de Australia?",
                 answers: ["Sídney", "Melbourne", "Perth", "Canberra"], correctAnswer: 3),
        Question(category: .geography, text: "¿En qué continente se encuentra Egipto?",
                 answers: ["África", "Asia", "Europa", "Oceanía"], correctAnswer: 0),
        Question(category: .geography, text: "¿Cuál es el país más grande de Sudamérica?",
                 answers: ["Argentina", "Brasil", "Perú", "Colombia"], correctAnswer: 1),
        
        // Arte y Literatura
        Question(category: .artAndLiterature, text: "¿Quién pintó el «Guernica»?",
                 answers: ["Salvador Dalí", "Joan Miró", "Diego Velázquez", "Pablo Picasso"], correctAnswer: 3),
        Question(category: .artAndLiterature, text: "¿Cómo se llama el caballo de Don Quijote?",
                 answers: ["Babieca", "Rocinante", "Bucéfalo", "Rucio"], correctAnswer: 1),
        Question(category: .artAndLiterature, text: "¿Quién escribió «La colmena»?",
                 answers: ["Camilo José Cela", "Miguel Delibes", "Benito Pérez Galdós", "Pío Baroja"], correctAnswer: 0),
        Question(category: .artAndLiterature, text: "¿Quién pintó «La Gioconda»?",
                 answers: ["Rafael", "Miguel Ángel", "Leonardo da Vinci", "Botticelli"], correctAnswer: 2),
        Question(category: .artAndLiterature, text: "¿Quién escribió «Cien años de soledad»?",
                 answers: ["Mario Vargas Llosa", "Gabriel García Márquez", "Julio Cortázar", "Pablo Neruda"], correctAnswer: 1),
        Question(category: .artAndLiterature, text: "¿Quién pintó «Las Meninas»?",
                 answers: ["Francisco de Goya", "El Greco", "Bartolomé Esteban Murillo", "Diego Velázquez"], correctAnswer: 3),
        Question(category: .artAndLiterature, text: "¿Quién escribió «Romeo y Julieta»?",
                 answers: ["William Shakespeare", "Christopher Marlowe", "Charles Dickens", "Oscar Wilde"], correctAnswer: 0),
        
        // Historia
        Question(category: .history, text: "¿En qué año llegó el hombre a la Luna por primera vez?",
                 answers: ["1965", "1972", "1969", "1959"], correctAnswer: 2),
        Question(category: .history, text: "¿Quién fue el primer presidente de los Estados Unidos?",
                 answers: ["Abraham Lincoln", "George Washington", "Thomas Jefferson", "John Adams"], correctAnswer: 1),
        Question(category: .history, text: "¿En qué isla estuvo confinado Napoleón hasta su muerte?",
                 answers: ["Elba", "Córcega", "Malta", "Santa Elena"], correctAnswer: 3),
        Question(category: .history, text: "¿En qué año llegó Cristóbal Colón a América?",
                 answers: ["1492", "1512", "1488", "1500"], correctAnswer: 0),
        Question(category: .history, text: "¿En qué año cayó el Muro de Berlín?",
                 answers: ["1991", "1985", "1989", "1979"], correctAnswer: 2),
        Question(category: .history, text: "¿Qué civilización construyó Machu Picchu?",
                 answers: ["Azteca", "Maya", "Olmeca", "Inca"], correctAnswer: 3),
        Question(category: .history, text: "¿En qué año terminó la Segunda Guerra Mundial?",
                 answers: ["1944", "1945", "1939", "1950"], correctAnswer: 1),
        
        // Entretenimiento
        Question(category: .entertainment, text: "¿Quién era el cantante de Queen?",
                 answers: ["Freddie Mercury", "Brian May", "Mick Jagger", "David Bowie"], correctAnswer: 0),
        Question(category: .entertainment, text: "¿Cómo se llama el personaje de John Travolta en «Grease»?",
                 answers: ["Tony Manero", "Danny Zuko", "Vincent Vega", "Kenickie"], correctAnswer: 1),
        Question(category: .entertainment, text: "¿Qué grupo cantaba «Smells Like Teen Spirit»?",
                 answers: ["Pearl Jam", "Metallica", "Nirvana", "Soundgarden"], correctAnswer: 2),
        Question(category: .entertainment, text: "¿Quién dirigió la película «Titanic» (1997)?",
                 answers: ["Steven Spielberg", "James Cameron", "Ridley Scott", "Christopher Nolan"], correctAnswer: 1),
        Question(category: .entertainment, text: "¿Cómo se llama el fontanero protagonista de los videojuegos de Nintendo?",
                 answers: ["Luigi", "Wario", "Mario", "Link"], correctAnswer: 2),
        Question(category: .entertainment, text: "¿Qué banda británica formaban John, Paul, George y Ringo?",
                 answers: ["The Beatles", "The Rolling Stones", "The Who", "Queen"], correctAnswer: 0),
        Question(category: .entertainment, text: "¿Cómo se llama el villano de «El Rey León» (1994)?",
                 answers: ["Mufasa", "Rafiki", "Zazú", "Scar"], correctAnswer: 3),
        
        // Ciencias y Naturaleza
        Question(category: .science, text: "¿Qué gas de la atmósfera filtra la radiación ultravioleta?",
                 answers: ["Ozono", "Oxígeno", "Nitrógeno", "Dióxido de carbono"], correctAnswer: 0),
        Question(category: .science, text: "¿Cuál es la principal célula del sistema nervioso?",
                 answers: ["Glóbulo rojo", "Neurona", "Hepatocito", "Osteocito"], correctAnswer: 1),
        Question(category: .science, text: "¿A qué planeta pertenecen las lunas Ío, Europa, Ganímedes y Calisto?",
                 answers: ["Saturno", "Marte", "Neptuno", "Júpiter"], correctAnswer: 3),
        Question(category: .science, text: "¿Cuál es el símbolo químico del oro?",
                 answers: ["Ag", "Au", "Or", "Go"], correctAnswer: 1),
        Question(category: .science, text: "¿Cuál es el planeta más cercano al Sol?",
                 answers: ["Venus", "Marte", "Mercurio", "Tierra"], correctAnswer: 2),
        Question(category: .science, text: "¿Cuántos huesos tiene el cuerpo humano adulto?",
                 answers: ["206", "186", "226", "212"], correctAnswer: 0),
        Question(category: .science, text: "¿Qué gas absorben las plantas para realizar la fotosíntesis?",
                 answers: ["Oxígeno", "Nitrógeno", "Hidrógeno", "Dióxido de carbono"], correctAnswer: 3),
        
        // Deportes y Pasatiempos
        Question(category: .sports, text: "¿Cada cuántos años se celebran los Juegos Olímpicos de verano?",
                 answers: ["Cada 2 años", "Cada 4 años", "Cada 5 años", "Cada 3 años"], correctAnswer: 1),
        Question(category: .sports, text: "¿Qué selección ha ganado más Mundiales de fútbol?",
                 answers: ["Alemania", "Italia", "Argentina", "Brasil"], correctAnswer: 3),
        Question(category: .sports, text: "¿Quién es el único piloto español campeón del mundo de Fórmula 1?",
                 answers: ["Fernando Alonso", "Carlos Sainz", "Pedro de la Rosa", "Jaime Alguersuari"], correctAnswer: 0),
        Question(category: .sports, text: "¿Cuántos jugadores de cada equipo hay en el campo en un partido de fútbol?",
                 answers: ["10", "11", "9", "12"], correctAnswer: 1),
        Question(category: .sports, text: "¿En qué ciudad se celebraron los Juegos Olímpicos de 1992?",
                 answers: ["Atlanta", "Seúl", "Barcelona", "Sídney"], correctAnswer: 2),
        Question(category: .sports, text: "¿Cuántas casillas tiene un tablero de ajedrez?",
                 answers: ["64", "81", "49", "100"], correctAnswer: 0),
        Question(category: .sports, text: "¿En qué deporte se disputa el torneo de Wimbledon?",
                 answers: ["Golf", "Pádel", "Críquet", "Tenis"], correctAnswer: 3),
    ]
    
    /// Preguntas de Open Trivia DB (https://opentdb.com, CC BY-SA 4.0) traducidas al español.
    static func openTriviaQuestions() -> [Question] {
        guard let url = Bundle.main.url(forResource: "opentdb_questions", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let questions = try? JSONDecoder().decode([Question].self, from: data) else {
            assertionFailure("No se ha podido leer opentdb_questions.json")
            return []
        }
        return questions
    }
    
    /// Simula la tirada del dado: devuelve una categoría aleatoria.
    static func randomCategory() -> Category {
        return Category.allCases.randomElement()!
    }
    
    /// Todas las preguntas de una categoría.
    static func questions(of category: Category) -> [Question] {
        return questions.filter { question in
            question.category == category
        }
    }
    
    /// Devuelve una pregunta aleatoria de la categoría indicada, evitando las que ya han salido.
    /// Si ya han salido todas las de la categoría, se elige entre todas.
    static func randomQuestion(of category: Category, excluding askedQuestions: Set<String> = []) -> Question {
        let categoryQuestions = questions(of: category)
        let notAsked = categoryQuestions.filter { question in
            !askedQuestions.contains(question.text)
        }
        return (notAsked.isEmpty ? categoryQuestions : notAsked).randomElement()!
    }
}

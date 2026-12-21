//
//  VictoryViewController.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import UIKit

class VictoryViewController: UIViewController, UITableViewDataSource {
    
    var players: [Player] = []
    // true si la partida ha terminado porque se acabó el tiempo
    var isTimeUp = false
    // En la partida en red no se puede repetir: el botón vuelve al inicio
    var isOnline = false
    
    // Clasificación: primero el ganador y después el resto por aciertos
    var sortedPlayers: [Player] = []
    
    // Se ejecuta al pulsar "Jugar de nuevo" para reiniciar la partida
    var onPlayAgain: (() -> Void)?
    
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var summaryLabel: UILabel!
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var playAgainButton: UIButton!

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        tableView.dataSource = self
        
        if isOnline {
            playAgainButton.configuration?.title = "Volver al inicio"
            playAgainButton.configuration?.image = UIImage(systemName: "house.fill")
        }
        
        sortedPlayers = Player.ranking(players)
        // Si alguien ha conseguido los 6 quesitos, es el ganador aunque tenga menos aciertos
        if let champion = sortedPlayers.firstIndex(where: { $0.hasWon }) {
            sortedPlayers.insert(sortedPlayers.remove(at: champion), at: 0)
        }
        let winner = sortedPlayers[0]
        
        if isTimeUp {
            titleLabel.text = "⏰ ¡Se acabó el tiempo!"
            let correct = plural(winner.stats.totalCorrect, "acierto", "aciertos")
            let cheeses = plural(winner.wonCategories.count, "quesito", "quesitos")
            if players.count == 1 {
                subtitleLabel.text = "Has conseguido \(correct) y \(cheeses)"
            } else if isDraw() {
                subtitleLabel.text = "¡Empate! Nadie ha conseguido más aciertos ni quesitos"
            } else {
                subtitleLabel.text = "Gana \(winner.name) con \(correct)"
            }
        } else if players.count > 1 {
            titleLabel.text = "¡\(winner.name) ha ganado!"
            subtitleLabel.text = "Ha conseguido todos los quesitos"
        } else {
            titleLabel.text = "¡Has ganado!"
            subtitleLabel.text = "Has conseguido todos los quesitos"
        }
        
        let totalAnswered = players.reduce(0) { $0 + $1.stats.totalAnswered }
        let totalCorrect = players.reduce(0) { $0 + $1.stats.totalCorrect }
        let totalWrong = players.reduce(0) { $0 + $1.stats.totalWrong }
        summaryLabel.text = [
            plural(totalAnswered, "pregunta", "preguntas"),
            plural(totalCorrect, "acertada", "acertadas"),
            plural(totalWrong, "fallada", "falladas")
        ].joined(separator: " · ")
    }
    
    /// Hay empate si los dos primeros tienen los mismos aciertos y quesitos.
    func isDraw() -> Bool {
        guard sortedPlayers.count > 1 else { return false }
        let first = sortedPlayers[0]
        let second = sortedPlayers[1]
        return first.wonCategories.count == second.wonCategories.count
            && first.stats.totalCorrect == second.stats.totalCorrect
    }
    
    /// Devuelve el número con la palabra en singular o plural según corresponda.
    func plural(_ count: Int, _ singular: String, _ plural: String) -> String {
        return "\(count) \(count == 1 ? singular : plural)"
    }
    
    @IBAction func playAgainClicked(_ sender: Any) {
        onPlayAgain?()
        dismiss(animated: true)
    }
    
    // MARK: - TableView
    
    // Una sección por jugador y una fila por categoría
    func numberOfSections(in tableView: UITableView) -> Int {
        return sortedPlayers.count
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard players.count > 1 else { return nil }
        let player = sortedPlayers[section]
        return "\(player.name) · 🧀 \(player.wonCategories.count) · ✓ \(player.stats.totalCorrect) · ✗ \(player.stats.totalWrong)"
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return Category.allCases.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Stats Cell", for: indexPath) as! CategoryStatsViewCell
        let player = sortedPlayers[indexPath.section]
        let category = Category.allCases[indexPath.row]
        cell.configure(with: category, stats: player.stats.stats(for: category))
        return cell
    }
}

//
//  VictoryViewController.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import UIKit

class VictoryViewController: UIViewController, UITableViewDataSource {
    
    var winner: Player!
    var players: [Player] = []
    
    // Jugadores ordenados para mostrar primero al ganador
    var sortedPlayers: [Player] = []
    
    // Se ejecuta al pulsar "Jugar de nuevo" para reiniciar la partida
    var onPlayAgain: (() -> Void)?
    
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var summaryLabel: UILabel!
    @IBOutlet weak var tableView: UITableView!

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        tableView.dataSource = self
        
        sortedPlayers = [winner] + players.filter { player in
            player.name != winner.name
        }
        
        if players.count > 1 {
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
        let cheeses = plural(player.wonCategories.count, "quesito", "quesitos")
        return "\(player.name) · \(cheeses) · ✓ \(player.stats.totalCorrect) · ✗ \(player.stats.totalWrong)"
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

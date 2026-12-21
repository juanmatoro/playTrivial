//
//  VictoryViewController.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import UIKit

class VictoryViewController: UIViewController, UITableViewDataSource {
    
    var gameStats: GameStats!
    
    // Se ejecuta al pulsar "Jugar de nuevo" para reiniciar la partida
    var onPlayAgain: (() -> Void)?
    
    @IBOutlet weak var summaryLabel: UILabel!
    @IBOutlet weak var tableView: UITableView!

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        tableView.dataSource = self
        
        summaryLabel.text = [
            plural(gameStats.totalAnswered, "pregunta", "preguntas"),
            plural(gameStats.totalCorrect, "acertada", "acertadas"),
            plural(gameStats.totalWrong, "fallada", "falladas")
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
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return Category.allCases.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Stats Cell", for: indexPath) as! CategoryStatsViewCell
        let category = Category.allCases[indexPath.row]
        cell.configure(with: category, stats: gameStats.stats(for: category))
        return cell
    }
}

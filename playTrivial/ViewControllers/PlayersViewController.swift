//
//  PlayersViewController.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import UIKit

class PlayersViewController: UIViewController {
    
    static let minPlayers = 1
    static let maxPlayers = 6
    
    var savedGame: SavedGame?
    
    @IBOutlet weak var playersCountLabel: UILabel!
    @IBOutlet weak var playersStepper: UIStepper!
    @IBOutlet weak var continueButton: UIButton!

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        playersStepper.minimumValue = Double(PlayersViewController.minPlayers)
        playersStepper.maximumValue = Double(PlayersViewController.maxPlayers)
        
        updatePlayersCount()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Se comprueba cada vez que volvemos a esta pantalla (al pausar, salir o ganar)
        loadSavedGame()
    }
    
    var playersCount: Int {
        return Int(playersStepper.value)
    }
    
    func updatePlayersCount() {
        playersCountLabel.text = playersCount == 1 ? "1 jugador" : "\(playersCount) jugadores"
    }
    
    /// Muestra el botón "Continuar partida" solo si hay una partida pausada.
    func loadSavedGame() {
        savedGame = GameStorage.load()
        if let savedGame {
            if savedGame.players.count == 1 {
                continueButton.configuration?.subtitle = "1 jugador"
            } else {
                continueButton.configuration?.subtitle = "\(savedGame.players.count) jugadores · Turno de \(savedGame.currentPlayer.name)"
            }
            continueButton.isHidden = false
        } else {
            continueButton.isHidden = true
        }
    }
    
    @IBAction func playersStepperChanged(_ sender: UIStepper) {
        updatePlayersCount()
    }
    
    override func shouldPerformSegue(withIdentifier identifier: String, sender: Any?) -> Bool {
        // Avisamos antes de empezar una partida nueva si hay otra guardada
        if identifier == "goToGame" && savedGame != nil {
            let alert = UIAlertController(
                title: "Hay una partida guardada",
                message: "Si empiezas una partida nueva, se borrará la partida guardada.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
            alert.addAction(UIAlertAction(title: "Empezar nueva", style: .destructive) { _ in
                GameStorage.delete()
                self.savedGame = nil
                self.performSegue(withIdentifier: "goToGame", sender: nil)
            })
            present(alert, animated: true)
            return false
        }
        return true
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        let gameViewController = segue.destination as! GameViewController
        if segue.identifier == "goToGame" {
            gameViewController.players = (1...playersCount).map { number in
                Player(name: "Jugador \(number)")
            }
        } else if segue.identifier == "continueGame", let savedGame {
            gameViewController.players = savedGame.players
            gameViewController.currentPlayerIndex = savedGame.currentPlayerIndex
        }
    }
}

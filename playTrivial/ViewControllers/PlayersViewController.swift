//
//  PlayersViewController.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import UIKit

class PlayersViewController: UIViewController {
    
    static let minPlayers = 1
    static let maxPlayers = Player.funNames.count
    
    // Duraciones posibles de la partida en minutos (nil = sin límite)
    static let durationOptions: [Int?] = [nil, 10, 15, 20, 30, 45, 60]
    
    var savedGame: SavedGame?
    var selectedDuration: Int?
    
    @IBOutlet weak var playersCountLabel: UILabel!
    @IBOutlet weak var playersStepper: UIStepper!
    @IBOutlet weak var continueButton: UIButton!
    @IBOutlet weak var durationButton: UIButton!

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        playersStepper.minimumValue = Double(PlayersViewController.minPlayers)
        playersStepper.maximumValue = Double(PlayersViewController.maxPlayers)
        
        updatePlayersCount()
        configureDurationMenu()
    }
    
    /// Botón desplegable para elegir la duración máxima de la partida.
    func configureDurationMenu() {
        let actions = PlayersViewController.durationOptions.map { minutes in
            UIAction(title: durationTitle(minutes), state: minutes == selectedDuration ? .on : .off) { [weak self] _ in
                self?.selectedDuration = minutes
            }
        }
        durationButton.menu = UIMenu(children: actions)
        durationButton.showsMenuAsPrimaryAction = true
        durationButton.changesSelectionAsPrimaryAction = true
        durationButton.preferredMenuElementOrder = .fixed
    }
    
    func durationTitle(_ minutes: Int?) -> String {
        guard let minutes else { return "Sin límite" }
        return "\(minutes) min"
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
            gameViewController.players = Player.randomPlayers(count: playersCount)
            if let selectedDuration {
                gameViewController.timeLimit = selectedDuration * 60
                gameViewController.remainingSeconds = selectedDuration * 60
            }
        } else if segue.identifier == "continueGame", let savedGame {
            gameViewController.players = savedGame.players
            gameViewController.currentPlayerIndex = savedGame.currentPlayerIndex
            gameViewController.timeLimit = savedGame.timeLimit
            gameViewController.remainingSeconds = savedGame.remainingSeconds
        }
    }
}

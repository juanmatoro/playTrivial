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
    
    @IBOutlet weak var playersCountLabel: UILabel!
    @IBOutlet weak var playersStepper: UIStepper!

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        playersStepper.minimumValue = Double(PlayersViewController.minPlayers)
        playersStepper.maximumValue = Double(PlayersViewController.maxPlayers)
        
        updatePlayersCount()
    }
    
    var playersCount: Int {
        return Int(playersStepper.value)
    }
    
    func updatePlayersCount() {
        playersCountLabel.text = playersCount == 1 ? "1 jugador" : "\(playersCount) jugadores"
    }
    
    @IBAction func playersStepperChanged(_ sender: UIStepper) {
        updatePlayersCount()
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToGame" {
            let gameViewController = segue.destination as! GameViewController
            gameViewController.players = (1...playersCount).map { number in
                Player(name: "Jugador \(number)")
            }
        }
    }
}

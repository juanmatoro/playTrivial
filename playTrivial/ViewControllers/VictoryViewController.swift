//
//  VictoryViewController.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import UIKit

class VictoryViewController: UIViewController {
    
    // Se ejecuta al pulsar "Jugar de nuevo" para reiniciar la partida
    var onPlayAgain: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
    }
    
    @IBAction func playAgainClicked(_ sender: Any) {
        onPlayAgain?()
        dismiss(animated: true)
    }
}

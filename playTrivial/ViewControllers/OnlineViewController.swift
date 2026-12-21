//
//  OnlineViewController.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import UIKit

/// Sala de espera de la partida en red (misma Wi‑Fi o por internet): crear una partida o unirse con un código.
class OnlineViewController: UIViewController {
    
    // Ajustes elegidos en "Nueva partida" (se aplican si este dispositivo es el anfitrión)
    var timeLimit: Int?
    var questionTimeLimit: Int?
    
    var session: GameSession?
    var firstSnapshot: GameSnapshot?
    
    @IBOutlet weak var modeControl: UISegmentedControl!
    @IBOutlet weak var createButton: UIButton!
    @IBOutlet weak var codeTextField: UITextField!
    @IBOutlet weak var joinButton: UIButton!
    @IBOutlet weak var codeLabel: UILabel!
    @IBOutlet weak var statusLabel: UILabel!
    @IBOutlet weak var startButton: UIButton!

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        codeLabel.font = .monospacedDigitSystemFont(ofSize: 56, weight: .bold)
        resetLobby()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Al volver atrás desde la sala se cierra la conexión
        if isMovingFromParent {
            session?.disconnect()
        }
    }
    
    func resetLobby() {
        session = nil
        firstSnapshot = nil
        createButton.isEnabled = true
        joinButton.isEnabled = true
        codeTextField.isEnabled = true
        modeControl.isEnabled = true
        codeLabel.isHidden = true
        startButton.isHidden = true
        statusLabel.text = isInternet
            ? "Cada jugador puede estar en una red distinta: solo hace falta conexión a internet."
            : "Todos los dispositivos deben estar conectados a la misma red Wi‑Fi."
    }
    
    var isInternet: Bool {
        return modeControl.selectedSegmentIndex == 1
    }
    
    // MARK: - Actions
    
    @IBAction func modeChanged(_ sender: Any) {
        resetLobby()
    }
    
    @IBAction func createClicked(_ sender: Any) {
        if isInternet {
            // El código llega cuando se ha creado la sala (ver updateLobby)
            let session = InternetSession(isHost: true)
            configure(session)
            session.startHosting()
            statusLabel.text = "Creando la partida…"
            failIfNotInLobby(session, message: "No se ha podido crear la partida. Comprueba la conexión a internet.")
            return
        }
        let session = OnlineSession(isHost: true, code: OnlineSession.randomCode())
        configure(session)
        do {
            try session.startHosting()
        } catch {
            showError("No se ha podido crear la partida: \(error.localizedDescription)")
            return
        }
        updateLobby()
    }
    
    @IBAction func joinClicked(_ sender: Any) {
        let code = (codeTextField.text ?? "").trimmingCharacters(in: .whitespaces)
        guard code.count == 6, code.allSatisfy(\.isNumber) else {
            showError("Escribe el código de 6 cifras que aparece en el dispositivo que ha creado la partida.")
            return
        }
        view.endEditing(true)
        
        if isInternet {
            let session = InternetSession(isHost: false, code: code)
            configure(session)
            session.startJoining()
            failIfNotInLobby(session, message: "No se ha podido entrar en la partida. Comprueba el código y la conexión a internet.")
        } else {
            let session = OnlineSession(isHost: false, code: code)
            configure(session)
            session.startJoining()
            failIfNotInLobby(session, message: "No se encuentra la partida. Comprueba el código y que estáis en la misma red Wi‑Fi.")
        }
        statusLabel.text = "Buscando la partida \(code)…"
    }
    
    /// Si en 15 segundos no se ha entrado en la sala (sin red, código equivocado...), avisamos.
    func failIfNotInLobby(_ session: GameSession, message: String) {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard let self, self.session === session, session.localPlayerName == nil else { return }
            self.showError(message)
        }
    }
    
    @IBAction func startClicked(_ sender: Any) {
        guard let session, session.isHost, session.lobbyPlayers.count >= 2 else { return }
        session.startGame()
        performSegue(withIdentifier: "goToOnlineGame", sender: nil)
    }
    
    // MARK: - Sesión
    
    func configure(_ session: GameSession) {
        self.session = session
        modeControl.isEnabled = false
        createButton.isEnabled = false
        joinButton.isEnabled = false
        codeTextField.isEnabled = false
        
        session.onLobbyChanged = { [weak self] in
            self?.updateLobby()
        }
        session.onConnectionLost = { [weak self] reason in
            self?.showError(reason)
        }
        // El primer estado de la partida que llega significa que el anfitrión ha empezado
        session.onMessage = { [weak self] message, _ in
            guard let self, message.type == .snapshot, let snapshot = message.snapshot, self.firstSnapshot == nil else { return }
            self.firstSnapshot = snapshot
            self.performSegue(withIdentifier: "goToOnlineGame", sender: nil)
        }
    }
    
    func updateLobby() {
        guard let session else { return }
        guard session.localPlayerName != nil else { return }
        
        let names = session.lobbyPlayers.map { name in
            name == session.localPlayerName ? "\(name) (tú)" : name
        }
        var text = "Jugadores (\(names.count)/\(OnlineSession.maxPlayers)):\n" + names.joined(separator: "\n")
        if session.isHost {
            codeLabel.text = session.code
            codeLabel.isHidden = false
            startButton.isHidden = false
            text += "\n\nComparte el código con los demás jugadores."
            startButton.isEnabled = session.lobbyPlayers.count >= 2
        } else {
            text += "\n\nEsperando a que el anfitrión empiece la partida…"
        }
        statusLabel.text = text
    }
    
    func showError(_ message: String) {
        session?.disconnect()
        resetLobby()
        let alert = UIAlertController(title: "Partida en red", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Aceptar", style: .default))
        present(alert, animated: true)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToOnlineGame", let session {
            let gameViewController = segue.destination as! GameViewController
            gameViewController.online = session
            if session.isHost {
                gameViewController.players = session.lobbyPlayers.map { name in
                    Player(name: name)
                }
                gameViewController.timeLimit = timeLimit
                gameViewController.remainingSeconds = timeLimit
                gameViewController.questionTimeLimit = questionTimeLimit
            } else {
                gameViewController.pendingSnapshot = firstSnapshot
            }
            // A partir de ahora es la pantalla de juego la que atiende los mensajes
            gameViewController.attachOnlineHandlers()
        }
    }
}

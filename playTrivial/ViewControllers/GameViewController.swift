//
//  GameViewController.swift
//  playTrivial
//
//  Created by Juanma García on 21/12/2026.
//

import UIKit

class GameViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    
    var players: [Player] = Player.randomPlayers(count: 1)
    var currentPlayerIndex = 0
    var currentQuestion: Question?
    var selectedAnswer: Int?
    
    // Límite de tiempo de la partida en segundos (nil = sin límite)
    var timeLimit: Int?
    var remainingSeconds: Int?
    var isTimeUp = false
    var timerTask: Task<Void, Never>?
    
    var currentPlayer: Player {
        return players[currentPlayerIndex]
    }
    
    @IBOutlet weak var categoryView: UIView!
    @IBOutlet weak var categoryImageView: UIImageView!
    @IBOutlet weak var categoryLabel: UILabel!
    @IBOutlet weak var questionLabel: UILabel!
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var rollDiceButton: UIButton!
    @IBOutlet weak var timerLabel: UILabel!
    
    // Indicador de quesitos: una vista por categoría (el tag coincide con el rawValue de Category)
    @IBOutlet var cheeseViews: [UIView]!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        tableView.dataSource = self
        tableView.delegate = self
        
        // Forma de cápsula (etiqueta) para diferenciarla del botón de tirar el dado
        categoryView.cornerConfiguration = .capsule()
        
        timerLabel.font = .monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
        
        // Los jugadores llegan desde la pantalla de selección (partida nueva o guardada)
        startTurn()
        updateTimerLabel()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startTimer()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // El reloj se para al salir de la pantalla (guardar, salir o pantalla final)
        stopTimer()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        for cheeseView in cheeseViews {
            cheeseView.roundAsCircle()
        }
    }
    
    func resetGame() {
        // Mismos jugadores, pero sin quesitos ni estadísticas
        players = players.map { player in
            Player(name: player.name)
        }
        currentPlayerIndex = 0
        remainingSeconds = timeLimit
        isTimeUp = false
        startTurn()
        updateTimerLabel()
    }
    
    /// Prepara la pantalla para que el jugador actual tire el dado.
    func startTurn() {
        currentQuestion = nil
        selectedAnswer = nil
        
        if players.count > 1 {
            navigationItem.title = "Turno de \(currentPlayer.name)"
            questionLabel.text = "\(currentPlayer.name), pulsa «Tirar dado» para obtener una categoría y una pregunta"
        } else {
            navigationItem.title = "Trivial"
            questionLabel.text = "Pulsa «Tirar dado» para obtener una categoría y una pregunta"
        }
        showCategory(nil)
        rollDiceButton.isEnabled = true
        
        tableView.reloadData()
        updateCheeses()
    }
    
    /// Pasa el turno al siguiente jugador (vuelve al primero después del último).
    func nextTurn() {
        currentPlayerIndex = (currentPlayerIndex + 1) % players.count
        startTurn()
    }
    
    /// Muestra la categoría actual como una etiqueta informativa (no pulsable).
    /// Sin categoría se ve como una etiqueta gris; con categoría se rellena con su color.
    func showCategory(_ category: Category?) {
        if let category {
            categoryView.backgroundColor = category.color
            categoryImageView.image = UIImage(systemName: category.icon)
            categoryImageView.tintColor = .white
            categoryLabel.text = category.name
            categoryLabel.textColor = .white
        } else {
            categoryView.backgroundColor = .tertiarySystemFill
            categoryImageView.image = UIImage(systemName: "questionmark.circle")
            categoryImageView.tintColor = .secondaryLabel
            categoryLabel.text = "Sin categoría"
            categoryLabel.textColor = .secondaryLabel
        }
    }
    
    /// Muestra los quesitos del jugador que tiene el turno.
    func updateCheeses() {
        for cheeseView in cheeseViews {
            let category = Category(rawValue: cheeseView.tag)!
            if currentPlayer.wonCategories.contains(category) {
                cheeseView.backgroundColor = category.color
                cheeseView.setBorder(width: 0, color: category.color)
            } else {
                cheeseView.backgroundColor = .clear
                cheeseView.setBorder(width: 2, color: category.color)
            }
        }
    }
    
    // MARK: - Actions
    
    @IBAction func rollDiceClicked(_ sender: Any) {
        let category = TrivialRepository.randomCategory()
        currentQuestion = TrivialRepository.randomQuestion(of: category)
        selectedAnswer = nil
        
        showCategory(category)
        questionLabel.text = currentQuestion?.text
        
        // No se puede volver a tirar hasta responder la pregunta
        rollDiceButton.isEnabled = false
        tableView.reloadData()
    }
    
    // MARK: - Tiempo de la partida
    
    func startTimer() {
        guard let remainingSeconds, remainingSeconds > 0, timerTask == nil else { return }
        // Tarea asíncrona que descuenta un segundo cada vez
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { return }
                self.timerTick()
            }
        }
    }
    
    func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }
    
    func timerTick() {
        guard let seconds = remainingSeconds else { return }
        remainingSeconds = max(seconds - 1, 0)
        updateTimerLabel()
        
        if remainingSeconds == 0 {
            stopTimer()
            isTimeUp = true
            rollDiceButton.isEnabled = false
            // Si hay una pregunta pendiente o una alerta abierta, se termina al cerrarla
            finishIfTimeIsUp()
        }
    }
    
    func updateTimerLabel() {
        guard let remainingSeconds else {
            timerLabel.isHidden = true
            return
        }
        timerLabel.isHidden = false
        timerLabel.text = String(format: "⏱ %d:%02d", remainingSeconds / 60, remainingSeconds % 60)
        // En el último minuto el reloj se pone en rojo
        timerLabel.textColor = remainingSeconds <= 60 ? .systemRed : .label
    }
    
    /// Termina la partida por tiempo si se ha agotado y no hay una pregunta ni una alerta pendiente.
    /// Devuelve true si la partida ha terminado.
    @discardableResult
    func finishIfTimeIsUp() -> Bool {
        let isQuestionPending = currentQuestion != nil && selectedAnswer == nil
        guard isTimeUp, !isQuestionPending, presentedViewController == nil else { return false }
        GameStorage.delete()
        performSegue(withIdentifier: "goToVictory", sender: nil)
        return true
    }
    
    /// Pregunta si guardar la partida antes de volver a la pantalla de selección de jugadores.
    @IBAction func exitClicked(_ sender: Any) {
        // Solo se puede guardar entre preguntas, para no esquivar una pregunta pendiente
        // (y no si ya se ha acabado el tiempo)
        let canSave = (currentQuestion == nil || selectedAnswer != nil) && !isTimeUp
        
        let alert = UIAlertController(
            title: "¿Salir de la partida?",
            message: canSave
                ? "Puedes guardar la partida para continuarla más tarde."
                : "Responde a la pregunta si quieres guardar la partida.",
            preferredStyle: .alert
        )
        if canSave {
            alert.addAction(UIAlertAction(title: "Guardar y salir", style: .default) { _ in
                GameStorage.save(SavedGame(
                    players: self.players,
                    currentPlayerIndex: self.currentPlayerIndex,
                    timeLimit: self.timeLimit,
                    remainingSeconds: self.remainingSeconds
                ))
                self.navigationController?.popToRootViewController(animated: true)
            })
        }
        alert.addAction(UIAlertAction(title: "Salir sin guardar", style: .destructive) { _ in
            GameStorage.delete()
            self.navigationController?.popToRootViewController(animated: true)
        })
        alert.addAction(UIAlertAction(title: "Seguir jugando", style: .cancel) { _ in
            self.finishIfTimeIsUp()
        })
        present(alert, animated: true)
    }
    
    func checkAnswer(_ index: Int) {
        guard let question = currentQuestion, selectedAnswer == nil else { return }
        
        selectedAnswer = index
        tableView.reloadData()
        
        let isCorrect = question.isCorrect(answer: index)
        players[currentPlayerIndex].stats.register(category: question.category, correct: isCorrect)
        
        let title: String
        var message: String
        if isCorrect {
            title = "¡Correcto! 🎉"
            if currentPlayer.wonCategories.contains(question.category) {
                message = "Ya tenías el quesito de \(question.category.name)."
            } else {
                players[currentPlayerIndex].wonCategories.insert(question.category)
                updateCheeses()
                message = "Has conseguido el quesito de \(question.category.name)."
            }
            if isTimeUp && !currentPlayer.hasWon {
                message += "\n\n⏰ Se acabó el tiempo."
            } else if players.count > 1 && !currentPlayer.hasWon {
                message += "\n\nSigue jugando \(currentPlayer.name)."
            }
        } else {
            title = "Incorrecto 😢"
            message = "La respuesta correcta era: \(question.answers[question.correctAnswer])."
            if isTimeUp {
                message += "\n\n⏰ Se acabó el tiempo."
            } else if players.count > 1 {
                let nextPlayer = players[(currentPlayerIndex + 1) % players.count]
                message += "\n\nTurno de \(nextPlayer.name)."
            }
        }
        
        // Si acierta sigue tirando; si falla, el turno pasa al siguiente jugador
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Continuar", style: .default) { _ in
            if self.currentPlayer.hasWon {
                GameStorage.delete()
                self.performSegue(withIdentifier: "goToVictory", sender: nil)
            } else if self.finishIfTimeIsUp() {
                return
            } else if isCorrect {
                self.rollDiceButton.isEnabled = true
            } else {
                self.nextTurn()
            }
        })
        present(alert, animated: true)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToVictory" {
            let victoryViewController = segue.destination as! VictoryViewController
            victoryViewController.players = players
            victoryViewController.isTimeUp = isTimeUp && !currentPlayer.hasWon
            victoryViewController.onPlayAgain = { [weak self] in
                self?.resetGame()
            }
        }
    }
    
    // MARK: - TableView
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return currentQuestion?.answers.count ?? 0
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Answer Cell", for: indexPath) as! AnswerViewCell
        let question = currentQuestion!
        let answer = question.answers[indexPath.row]
        
        // Una vez respondida, marcamos la correcta en verde y la elegida (si es errónea) en rojo
        var highlightColor: UIColor? = nil
        if let selectedAnswer {
            if question.isCorrect(answer: indexPath.row) {
                highlightColor = .systemGreen
            } else if indexPath.row == selectedAnswer {
                highlightColor = .systemRed
            }
        }
        cell.configure(with: answer, highlightColor: highlightColor)
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        checkAnswer(indexPath.row)
    }
}

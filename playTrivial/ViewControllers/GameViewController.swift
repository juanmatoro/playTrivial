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
    
    // Preguntas que ya le han salido a cada jugador (por nombre), para no repetírselas
    var askedQuestions: [String: Set<String>] = [:]
    
    // Límite de tiempo de la partida en segundos (nil = sin límite)
    var timeLimit: Int?
    var remainingSeconds: Int?
    var isTimeUp = false
    var timerTask: Task<Void, Never>?
    
    // Límite de tiempo para responder cada pregunta en segundos (nil = sin límite)
    var questionTimeLimit: Int?
    var questionRemainingSeconds: Int?
    
    var isQuestionPending: Bool {
        return currentQuestion != nil && selectedAnswer == nil
    }
    
    // Partida en red (nil = todos juegan en este dispositivo)
    var online: OnlineSession?
    var disconnectedPlayers: Set<String> = []
    var resultMessage: String?
    var lastAnswerWasCorrect = false
    var isFinished = false
    // Estado recibido antes de cargar la vista (invitados)
    var pendingSnapshot: GameSnapshot?
    
    var isOnline: Bool {
        return online != nil
    }
    
    // En la partida en red, solo el anfitrión ejecuta la lógica del juego
    var isHost: Bool {
        return online?.isHost ?? true
    }
    
    var isMyTurn: Bool {
        guard let online else { return true }
        return currentPlayer.name == online.localPlayerName
    }
    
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
    @IBOutlet weak var questionTimerLabel: UILabel!
    @IBOutlet weak var resultLabel: UILabel!
    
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
        questionTimerLabel.font = .monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
        
        if let online {
            navigationItem.prompt = "Eres \(online.localPlayerName ?? "")"
            attachOnlineHandlers()
        }
        
        if isHost {
            // Los jugadores llegan desde la pantalla de selección (partida nueva, guardada o en red)
            startTurn()
            updateTimerLabel()
        } else if let pendingSnapshot {
            apply(pendingSnapshot)
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startTimer()
        // En red, si la pantalla se bloquea mientras juega otro, iOS suspende la app y corta la conexión
        if isOnline {
            UIApplication.shared.isIdleTimerDisabled = true
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Los relojes se paran al salir de la pantalla (guardar, salir o pantalla final)
        stopTimer()
        UIApplication.shared.isIdleTimerDisabled = false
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
        questionRemainingSeconds = nil
        resultMessage = nil
        updateQuestionTimerLabel()
        
        if isOnline {
            questionLabel.text = waitingText()
        } else if players.count > 1 {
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
        syncOnline()
    }
    
    /// Pasa el turno al siguiente jugador (vuelve al primero después del último).
    /// En la partida en red se saltan los jugadores desconectados.
    func nextTurn() {
        for _ in 0..<players.count {
            currentPlayerIndex = (currentPlayerIndex + 1) % players.count
            if !disconnectedPlayers.contains(currentPlayer.name) {
                break
            }
        }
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
        if isOnline {
            // En la partida en red el mismo botón sirve para continuar tras ver el resultado
            guard isMyTurn else { return }
            if selectedAnswer != nil {
                isHost ? continueTurn() : online?.send(NetworkMessage(type: .continueTurn))
            } else if !isHost {
                online?.send(NetworkMessage(type: .rollDice))
            } else {
                rollDice()
            }
            return
        }
        rollDice()
    }
    
    func rollDice() {
        let category = TrivialRepository.randomCategory()
        currentQuestion = nextQuestion(of: category)
        selectedAnswer = nil
        
        showCategory(category)
        questionLabel.text = currentQuestion?.text
        
        // Empieza la cuenta atrás para responder
        questionRemainingSeconds = questionTimeLimit
        updateQuestionTimerLabel()
        
        // No se puede volver a tirar hasta responder la pregunta
        rollDiceButton.isEnabled = false
        tableView.reloadData()
        syncOnline()
    }
    
    /// Elige una pregunta de la categoría que el jugador actual todavía no haya visto.
    func nextQuestion(of category: Category) -> Question {
        var asked = askedQuestions[currentPlayer.name] ?? []
        // Si ya le han salido todas las de la categoría, empieza de nuevo con ellas
        let categoryTexts = Set(TrivialRepository.questions(of: category).map { $0.text })
        if categoryTexts.isSubset(of: asked) {
            asked.subtract(categoryTexts)
        }
        let question = TrivialRepository.randomQuestion(of: category, excluding: asked)
        asked.insert(question.text)
        askedQuestions[currentPlayer.name] = asked
        return question
    }
    
    // MARK: - Tiempo de la partida y de la pregunta
    
    func startTimer() {
        // En la partida en red los relojes solo corren en el anfitrión
        guard isHost, timeLimit != nil || questionTimeLimit != nil, timerTask == nil else { return }
        // Tarea asíncrona que descuenta un segundo cada vez (sirve para los dos relojes)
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
        questionTimerTick()
        
        guard let seconds = remainingSeconds, !isTimeUp else {
            syncOnline()
            return
        }
        remainingSeconds = max(seconds - 1, 0)
        updateTimerLabel()
        
        if remainingSeconds == 0 {
            isTimeUp = true
            rollDiceButton.isEnabled = false
            // Si hay una pregunta pendiente o una alerta abierta, se termina al cerrarla
            finishIfTimeIsUp()
        }
        syncOnline()
    }
    
    func questionTimerTick() {
        guard isQuestionPending, let seconds = questionRemainingSeconds else { return }
        questionRemainingSeconds = max(seconds - 1, 0)
        updateQuestionTimerLabel()
        
        // Si se agota, cuenta como fallo (esperando a que se cierre cualquier alerta abierta)
        if questionRemainingSeconds == 0 && presentedViewController == nil {
            checkAnswer(nil)
        }
    }
    
    func updateQuestionTimerLabel() {
        guard isQuestionPending, let questionRemainingSeconds else {
            questionTimerLabel.isHidden = true
            return
        }
        questionTimerLabel.isHidden = false
        questionTimerLabel.text = "⏳ \(questionRemainingSeconds) s"
        // En los últimos 10 segundos se pone en rojo
        questionTimerLabel.textColor = questionRemainingSeconds <= 10 ? .systemRed : .secondaryLabel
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
        guard isTimeUp, !isQuestionPending, presentedViewController == nil, !isFinished else { return false }
        // En red, si hay una pregunta en pantalla se termina cuando el jugador pulsa "Continuar"
        if isOnline && currentQuestion != nil {
            return false
        }
        endGame()
        return true
    }
    
    /// Termina la partida y muestra la pantalla final (en la partida en red, también a los invitados).
    func endGame() {
        if !isOnline {
            GameStorage.delete()
        }
        isFinished = true
        syncOnline()
        performSegue(withIdentifier: "goToVictory", sender: nil)
    }
    
    /// Pregunta si guardar la partida antes de volver a la pantalla de selección de jugadores.
    @IBAction func exitClicked(_ sender: Any) {
        if isOnline {
            exitOnlineGame()
            return
        }
        // Solo se puede guardar entre preguntas, para no esquivar una pregunta pendiente
        // (y no si ya se ha acabado el tiempo)
        let canSave = !isQuestionPending && !isTimeUp
        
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
                    remainingSeconds: self.remainingSeconds,
                    questionTimeLimit: self.questionTimeLimit,
                    askedQuestions: self.askedQuestions.mapValues { Array($0) }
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
    
    /// Comprueba la respuesta elegida. `nil` significa que se acabó el tiempo de la pregunta (cuenta como fallo).
    func checkAnswer(_ index: Int?) {
        guard let question = currentQuestion, selectedAnswer == nil else { return }
        
        // -1 marca la pregunta como respondida sin resaltar ninguna respuesta en rojo
        selectedAnswer = index ?? -1
        tableView.reloadData()
        updateQuestionTimerLabel()
        
        let isCorrect = index.map { question.isCorrect(answer: $0) } ?? false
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
            title = index == nil ? "⏳ ¡Tiempo agotado!" : "Incorrecto 😢"
            message = "La respuesta correcta era: \(question.answers[question.correctAnswer])."
            if isTimeUp {
                message += "\n\n⏰ Se acabó el tiempo."
            } else if players.count > 1 {
                let nextPlayer = players[(currentPlayerIndex + 1) % players.count]
                message += "\n\nTurno de \(nextPlayer.name)."
            }
        }
        
        if isOnline {
            // En red no hay alertas: el resultado se ve en la pantalla y el jugador pulsa "Continuar"
            lastAnswerWasCorrect = isCorrect
            resultMessage = onlineResultMessage(title: title, question: question, isCorrect: isCorrect)
            syncOnline()
            return
        }
        
        // Si acierta sigue tirando; si falla, el turno pasa al siguiente jugador
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Continuar", style: .default) { _ in
            if self.currentPlayer.hasWon {
                self.endGame()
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
            victoryViewController.isOnline = isOnline
            victoryViewController.onPlayAgain = { [weak self] in
                guard let self else { return }
                if self.isOnline {
                    // En red no se repite: se vuelve al inicio
                    self.online?.disconnect()
                    self.navigationController?.popToRootViewController(animated: false)
                } else {
                    self.resetGame()
                }
            }
        }
    }
    
    // MARK: - Partida en red
    
    func attachOnlineHandlers() {
        online?.onMessage = { [weak self] message, sender in
            self?.handleOnlineMessage(message, from: sender)
        }
        online?.onPeerDisconnected = { [weak self] name in
            self?.playerDisconnected(name)
        }
        online?.onConnectionLost = { [weak self] reason in
            self?.connectionLost(reason)
        }
    }
    
    func handleOnlineMessage(_ message: NetworkMessage, from sender: String?) {
        if isHost {
            // Solo se aceptan acciones del jugador que tiene el turno
            guard sender == currentPlayer.name, !isFinished else { return }
            switch message.type {
            case .rollDice:
                if currentQuestion == nil && !isTimeUp {
                    rollDice()
                }
            case .answer:
                if let index = message.index, isQuestionPending, currentQuestion?.answers.indices.contains(index) == true {
                    checkAnswer(index)
                }
            case .continueTurn:
                continueTurn()
            default:
                break
            }
        } else if message.type == .snapshot, let snapshot = message.snapshot {
            if isViewLoaded {
                apply(snapshot)
            } else {
                pendingSnapshot = snapshot
            }
        }
    }
    
    /// Anfitrión: tras ver el resultado, el jugador sigue (acierto) o pasa el turno (fallo).
    func continueTurn() {
        guard selectedAnswer != nil, !isFinished else { return }
        if currentPlayer.hasWon || isTimeUp {
            endGame()
        } else if lastAnswerWasCorrect {
            startTurn()
        } else {
            nextTurn()
        }
    }
    
    /// Anfitrión: un invitado se ha ido; se saltan sus turnos.
    func playerDisconnected(_ name: String) {
        disconnectedPlayers.insert(name)
        guard isViewLoaded else { return }
        if currentPlayer.name == name && !isFinished {
            nextTurn()
        } else {
            syncOnline()
        }
    }
    
    /// Invitado: el anfitrión ha cerrado la partida o se ha perdido la conexión.
    func connectionLost(_ reason: String) {
        guard !isFinished else { return }
        let alert = UIAlertController(title: "Partida terminada", message: reason, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Volver al inicio", style: .default) { _ in
            self.navigationController?.popToRootViewController(animated: true)
        })
        presentedViewController?.dismiss(animated: false)
        present(alert, animated: true)
    }
    
    func exitOnlineGame() {
        let alert = UIAlertController(
            title: "¿Salir de la partida en red?",
            message: isHost
                ? "La partida terminará para todos los jugadores."
                : "Dejarás la partida y se saltarán tus turnos.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Salir", style: .destructive) { _ in
            self.online?.disconnect()
            self.navigationController?.popToRootViewController(animated: true)
        })
        alert.addAction(UIAlertAction(title: "Seguir jugando", style: .cancel))
        present(alert, animated: true)
    }
    
    /// Texto del resultado que se muestra en la pantalla (el mismo formato que en Android).
    func onlineResultMessage(title: String, question: Question, isCorrect: Bool) -> String {
        var text = title
        if isCorrect {
            // El quesito ya se ha añadido: si había más aciertos en esa categoría, ya lo tenía
            let alreadyHad = currentPlayer.stats.stats(for: question.category).correct > 1
            text += alreadyHad
                ? " Ya tenías el quesito de \(question.category.name)."
                : " Has conseguido el quesito de \(question.category.name)."
        } else {
            text += " La respuesta correcta era: \(question.answers[question.correctAnswer])."
        }
        if isTimeUp {
            text += " ⏰ Se acabó el tiempo."
        }
        return text
    }
    
    /// Anfitrión: envía el estado de la partida a todos los invitados.
    func syncOnline() {
        guard let online, online.isHost else { return }
        render()
        online.broadcast(NetworkMessage(type: .snapshot, snapshot: makeSnapshot()))
    }
    
    func makeSnapshot() -> GameSnapshot {
        return GameSnapshot(
            players: players.map { player in
                GameSnapshot.PlayerState(player: player, disconnected: disconnectedPlayers.contains(player.name))
            },
            currentPlayerIndex: currentPlayerIndex,
            question: currentQuestion,
            selectedAnswer: selectedAnswer,
            remainingSeconds: remainingSeconds,
            questionRemainingSeconds: isQuestionPending ? questionRemainingSeconds : nil,
            isTimeUp: isTimeUp,
            resultMessage: resultMessage,
            isFinished: isFinished
        )
    }
    
    /// Invitado: aplica el estado recibido del anfitrión.
    func apply(_ snapshot: GameSnapshot) {
        players = snapshot.players.map { $0.player }
        disconnectedPlayers = Set(snapshot.players.filter { $0.disconnected }.map { $0.name })
        currentPlayerIndex = snapshot.currentPlayerIndex
        currentQuestion = snapshot.question
        selectedAnswer = snapshot.selectedAnswer
        remainingSeconds = snapshot.remainingSeconds
        questionRemainingSeconds = snapshot.questionRemainingSeconds
        isTimeUp = snapshot.isTimeUp
        resultMessage = snapshot.resultMessage
        render()
        
        if snapshot.isFinished && !isFinished {
            isFinished = true
            presentedViewController?.dismiss(animated: false)
            performSegue(withIdentifier: "goToVictory", sender: nil)
        }
    }
    
    /// Pinta toda la pantalla a partir del estado actual (partida en red).
    func render() {
        navigationItem.title = isMyTurn ? "Tu turno" : "Turno de \(currentPlayer.name)"
        if let question = currentQuestion {
            showCategory(question.category)
            questionLabel.text = question.text
        } else {
            showCategory(nil)
            questionLabel.text = waitingText()
        }
        tableView.reloadData()
        updateCheeses()
        updateTimerLabel()
        updateQuestionTimerLabel()
        
        // En los demás dispositivos se indica de quién es el resultado
        if let resultMessage {
            resultLabel.text = isMyTurn ? resultMessage : "\(currentPlayer.name): \(resultMessage)"
        }
        resultLabel.isHidden = resultMessage == nil
        
        // El botón principal sirve para tirar el dado o para continuar tras el resultado
        if selectedAnswer != nil && !isFinished {
            rollDiceButton.configuration?.title = isMyTurn ? "Continuar" : "Esperando a \(currentPlayer.name)"
            rollDiceButton.configuration?.image = UIImage(systemName: "arrow.right.circle.fill")
            rollDiceButton.isEnabled = isMyTurn
        } else {
            rollDiceButton.configuration?.title = isMyTurn ? "Tirar dado" : "Esperando a \(currentPlayer.name)"
            rollDiceButton.configuration?.image = UIImage(systemName: "dice.fill")
            rollDiceButton.isEnabled = isMyTurn && currentQuestion == nil && !isTimeUp && !isFinished
        }
    }
    
    func waitingText() -> String {
        if isMyTurn {
            return "Pulsa «Tirar dado» para obtener una categoría y una pregunta"
        }
        return "Esperando a que \(currentPlayer.name) tire el dado"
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
        guard isMyTurn, isQuestionPending else { return }
        if isHost {
            checkAnswer(indexPath.row)
        } else {
            online?.send(NetworkMessage(type: .answer, index: indexPath.row))
        }
    }
}

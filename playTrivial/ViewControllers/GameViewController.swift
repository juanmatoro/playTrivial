//
//  GameViewController.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import UIKit

class GameViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    
    var currentQuestion: Question?
    var selectedAnswer: Int?
    var wonCategories: Set<Category> = []
    
    @IBOutlet weak var categoryView: UIView!
    @IBOutlet weak var categoryImageView: UIImageView!
    @IBOutlet weak var categoryLabel: UILabel!
    @IBOutlet weak var questionLabel: UILabel!
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var rollDiceButton: UIButton!
    
    // Indicador de quesitos: una vista por categoría (el tag coincide con el rawValue de Category)
    @IBOutlet var cheeseViews: [UIView]!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        tableView.dataSource = self
        tableView.delegate = self
        
        categoryView.roundCorners(radius: 16)
        
        resetGame()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        for cheeseView in cheeseViews {
            cheeseView.roundAsCircle()
        }
    }
    
    func resetGame() {
        wonCategories = []
        currentQuestion = nil
        selectedAnswer = nil
        
        categoryView.backgroundColor = .systemGray
        categoryImageView.image = UIImage(systemName: "dice.fill")
        categoryLabel.text = "Tira el dado"
        questionLabel.text = "Pulsa el botón para obtener una categoría y una pregunta"
        rollDiceButton.isEnabled = true
        
        tableView.reloadData()
        updateCheeses()
    }
    
    func updateCheeses() {
        for cheeseView in cheeseViews {
            let category = Category(rawValue: cheeseView.tag)!
            if wonCategories.contains(category) {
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
        
        categoryView.backgroundColor = category.color
        categoryImageView.image = UIImage(systemName: category.icon)
        categoryLabel.text = category.name
        questionLabel.text = currentQuestion?.text
        
        // No se puede volver a tirar hasta responder la pregunta
        rollDiceButton.isEnabled = false
        tableView.reloadData()
    }
    
    func checkAnswer(_ index: Int) {
        guard let question = currentQuestion, selectedAnswer == nil else { return }
        
        selectedAnswer = index
        tableView.reloadData()
        
        let title: String
        let message: String
        if question.isCorrect(answer: index) {
            title = "¡Correcto! 🎉"
            if wonCategories.contains(question.category) {
                message = "Ya tenías el quesito de \(question.category.name)."
            } else {
                wonCategories.insert(question.category)
                updateCheeses()
                message = "Has conseguido el quesito de \(question.category.name)."
            }
        } else {
            title = "Incorrecto 😢"
            message = "La respuesta correcta era: \(question.answers[question.correctAnswer])."
        }
        
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Continuar", style: .default) { _ in
            if self.wonCategories.count == Category.allCases.count {
                self.performSegue(withIdentifier: "goToVictory", sender: nil)
            } else {
                self.rollDiceButton.isEnabled = true
            }
        })
        present(alert, animated: true)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToVictory" {
            let victoryViewController = segue.destination as! VictoryViewController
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

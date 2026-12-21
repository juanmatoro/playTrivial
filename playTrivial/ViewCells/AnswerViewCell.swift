//
//  AnswerViewCell.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import UIKit

class AnswerViewCell: UITableViewCell {
    
    @IBOutlet weak var cardView: UIView!
    @IBOutlet weak var answerLabel: UILabel!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        selectionStyle = .none
        
        cardView
            .roundCorners(radius: 16)
            .setBorder(width: 1, color: .lightGray)
    }
    
    /// Configura la celda con el texto de la respuesta.
    /// - Parameter highlightColor: color de fondo para marcar si la respuesta es correcta o incorrecta (nil si aún no se ha respondido).
    func configure(with answer: String, highlightColor: UIColor? = nil) {
        answerLabel.text = answer
        cardView.backgroundColor = highlightColor ?? .systemBackground
        answerLabel.textColor = highlightColor == nil ? .label : .white
    }
}

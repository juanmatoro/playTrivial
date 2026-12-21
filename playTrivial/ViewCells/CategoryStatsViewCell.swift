//
//  CategoryStatsViewCell.swift
//  playTrivial
//
//  Created by Turno Mananas on 21/12/2026.
//

import UIKit

class CategoryStatsViewCell: UITableViewCell {
    
    @IBOutlet weak var cardView: UIView!
    @IBOutlet weak var colorView: UIView!
    @IBOutlet weak var categoryLabel: UILabel!
    @IBOutlet weak var correctLabel: UILabel!
    @IBOutlet weak var wrongLabel: UILabel!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        selectionStyle = .none
        
        cardView
            .roundCorners(radius: 16)
            .setBorder(width: 1, color: .lightGray)
        
        colorView.cornerConfiguration = .capsule()
    }
    
    func configure(with category: Category, stats: CategoryStats) {
        colorView.backgroundColor = category.color
        categoryLabel.text = category.name
        correctLabel.text = "✓ \(stats.correct)"
        wrongLabel.text = "✗ \(stats.wrong)"
    }
}

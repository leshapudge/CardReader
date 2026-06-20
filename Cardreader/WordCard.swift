//
//  WordCard.swift
//  Cardreader
//
//  Created by леша on 15.05.2026.
//

import Foundation

enum MasteryLevel: String, Codable, CaseIterable {
    case new
    case practicing
    case mastered

    static let familiarThreshold = 3
    static let masteredThreshold = 6

    static func level(for correctCount: Int) -> MasteryLevel {
        switch correctCount {
        case MasteryLevel.masteredThreshold...:
            return .mastered
        case MasteryLevel.familiarThreshold..<MasteryLevel.masteredThreshold:
            return .practicing
        default:
            return .new
        }
    }

    var title: String {
        switch self {
        case .new: "New"
        case .practicing: "Practicing"
        case .mastered: "Mastered"
        }
    }

    /// Higher weight = appears more often in a learning session.
    var deckWeight: Int {
        switch self {
        case .new: 3
        case .practicing: 2
        case .mastered: 1
        }
    }
}

struct WordCard: Identifiable, Codable, Equatable {
    let id: UUID
    var word: String
    var translation: String
    var correctCount: Int

    var masteryLevel: MasteryLevel {
        MasteryLevel.level(for: correctCount)
    }

    init(
        id: UUID = UUID(),
        word: String,
        translation: String,
        correctCount: Int = 0
    ) {
        self.id = id
        self.word = word
        self.translation = translation
        self.correctCount = correctCount
    }

    enum CodingKeys: String, CodingKey {
        case id, word, translation, correctCount
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        word = try container.decode(String.self, forKey: .word)
        translation = try container.decode(String.self, forKey: .translation)
        correctCount = try container.decodeIfPresent(Int.self, forKey: .correctCount) ?? 0
    }
}

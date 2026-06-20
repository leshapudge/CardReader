//
//  WordStore.swift
//  Cardreader
//
//  Created by леша on 15.05.2026.
//

import Foundation

@MainActor
@Observable
final class WordStore {
    private(set) var cards: [WordCard] = []
    private(set) var displayCards: [WordCard] = []

    private let storageKey = "wordCards"

    init() {
        Task { await loadFromDisk() }
    }

    var cardCount: Int { cards.count }

    func add(word: String, translation: String) {
        cards.append(WordCard(word: word, translation: translation))
        rebuildDisplayCards()
        saveInBackground()
    }

    func delete(id: UUID) {
        cards.removeAll { $0.id == id }
        rebuildDisplayCards()
        saveInBackground()
    }

    func delete(at offsets: IndexSet) {
        let ids = offsets.map { cards[$0].id }
        cards.removeAll { ids.contains($0.id) }
        rebuildDisplayCards()
        saveInBackground()
    }

    func recordCorrectAnswer(for id: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return }
        cards[index].correctCount += 1
        rebuildDisplayCards()
        saveInBackground()
    }

    func card(id: UUID) -> WordCard? {
        cards.first { $0.id == id }
    }

    func weightedLearningDeck() -> [WordCard] {
        guard !cards.isEmpty else { return [] }

        return cards.sorted {
            weightedSortKey(for: $0) < weightedSortKey(for: $1)
        }
    }

    func loadFromDisk() async {
        let decoded = await Self.decodeCards(storageKey: storageKey)
        cards = decoded
        rebuildDisplayCards()
    }

    private func rebuildDisplayCards() {
        displayCards = Self.sortedForDisplay(cards)
    }

    private static func sortedForDisplay(_ cards: [WordCard]) -> [WordCard] {
        cards.sorted {
            let w0 = $0.masteryLevel.deckWeight, w1 = $1.masteryLevel.deckWeight
            return w0 != w1 ? w0 < w1 : $0.correctCount > $1.correctCount
        }
    }

    private nonisolated static func decodeCards(storageKey: String) async -> [WordCard] {
        await Task.detached(priority: .userInitiated) {
            guard let data = UserDefaults.standard.data(forKey: storageKey),
                  let decoded = try? JSONDecoder().decode([WordCard].self, from: data)
            else { return [] }
            return decoded
        }.value
    }

    private func weightedSortKey(for card: WordCard) -> Double {
        let weight = Double(card.masteryLevel.deckWeight)
        return Double.random(in: 0...1) / weight
    }

    private func saveInBackground() {
        let snapshot = cards
        let key = storageKey
        Task.detached(priority: .utility) {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

//
//  StatisticsManager.swift
//  Cardreader
//
//  Aggregates outcomes into round summaries (presentation-neutral payloads).
//

import Foundation

enum StatisticsManager {

    static func payload(
        roundIndex: Int,
        stageTitle: String,
        batchNumber: Int,
        outcomes: [QuestionOutcome]
    ) -> RoundStatisticsPayload {
        let total = outcomes.count
        let correct = outcomes.filter(\.wasCorrect).count
        let wrongIds = Set(outcomes.filter { !$0.wasCorrect }.map(\.wordId))
        return RoundStatisticsPayload(
            roundIndex: roundIndex,
            stageTitle: stageTitle,
            batchNumber: batchNumber,
            totalQuestions: total,
            correctCount: correct,
            wrongWordIds: wrongIds
        )
    }

    /// Sorted cards user missed (for summary list).
    static func wrongWordsList(ids: Set<UUID>, in deck: [WordCard]) -> [WordCard] {
        deck.filter { ids.contains($0.id) }
    }
}

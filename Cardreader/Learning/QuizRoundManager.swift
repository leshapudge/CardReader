//
//  QuizRoundManager.swift
//  Cardreader
//
//  Owns one Learn round: ordered questions, outcomes, and wrong-word detection.
//

import Foundation

/// How many words per batch in a single round.
let learnBatchSize = 5

@MainActor
@Observable
final class QuizRoundManager {
    let roundIndex: Int
    let stageTitle: String
    let batchNumber: Int
    let questions: [LearnQuestion]
    /// Parallel to questions; nil = not answered yet.
    private(set) var answeredCorrectly: [Bool?]

    init(roundIndex: Int, stageTitle: String, batchNumber: Int, questions: [LearnQuestion]) {
        self.roundIndex = roundIndex
        self.stageTitle = stageTitle
        self.batchNumber = batchNumber
        self.questions = questions
        self.answeredCorrectly = Array(repeating: nil, count: questions.count)
    }

    func outcome(at index: Int) -> Bool? {
        guard index >= 0, index < answeredCorrectly.count else { return nil }
        return answeredCorrectly[index]
    }

    func outcomesCompleted() -> [QuestionOutcome] {
        zip(questions, answeredCorrectly).compactMap { q, c in
            guard let c else { return nil }
            return QuestionOutcome(questionId: q.id, wordId: q.wordId, wasCorrect: c)
        }
    }

    var wrongWordIdsThisRound: Set<UUID> {
        Set(outcomesCompleted().filter { !$0.wasCorrect }.map(\.wordId))
    }

    func recordAnswer(at index: Int, correct: Bool) {
        guard index >= 0, index < questions.count, answeredCorrectly[index] == nil else { return }
        answeredCorrectly[index] = correct
    }

    func statisticsPayload() -> RoundStatisticsPayload {
        StatisticsManager.payload(
            roundIndex: roundIndex,
            stageTitle: stageTitle,
            batchNumber: batchNumber,
            outcomes: outcomesCompleted()
        )
    }
}

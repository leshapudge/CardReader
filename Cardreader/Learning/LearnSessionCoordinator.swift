//
//  LearnSessionCoordinator.swift
//  Cardreader
//

import Foundation

enum LearnSessionPhase: Equatable {
    case activeQuestion
    case roundSummary(payload: RoundStatisticsPayload, wrongCards: [WordCard])
    case finishedPerfect
}

@MainActor
@Observable
final class LearnSessionCoordinator {
    let moduleWords: [WordCard]
    private(set) var progressTracker: ProgressTracker
    private(set) var roundManager: QuizRoundManager?
    private(set) var phase: LearnSessionPhase = .activeQuestion

    var onWordAnsweredCorrectly: ((UUID) -> Void)?

    private var batchIndex: Int = 0
    private var roundLevel: Int = 1
    /// Accumulated wrong-word IDs; mixed into future rounds instead of retried immediately.
    private var wrongWordCarryover: [UUID] = []
    private var nextRoundIndex: Int = 1
    private var moduleBatches: [[WordCard]]
    /// IDs of words actually used in the current round (base batch + mixed-in carryover).
    private var currentRoundWordIds: Set<UUID> = []
    /// Number of original batches (used for progress fraction).
    private let originalBatchCount: Int

    // MARK: - Init

    init(moduleWords: [WordCard],
         progressTracker: ProgressTracker,
         resumeFromSave: Bool = true,
         onWordAnsweredCorrectly: ((UUID) -> Void)? = nil) {
        self.moduleWords = moduleWords
        self.onWordAnsweredCorrectly = onWordAnsweredCorrectly
        self.progressTracker = progressTracker

        if resumeFromSave,
           let saved = progressTracker.loadSavedSession(),
           !saved.batchWordIdGroups.isEmpty {
            let batches = saved.batchWordIdGroups.map { ids in
                ids.compactMap { id in moduleWords.first(where: { $0.id == id }) }
            }.filter { !$0.isEmpty }
            self.moduleBatches       = batches
            self.originalBatchCount  = batches.count
            self.batchIndex          = min(saved.batchIndex, max(0, batches.count - 1))
            self.roundLevel          = max(1, saved.roundLevel)
            self.wrongWordCarryover  = saved.wrongWordCarryover
            self.nextRoundIndex      = max(1, saved.nextRoundIndex)
        } else {
            let shuffled = moduleWords.shuffled()
            let batches = stride(from: 0, to: shuffled.count, by: learnBatchSize).map {
                Array(shuffled[$0..<min($0 + learnBatchSize, shuffled.count)])
            }
            self.moduleBatches      = batches
            self.originalBatchCount = batches.count
        }

        startRound()
    }

    // MARK: - Public

    var totalBatchCount: Int { moduleBatches.count }

    func completeCurrentRound() {
        guard let manager = roundManager else { return }

        let payload = manager.statisticsPayload()
        let wrongCards = StatisticsManager.wrongWordsList(ids: payload.wrongWordIds, in: moduleWords)

        try? progressTracker.applyRoundFinished(
            roundAccuracyPercent: payload.accuracyPercent,
            roundQuestionsCount: payload.totalQuestions
        )

        // Update carryover: remove words answered correctly this round, add newly wrong ones.
        wrongWordCarryover.removeAll {
            currentRoundWordIds.contains($0) && !payload.wrongWordIds.contains($0)
        }
        for id in payload.wrongWordIds where !wrongWordCarryover.contains(id) {
            wrongWordCarryover.append(id)
        }

        // Credit mastery for correct answers
        let correctIds = currentRoundWordIds.filter { !payload.wrongWordIds.contains($0) }
        correctIds.forEach { onWordAnsweredCorrectly?($0) }

        // Always advance — no retry rounds
        roundLevel += 1
        if roundLevel > 4 {
            batchIndex += 1
            roundLevel = 1

            // If all original batches are done but there are still wrong words,
            // append them as a new batch so they get a full pass.
            if batchIndex >= moduleBatches.count && !wrongWordCarryover.isEmpty {
                let remainingWords = wrongWordCarryover
                    .compactMap { id in moduleWords.first(where: { $0.id == id }) }
                let extraBatches = stride(from: 0, to: remainingWords.count, by: learnBatchSize).map {
                    Array(remainingWords[$0..<min($0 + learnBatchSize, remainingWords.count)])
                }
                moduleBatches.append(contentsOf: extraBatches)
            }
        }

        saveSession()

        if batchIndex >= moduleBatches.count {
            // All done
            progressTracker.clearSavedSession()
            try? progressTracker.markWordsLearnedFromSession(
                wordIds: Set(moduleWords.map(\.id))
            )
            roundManager = nil
            phase = .roundSummary(payload: payload, wrongCards: wrongCards)
            return
        }

        phase = .roundSummary(payload: payload, wrongCards: wrongCards)
    }

    func continueAfterSummary() {
        guard case .roundSummary = phase else { return }
        if batchIndex >= moduleBatches.count {
            phase = .finishedPerfect
            return
        }
        startRound()
    }

    func sessionProgressFraction() -> Double {
        let total = Double(originalBatchCount * 4)
        guard total > 0 else { return 1 }
        let done = Double(min(batchIndex, originalBatchCount) * 4) + Double(max(roundLevel - 1, 0))
        return min(done / total, 1)
    }

    func moduleProgressFraction() -> Double {
        progressTracker.moduleCompletionFraction(totalCards: moduleWords.count)
    }

    // MARK: - Private

    private func startRound() {
        let words = wordsForCurrentRound()
        guard !words.isEmpty else {
            phase = .finishedPerfect
            progressTracker.clearSavedSession()
            return
        }

        currentRoundWordIds = Set(words.map(\.id))

        let questions = buildQuestions(for: words, level: roundLevel)
        guard !questions.isEmpty else {
            phase = .finishedPerfect
            progressTracker.clearSavedSession()
            return
        }

        roundManager = QuizRoundManager(
            roundIndex: nextRoundIndex,
            stageTitle: stageTitle(for: roundLevel),
            batchNumber: batchIndex + 1,
            questions: questions
        )
        nextRoundIndex += 1
        phase = .activeQuestion
    }

    /// Current batch words + up to 2 carryover wrong words for reinforcement.
    private func wordsForCurrentRound() -> [WordCard] {
        guard batchIndex < moduleBatches.count else { return [] }
        let base = moduleBatches[batchIndex]
        let baseIds = Set(base.map(\.id))

        // Pick carryover words not already in this batch (max 2)
        let mixIn = wrongWordCarryover
            .filter { !baseIds.contains($0) }
            .prefix(2)
            .compactMap { id in moduleWords.first(where: { $0.id == id }) }

        return base + Array(mixIn)
    }

    private func stageTitle(for level: Int) -> String {
        switch level {
        case 1: return "Multiple choice"
        case 2: return "Both directions"
        case 3: return "Start typing"
        default: return "Full practice"
        }
    }

    private func buildQuestions(for words: [WordCard], level: Int) -> [LearnQuestion] {
        var questions: [LearnQuestion] = []

        questions += QuestionGenerator.multipleChoiceQuestions(
            for: words, direction: .englishToTranslation, modulePool: moduleWords)

        if level >= 2 {
            questions += QuestionGenerator.multipleChoiceQuestions(
                for: words, direction: .translationToEnglish, modulePool: moduleWords)
        }
        if level >= 3 {
            questions += QuestionGenerator.typedQuestions(
                for: words, direction: .englishToTranslation)
        }
        if level >= 4 {
            questions += QuestionGenerator.typedQuestions(
                for: words, direction: .translationToEnglish)
        }

        return deduplicateConsecutive(questions.shuffled())
    }

    private func deduplicateConsecutive(_ input: [LearnQuestion]) -> [LearnQuestion] {
        var result: [LearnQuestion] = []
        var remaining = input
        while !remaining.isEmpty {
            let lastId = result.last?.wordId
            if let idx = remaining.firstIndex(where: { $0.wordId != lastId }) {
                result.append(remaining.remove(at: idx))
            } else {
                result.append(contentsOf: remaining)
                break
            }
        }
        return result
    }

    private func saveSession() {
        let state = LearnSessionState(
            batchWordIdGroups: moduleBatches.map { $0.map(\.id) },
            batchIndex: batchIndex,
            roundLevel: roundLevel,
            wrongWordCarryover: wrongWordCarryover,
            nextRoundIndex: nextRoundIndex,
            savedAt: Date()
        )
        progressTracker.saveSession(state)
    }
}

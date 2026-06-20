//
//  LearningQuizModels.swift
//  Cardreader
//
//  Domain models for Learn-style quiz flows (sync-ready identifiers).
//

import Foundation

/// Stable module identifier for persistence and future cloud sync.
struct LearningModuleID: Hashable, Codable, Sendable {
    var rawValue: String

    static let `default` = LearningModuleID(rawValue: "main-deck")
}

enum PromptDirection: String, Codable, CaseIterable, Sendable {
    /// Show English word; user picks/types translation.
    case englishToTranslation
    /// Show translation; user picks/types English word.
    case translationToEnglish

    var title: String {
        switch self {
        case .englishToTranslation: "EN → Translation"
        case .translationToEnglish: "Translation → EN"
        }
    }
}

enum LearnExerciseKind: String, Codable, Sendable {
    case multipleChoice
    case typedAnswer
}

enum LearnQuestion: Identifiable, Equatable, Sendable {
    case multipleChoice(MultipleChoicePrompt)
    case typedAnswer(TypedAnswerPrompt)

    var id: UUID {
        switch self {
        case .multipleChoice(let p): return p.id
        case .typedAnswer(let p): return p.id
        }
    }

    var wordId: UUID {
        switch self {
        case .multipleChoice(let p): return p.wordId
        case .typedAnswer(let p): return p.wordId
        }
    }

    var exerciseKind: LearnExerciseKind {
        switch self {
        case .multipleChoice: return .multipleChoice
        case .typedAnswer: return .typedAnswer
        }
    }

    var direction: PromptDirection {
        switch self {
        case .multipleChoice(let p): return p.direction
        case .typedAnswer(let p): return p.direction
        }
    }
}

struct MultipleChoicePrompt: Identifiable, Equatable, Sendable {
    let id: UUID
    let wordId: UUID
    let direction: PromptDirection
    /// Text shown above choices / typed field.
    let promptText: String
    /// Four choices including exactly one correct label for UI.
    let choices: [String]
    let correctChoice: String
}

struct TypedAnswerPrompt: Identifiable, Equatable, Sendable {
    let id: UUID
    let wordId: UUID
    let direction: PromptDirection
    let promptText: String
    /// Normalized acceptable variants (lowercased, trimmed).
    let acceptableAnswersNormalized: Set<String>
    /// Human-readable canonical answer for feedback.
    let displayedCorrectAnswer: String
}

enum AnswerRevealState: Equatable, Sendable {
    case idle
    case revealed(isCorrect: Bool)
}

struct QuestionOutcome: Equatable, Sendable {
    let questionId: UUID
    let wordId: UUID
    let wasCorrect: Bool
}

/// Persisted between app launches so the user can resume a Learn session.
struct LearnSessionState: Codable, Sendable {
    var batchWordIdGroups: [[UUID]]
    var batchIndex: Int
    var roundLevel: Int
    /// Wrong words carried forward — mixed into upcoming rounds instead of retried immediately.
    var wrongWordCarryover: [UUID]
    var nextRoundIndex: Int
    var savedAt: Date
}

struct RoundStatisticsPayload: Equatable, Sendable {
    let roundIndex: Int
    let stageTitle: String
    let batchNumber: Int
    let totalQuestions: Int
    let correctCount: Int

    var incorrectCount: Int {
        totalQuestions - correctCount
    }

    var accuracyPercent: Double {
        guard totalQuestions > 0 else { return 100 }
        return Double(correctCount) / Double(totalQuestions) * 100
    }

    let wrongWordIds: Set<UUID>
}

//
//  QuestionGenerator.swift
//  Cardreader
//
//  Builds quiz questions from deck content (pure, testable).
//

import Foundation

enum QuestionGenerator {

    private static let mcChoiceCount = 4

    /// Multiple choice: one correct + distractors from other cards in the module.
    static func multipleChoiceQuestions(
        for words: [WordCard],
        direction: PromptDirection,
        modulePool: [WordCard]
    ) -> [LearnQuestion] {
        let shuffledWords = words.shuffled()
        return shuffledWords.compactMap { word -> LearnQuestion? in
            guard let mc = makeMultipleChoice(
                word: word,
                direction: direction,
                modulePool: modulePool
            ) else { return nil }
            return .multipleChoice(mc)
        }
    }

    /// Typed answer with synonym splitting on "/", ",", ";".
    static func typedQuestions(
        for words: [WordCard],
        direction: PromptDirection
    ) -> [LearnQuestion] {
        words.shuffled().map { word in
            .typedAnswer(makeTypedPrompt(word: word, direction: direction))
        }
    }

    // MARK: - MC

    private static func makeMultipleChoice(
        word: WordCard,
        direction: PromptDirection,
        modulePool: [WordCard]
    ) -> MultipleChoicePrompt? {
        let promptText: String
        let correct: String
        switch direction {
        case .englishToTranslation:
            promptText = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
            correct = primaryTranslationDisplay(word.translation)
        case .translationToEnglish:
            promptText = primaryTranslationDisplay(word.translation)
            correct = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let distractorPool: [String] = modulePool
            .filter { $0.id != word.id }
            .flatMap { other -> [String] in
                switch direction {
                case .englishToTranslation:
                    return splitSynonyms(other.translation).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                case .translationToEnglish:
                    return [other.word.trimmingCharacters(in: .whitespacesAndNewlines)]
                }
            }
            .filter { !$0.isEmpty && $0.caseInsensitiveCompare(correct) != .orderedSame }

        var distractors = Array(Set(distractorPool)).shuffled()
        if distractors.count < mcChoiceCount - 1 {
            let fallbacks = fallbackDistractors(for: direction, excluding: correct)
            for f in fallbacks where distractors.count < mcChoiceCount - 1 {
                if !distractors.contains(where: { $0.caseInsensitiveCompare(f) == .orderedSame }) {
                    distractors.append(f)
                }
            }
        }

        distractors = Array(distractors.prefix(mcChoiceCount - 1))
        while distractors.count < mcChoiceCount - 1 {
            distractors.append(String.uniquePlaceholder(index: distractors.count))
        }

        var choices = distractors + [correct]
        choices.shuffle()

        return MultipleChoicePrompt(
            id: UUID(),
            wordId: word.id,
            direction: direction,
            promptText: promptText,
            choices: choices,
            correctChoice: correct
        )
    }

    private static func fallbackDistractors(for direction: PromptDirection, excluding correct: String) -> [String] {
        let pool: [String]
        switch direction {
        case .englishToTranslation:
            pool = ["...", "не знаю", "пусто", "вариант"]
        case .translationToEnglish:
            pool = ["...", "unknown", "none", "guess"]
        }
        return pool.filter { $0.caseInsensitiveCompare(correct) != .orderedSame }
    }

    // MARK: - Typed

    private static func makeTypedPrompt(word: WordCard, direction: PromptDirection) -> TypedAnswerPrompt {
        let promptText: String
        let displayed: String
        let normalized: Set<String>

        switch direction {
        case .englishToTranslation:
            promptText = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
            displayed = primaryTranslationDisplay(word.translation)
            normalized = normalizedSynonyms(from: word.translation)
        case .translationToEnglish:
            promptText = primaryTranslationDisplay(word.translation)
            displayed = word.word.trimmingCharacters(in: .whitespacesAndNewlines)
            normalized = Set([
                LearningAnswerNormalizer.normalize(word.word)
            ].filter { !$0.isEmpty })
        }

        return TypedAnswerPrompt(
            id: UUID(),
            wordId: word.id,
            direction: direction,
            promptText: promptText,
            acceptableAnswersNormalized: normalized,
            displayedCorrectAnswer: displayed
        )
    }

    // MARK: - Synonyms / display

    static func primaryTranslationDisplay(_ translation: String) -> String {
        splitSynonyms(translation).first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? translation
    }

    static func splitSynonyms(_ translation: String) -> [String] {
        translation
            .split(whereSeparator: { "/;,|".contains($0) })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func normalizedSynonyms(from translation: String) -> Set<String> {
        Set(splitSynonyms(translation).map { LearningAnswerNormalizer.normalize($0) }.filter { !$0.isEmpty })
    }
}

enum LearningAnswerNormalizer {
    static func normalize(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func matches(userInput: String, acceptable: Set<String>) -> Bool {
        let u = normalize(userInput)
        guard !u.isEmpty else { return false }
        return acceptable.contains(u)
    }
}

private extension String {
    static func uniquePlaceholder(index: Int) -> String {
        "…\(index)"
    }
}

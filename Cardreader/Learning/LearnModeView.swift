//
//  LearnModeView.swift
//  Cardreader
//

import SwiftUI

struct LearnModeView: View {
    let deck: [WordCard]
    let tracker: ProgressTracker

    @Environment(WordStore.self) private var store
    @State private var sessionDecision: SessionDecision?

    private enum SessionDecision { case resume, fresh }

    private var deckFingerprint: String {
        deck.map(\.id.uuidString).sorted().joined()
    }

    var body: some View {
        Group {
            if deck.isEmpty {
                ContentUnavailableView(
                    "No words",
                    systemImage: "text.book.closed",
                    description: Text("Add words before Learn.")
                )
            } else if tracker.hasSavedSession && sessionDecision == nil {
                resumeDecisionView
            } else {
                // Either no saved session (sessionDecision == nil is fine) or user chose
                LearnModeSessionHost(
                    deck: deck,
                    tracker: tracker,
                    resumeFromSave: sessionDecision == .resume,
                    store: store
                )
                .id(deckFingerprint + String(describing: sessionDecision))
            }
        }
        .navigationTitle("Learn")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(.systemGroupedBackground))
    }

    private var resumeDecisionView: some View {
        VStack(spacing: 32) {
            Spacer()

            Image(systemName: "bookmark.fill")
                .font(.system(size: 52))
                .foregroundStyle(.orange)

            VStack(spacing: 12) {
                Text("Unfinished Session")
                    .font(.title.weight(.bold))

                Text("You left a learning session in progress. Pick up where you stopped, or start fresh.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            VStack(spacing: 14) {
                Button("Continue Session") {
                    sessionDecision = .resume
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)

                Button("Start Over") {
                    tracker.clearSavedSession()
                    sessionDecision = .fresh
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            }

            Spacer()
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct LearnModeSessionHost: View {
    let deck: [WordCard]
    let tracker: ProgressTracker
    let resumeFromSave: Bool
    let store: WordStore

    @Environment(\.dismiss) private var dismiss
    @State private var coordinator: LearnSessionCoordinator
    @State private var activeQuestionIndex = 0
    @State private var revealState = AnswerRevealState.idle
    @State private var typedAnswer = ""
    @State private var isTransitioning = false

    init(deck: [WordCard], tracker: ProgressTracker, resumeFromSave: Bool, store: WordStore) {
        self.deck = deck
        self.tracker = tracker
        self.resumeFromSave = resumeFromSave
        self.store = store
        _coordinator = State(initialValue: LearnSessionCoordinator(
            moduleWords: deck,
            progressTracker: tracker,
            resumeFromSave: resumeFromSave,
            onWordAnsweredCorrectly: { id in
                store.recordCorrectAnswer(for: id)
            }
        ))
    }

    var body: some View {
        @Bindable var session = coordinator

        Group {
            switch session.phase {
            case .activeQuestion:
                activeRoundContent(session)
            case .roundSummary(let payload, let wrongCards):
                LearnRoundSummaryView(
                    payload: payload,
                    wrongCards: wrongCards,
                    sessionProgress: session.sessionProgressFraction(),
                    totalBatches: session.totalBatchCount,
                    onContinue: {
                        advanceFromSummary(session: session)
                    }
                )
                .transition(.opacity)
            case .finishedPerfect:
                finishedContent(session)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.phase == .activeQuestion)
        .onChange(of: session.roundManager?.roundIndex ?? -1) { _, _ in
            activeQuestionIndex = 0
            revealState = .idle
            typedAnswer = ""
            isTransitioning = false
        }
    }

    private func advanceFromSummary(session: LearnSessionCoordinator) {
        session.continueAfterSummary()
        activeQuestionIndex = 0
        revealState = .idle
        typedAnswer = ""
    }

    @ViewBuilder
    private func activeRoundContent(_ coordinator: LearnSessionCoordinator) -> some View {
        if let manager = coordinator.roundManager {
            questionRoundBody(manager: manager, coordinator: coordinator)
        } else {
            ProgressView()
        }
    }

    private func questionRoundBody(manager: QuizRoundManager, coordinator: LearnSessionCoordinator) -> some View {
        let questionCount = manager.questions.count
        let idx = min(activeQuestionIndex, max(questionCount - 1, 0))

        return VStack(spacing: 0) {
            LearnProgressDotsRow(
                count: questionCount,
                activeIndex: activeQuestionIndex,
                outcomeProvider: { manager.outcome(at: $0) }
            )
            .padding(.top, 12)
            .padding(.bottom, 8)

            exerciseCaption(for: manager.questions.indices.contains(idx) ? manager.questions[idx] : nil)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 20) {
                    if manager.questions.indices.contains(activeQuestionIndex) {
                        let q = manager.questions[activeQuestionIndex]
                        questionCard(q, manager: manager)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                            .id(activeQuestionIndex)
                    }

                    nextButton(manager: manager, coordinator: coordinator)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 32)
                }
                .animation(.spring(response: 0.38, dampingFraction: 0.85), value: activeQuestionIndex)
            }
        }
    }

    @ViewBuilder
    private func exerciseCaption(for question: LearnQuestion?) -> some View {
        if let question {
            let dir = question.direction.title
            let kind = question.exerciseKind == .multipleChoice ? "Choose answer" : "Type answer"
            Text("\(kind) · \(dir)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func questionCard(_ question: LearnQuestion, manager: QuizRoundManager) -> some View {
        switch question {
        case .multipleChoice(let prompt):
            LearnMultipleChoiceCard(
                prompt: prompt,
                revealState: revealState,
                onSelect: { choice in
                    guard revealState == .idle else { return }
                    let ok = LearningAnswerNormalizer.normalize(choice)
                        == LearningAnswerNormalizer.normalize(prompt.correctChoice)
                    manager.recordAnswer(at: activeQuestionIndex, correct: ok)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        revealState = .revealed(isCorrect: ok)
                    }
                }
            )
            .padding(.horizontal, 24)

        case .typedAnswer(let prompt):
            LearnTypedAnswerCard(
                prompt: prompt,
                revealState: revealState,
                typedAnswer: $typedAnswer,
                onSubmitCorrectness: { correct in
                    guard revealState == .idle else { return }
                    manager.recordAnswer(at: activeQuestionIndex, correct: correct)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        revealState = .revealed(isCorrect: correct)
                    }
                },
                onDontKnow: {
                    guard revealState == .idle else { return }
                    manager.recordAnswer(at: activeQuestionIndex, correct: false)
                    typedAnswer = ""
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        revealState = .revealed(isCorrect: false)
                    }
                }
            )
            .padding(.horizontal, 24)
        }
    }

    @ViewBuilder
    private func nextButton(manager: QuizRoundManager, coordinator: LearnSessionCoordinator) -> some View {
        let isVisible = revealState != .idle
        Button {
            goNext(manager: manager, coordinator: coordinator)
        } label: {
            Text(activeQuestionIndex + 1 >= manager.questions.count ? "See results" : "Continue")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!isVisible || isTransitioning)
        .opacity(isVisible ? 1 : 0)
        .allowsHitTesting(isVisible && !isTransitioning)
        .animation(.easeInOut(duration: 0.2), value: isVisible)
    }

    private func goNext(manager: QuizRoundManager, coordinator: LearnSessionCoordinator) {
        guard !isTransitioning else { return }
        isTransitioning = true
        typedAnswer = ""

        if activeQuestionIndex + 1 >= manager.questions.count {
            coordinator.completeCurrentRound()
        } else {
            activeQuestionIndex += 1
        }
        revealState = .idle

        // Re-enable after animation frame
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            isTransitioning = false
        }
    }

    private func finishedContent(_ coordinator: LearnSessionCoordinator) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)

            Text("You learned every word!")
                .font(.title.weight(.bold))
                .multilineTextAlignment(.center)

            Text("Round streak cleared — all answers correct.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            ProgressView(value: coordinator.moduleProgressFraction())
                .padding(.horizontal, 40)

            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Progress dots

private struct LearnProgressDotsRow: View {
    let count: Int
    let activeIndex: Int
    let outcomeProvider: (Int) -> Bool?

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { i in
                ZStack {
                    Circle()
                        .fill(fill(for: i))
                        .frame(width: i == activeIndex ? 11 : 8, height: i == activeIndex ? 11 : 8)

                    if i == activeIndex {
                        Circle()
                            .stroke(Color.accentColor.opacity(0.9), lineWidth: 2)
                            .frame(width: 16, height: 16)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: activeIndex)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func fill(for index: Int) -> Color {
        if let o = outcomeProvider(index) {
            return o ? Color.green : Color.red.opacity(0.85)
        }
        return Color.secondary.opacity(0.25)
    }
}

// MARK: - Multiple choice card

private struct LearnMultipleChoiceCard: View {
    let prompt: MultipleChoicePrompt
    let revealState: AnswerRevealState
    let onSelect: (String) -> Void

    @State private var pickedChoice: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(prompt.promptText)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 12) {
                ForEach(Array(prompt.choices.enumerated()), id: \.offset) { _, choice in
                    choiceButton(choice)
                }
            }

            if case let .revealed(isCorrect) = revealState {
                feedbackBanner(isCorrect: isCorrect, correctLine: prompt.correctChoice)
            }
        }
        .padding(22)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
        .onChange(of: revealState) { _, new in
            if new == .idle { pickedChoice = nil }
        }
    }

    private func choiceButton(_ choice: String) -> some View {
        Button {
            pickedChoice = choice
            onSelect(choice)
        } label: {
            Text(choice)
                .font(.body.weight(.medium))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 14)
                .padding(.horizontal, 16)
                .background(background(for: choice), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(border(for: choice), lineWidth: 2)
                )
        }
        .buttonStyle(.plain)
        .disabled(revealState != .idle)
    }

    private func norm(_ s: String) -> String {
        LearningAnswerNormalizer.normalize(s)
    }

    private func background(for choice: String) -> Color {
        guard case let .revealed(userGotIt) = revealState else {
            return Color(.tertiarySystemGroupedBackground)
        }

        let isCorrectChoice = norm(choice) == norm(prompt.correctChoice)
        if isCorrectChoice {
            return Color.green.opacity(0.28)
        }

        if !userGotIt, let picked = pickedChoice, norm(picked) == norm(choice) {
            return Color.red.opacity(0.22)
        }

        return Color(.tertiarySystemGroupedBackground)
    }

    private func border(for choice: String) -> Color {
        guard case let .revealed(userGotIt) = revealState else {
            return Color.clear
        }

        let isCorrectChoice = norm(choice) == norm(prompt.correctChoice)
        if isCorrectChoice { return .green }

        if !userGotIt, let picked = pickedChoice, norm(picked) == norm(choice) {
            return .red
        }

        return Color.clear
    }

    private func feedbackBanner(isCorrect: Bool, correctLine: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(isCorrect ? "Correct!" : "Incorrect", systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.headline)
                .foregroundStyle(isCorrect ? Color.green : Color.red)

            if !isCorrect {
                Text("Correct answer: \(correctLine)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Typed answer card

private struct LearnTypedAnswerCard: View {
    let prompt: TypedAnswerPrompt
    let revealState: AnswerRevealState
    @Binding var typedAnswer: String
    let onSubmitCorrectness: (Bool) -> Void
    let onDontKnow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(prompt.promptText)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            TextField("Type your answer", text: $typedAnswer)
                .textFieldStyle(.plain)
                .padding(14)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .autocorrectionDisabled()
                .disabled(revealState != .idle)

            HStack(spacing: 12) {
                Button("Don't know") {
                    onDontKnow()
                }
                .buttonStyle(.bordered)
                .foregroundStyle(.secondary)
                .disabled(revealState != .idle)

                Spacer(minLength: 0)

                Button("Check") {
                    let ok = LearningAnswerNormalizer.matches(
                        userInput: typedAnswer,
                        acceptable: prompt.acceptableAnswersNormalized
                    )
                    onSubmitCorrectness(ok)
                }
                .buttonStyle(.borderedProminent)
                .disabled(revealState != .idle || typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if case let .revealed(isCorrect) = revealState {
                VStack(alignment: .leading, spacing: 6) {
                    Label(isCorrect ? "Correct!" : "Incorrect", systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.headline)
                        .foregroundStyle(isCorrect ? Color.green : Color.red)

                    if !isCorrect {
                        Text("Correct answer: \(prompt.displayedCorrectAnswer)")
                            .font(.subheadline.weight(.medium))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(22)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
    }
}

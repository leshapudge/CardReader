//
//  AddWordView.swift
//  Cardreader
//
//  Created by леша on 15.05.2026.
//

import SwiftUI

struct AddWordView: View {
    @Environment(WordStore.self) private var store
    @FocusState private var focusedField: AddWordField?

    var body: some View {
        List {
            Section {
                AddWordFormPanel(focusedField: $focusedField)
            }
            .listRowBackground(
                FormSectionBackground(focusedField: $focusedField)
            )

            Section {
                if store.cardCount == 0 {
                    Text("No words yet. Add your first card above.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .dismissKeyboard(focusedField: $focusedField)
                } else {
                    ForEach(store.displayCards) { card in
                        WordListRow(card: card)
                            .dismissKeyboard(focusedField: $focusedField)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    store.delete(id: card.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            } header: {
                HStack {
                    Text("Your Words")
                    Spacer()
                    if store.cardCount > 0 {
                        Text("\(store.cardCount)")
                            .foregroundStyle(.secondary)
                    }
                }
                .dismissKeyboard(focusedField: $focusedField)
            } footer: {
                if store.cardCount > 0 {
                    Text("Swipe left on a word to delete it.")
                        .dismissKeyboard(focusedField: $focusedField)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Add Word")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private enum AddWordField: Hashable {
    case english
    case translation
}

// MARK: - Form (own state — list of words below does not redraw while typing)

private struct AddWordFormPanel: View {
    @Environment(WordStore.self) private var store
    @FocusState.Binding var focusedField: AddWordField?

    @State private var englishWord = ""
    @State private var translation = ""
    @State private var suggestedTranslation: String?
    @State private var isFetchingSuggestion = false
    @State private var isPendingTranslation = false
    @State private var translationUnavailable = false
    @State private var needsLanguageDownload = false
    @State private var showLanguageGuide = false
    @State private var userEditedTranslation = false
    @State private var translationTask: Task<Void, Never>?
    @State private var translationErrorMessage: String?
    @State private var suppressTranslationChange = false
    @State private var translationEngine = TranslationEngine()
    @State private var didCheckLanguagePack = false
    @State private var lastFetchedEnglish = ""

    private var trimmedEnglish: String {
        englishWord.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedTranslation: String {
        translation.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedEnglish.isEmpty && !effectiveTranslation.isEmpty
    }

    private var effectiveTranslation: String {
        if !trimmedTranslation.isEmpty { return trimmedTranslation }
        return suggestedTranslation?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            FormField(
                title: "English",
                placeholder: "Enter a word",
                text: $englishWord,
                icon: "character.book.closed",
                focusedField: $focusedField,
                field: .english
            )

            translationSuggestionSection

            FormField(
                title: "Translation",
                placeholder: "Enter translation or use suggestion",
                text: $translation,
                icon: "globe",
                focusedField: $focusedField,
                field: .translation
            )
            .onChange(of: translation) { _, _ in
                guard !suppressTranslationChange else { return }
                userEditedTranslation = true
            }

            if !needsLanguageDownload {
                Text("Apple Translation · English → Russian")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .dismissKeyboard(focusedField: $focusedField)
            }

            Button(action: save) {
                Text("Save")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!canSave)
        }
        .padding(.vertical, 4)
        .onChange(of: englishWord) { _, _ in
            scheduleTranslationSuggestion()
        }
        .task {
            guard !didCheckLanguagePack else { return }
            didCheckLanguagePack = true
            needsLanguageDownload = await WordTranslationService.shared.needsLanguagePackDownload()
        }
        .overlay {
            if translationEngine.activeJob != nil {
                TranslationEngineHost(engine: translationEngine)
            }
        }
        .sheet(isPresented: $showLanguageGuide) {
            TranslationLanguageGuideView {
                WordTranslationService.shared.invalidateLanguageCache()
                needsLanguageDownload = false
            }
        }
        .onDisappear {
            translationTask?.cancel()
            translationEngine.cancel()
        }
    }

    @ViewBuilder
    private var translationSuggestionSection: some View {
        if isPendingTranslation || isFetchingSuggestion {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("Переводится…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: 24)
            .dismissKeyboard(focusedField: $focusedField)
        } else if let suggested = suggestedTranslation,
                  !suggested.isEmpty,
                  trimmedTranslation.isEmpty || trimmedTranslation != suggested {
            suggestionCard(suggested)
        } else if needsLanguageDownload {
            languagePackBanner
        } else if translationUnavailable, !trimmedEnglish.isEmpty {
            Text(translationErrorMessage ?? "Translation isn’t available.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .dismissKeyboard(focusedField: $focusedField)
        }
    }

    private func suggestionCard(_ suggested: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Suggested translation")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(suggested)
                        .font(.body.weight(.medium))
                }

                Spacer(minLength: 0)
            }
            .dismissKeyboard(focusedField: $focusedField)

            Button {
                applySuggestion(suggested)
            } label: {
                Text("Use suggested translation")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(14)
        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var languagePackBanner: some View {
        Button {
            showLanguageGuide = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Set up auto-translation")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Language pack required · Tap for guide")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func scheduleTranslationSuggestion() {
        translationTask?.cancel()
        translationEngine.cancel()
        translationUnavailable = false
        translationErrorMessage = nil

        let word = trimmedEnglish
        guard !word.isEmpty else {
            suggestedTranslation = nil
            lastFetchedEnglish = ""
            isFetchingSuggestion = false
            isPendingTranslation = false
            return
        }

        if word == lastFetchedEnglish, let existing = suggestedTranslation, !existing.isEmpty {
            isPendingTranslation = false
            return
        }

        isPendingTranslation = true

        translationTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            guard trimmedEnglish == word else { return }

            isPendingTranslation = false

            if needsLanguageDownload {
                guard !Task.isCancelled else { return }
                return
            }

            if word != lastFetchedEnglish {
                suggestedTranslation = nil
            }

            isFetchingSuggestion = true
            lastFetchedEnglish = word

            translationEngine.translate(word) { _, result in
                guard !Task.isCancelled, trimmedEnglish == word else {
                    isFetchingSuggestion = false
                    isPendingTranslation = false
                    return
                }
                isFetchingSuggestion = false
                isPendingTranslation = false
                applyTranslationResult(result)
            }
        }
    }

    private func applyTranslationResult(_ result: Result<String, Error>) {
        switch result {
        case .success(let text):
            suggestedTranslation = text
            translationUnavailable = false
            translationErrorMessage = nil
        case .failure(let error):
            suggestedTranslation = nil
            translationErrorMessage = WordTranslationService.shared.userFacingMessage(for: error)
            if WordTranslationService.shared.requiresLanguagePack(error) {
                needsLanguageDownload = true
                translationUnavailable = false
            } else {
                translationUnavailable = true
            }
        }
    }

    private func applySuggestion(_ text: String) {
        translation = text
        userEditedTranslation = true
    }

    private func save() {
        store.add(word: trimmedEnglish, translation: effectiveTranslation)
        englishWord = ""
        translation = ""
        suggestedTranslation = nil
        userEditedTranslation = false
        translationUnavailable = false
        translationErrorMessage = nil
        translationTask?.cancel()
        translationEngine.cancel()
        isFetchingSuggestion = false
        isPendingTranslation = false
        focusedField = nil
    }
}

private struct WordListRow: View {
    let card: WordCard

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(card.word)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)

                Text(card.translation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                if let hint = progressHint {
                    Text(hint)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 8)

            MasteryBadge(level: card.masteryLevel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var progressHint: String? {
        switch card.masteryLevel {
        case .new:
            let remaining = MasteryLevel.familiarThreshold - card.correctCount
            return "\(remaining) correct to Practicing"
        case .practicing:
            let remaining = MasteryLevel.masteredThreshold - card.correctCount
            return "\(remaining) correct to Mastered"
        case .mastered:
            return nil
        }
    }
}

private extension View {
    /// Hides keyboard on tap. Does not run when the user taps a `Button` (buttons take the tap first).
    func dismissKeyboard(focusedField: FocusState<AddWordField?>.Binding) -> some View {
        onTapGesture {
            focusedField.wrappedValue = nil
        }
    }
}

/// Tappable form card background; buttons and text fields sit above and keep their own taps.
private struct FormSectionBackground: View {
    @FocusState.Binding var focusedField: AddWordField?

    var body: some View {
        Color(.secondarySystemGroupedBackground)
            .contentShape(Rectangle())
            .onTapGesture {
                focusedField = nil
            }
    }
}

private struct FormField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let icon: String
    var focusedField: FocusState<AddWordField?>.Binding
    let field: AddWordField

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .dismissKeyboard(focusedField: focusedField)

            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .autocorrectionDisabled()
                .focused(focusedField, equals: field)
        }
    }
}

#Preview("Light") {
    NavigationStack {
        AddWordView()
    }
    .environment(WordStore())
}

#Preview("Dark") {
    NavigationStack {
        AddWordView()
    }
    .environment(WordStore())
    .preferredColorScheme(.dark)
}

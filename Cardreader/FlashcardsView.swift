//
//  FlashcardsView.swift
//  Cardreader
//
//  Created by леша on 15.05.2026.
//

import SwiftUI

struct FlashcardsView: View {
    @Environment(WordStore.self) private var store

    let isInfiniteMode: Bool

    @State private var deck: [WordCard]
    @State private var currentIndex = 0
    @State private var startSide: LearningSide = .english
    @State private var isFlipped = false
    @State private var dragOffset: CGSize = .zero
    @State private var isExiting = false

    private let swipeThreshold: CGFloat = 120

    init(isInfiniteMode: Bool = false) {
        self.isInfiniteMode = isInfiniteMode
        _deck = State(initialValue: [])
    }

    private var cards: [WordCard] {
        store.cards
    }

    private var currentCard: WordCard? {
        guard currentIndex < deck.count else { return nil }
        let card = deck[currentIndex]
        return store.card(id: card.id) ?? card
    }

    private var dragProgress: CGFloat {
        min(abs(dragOffset.width) / swipeThreshold, 1)
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                progressHeader
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .padding(.bottom, 16)

                if cards.isEmpty {
                    noWordsState
                } else if let card = currentCard {
                    sidePicker
                        .padding(.horizontal, 24)
                        .padding(.bottom, 16)

                    cardStack(card: card)
                        .padding(.horizontal, 24)

                    swipeHints
                        .padding(.top, 20)
                        .padding(.horizontal, 32)
                } else {
                    emptyState
                }

                Spacer(minLength: 0)
            }
        }
        .navigationTitle(isInfiniteMode ? "Infinite Mode" : "Learning")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: prepareDeck)
    }

    private var sidePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Show first")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Picker("Show first", selection: $startSide) {
                ForEach(LearningSide.allCases) { side in
                    Text(side.title).tag(side)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: startSide) { _, _ in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isFlipped = false
                }
            }
        }
    }

    private var progressHeader: some View {
        VStack(spacing: 8) {
            HStack {
                if isInfiniteMode {
                    Label("Card \(currentIndex + 1)", systemImage: "infinity")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text("Card \(min(currentIndex + 1, max(deck.count, 1))) of \(deck.count)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(.tertiarySystemGroupedBackground))

                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: deck.isEmpty ? 0 : geometry.size.width * progressFraction)
                }
            }
            .frame(height: 6)
        }
    }

    private var progressFraction: CGFloat {
        guard !deck.isEmpty else { return 0 }
        return CGFloat(currentIndex) / CGFloat(deck.count)
    }

    private func cardStack(card: WordCard) -> some View {
        ZStack {
            FlipCardView(
                card: card,
                frontSide: startSide,
                isFlipped: isFlipped,
                onFlip: flipCard
            )
            .overlay(alignment: .topTrailing) {
                MasteryBadge(level: card.masteryLevel)
                    .padding(20)
            }
            .offset(x: dragOffset.width, y: dragOffset.height * 0.25)
            .rotationEffect(.degrees(Double(dragOffset.width / 18)))
            .overlay { swipeOverlay }
            .gesture(dragGesture)
            .animation(.interactiveSpring(response: 0.35, dampingFraction: 0.78), value: dragOffset)
            .allowsHitTesting(!isExiting)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 420)
    }

    private var swipeOverlay: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.green.opacity(dragOffset.width > 0 ? dragProgress * 0.9 : 0), lineWidth: 4)

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.red.opacity(dragOffset.width < 0 ? dragProgress * 0.9 : 0), lineWidth: 4)

            VStack {
                HStack {
                    SwipeBadge(text: "UNKNOWN", color: .red, icon: "xmark")
                        .opacity(dragOffset.width < 0 ? dragProgress : 0)
                        .rotationEffect(.degrees(12))

                    Spacer()

                    SwipeBadge(text: "KNOWN", color: .green, icon: "checkmark")
                        .opacity(dragOffset.width > 0 ? dragProgress : 0)
                        .rotationEffect(.degrees(-12))
                }
                .padding(24)

                Spacer()
            }
        }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard !isExiting else { return }
                dragOffset = value.translation
            }
            .onEnded { value in
                guard !isExiting else { return }
                let width = value.translation.width

                if width > swipeThreshold {
                    exitCard(direction: .known)
                } else if width < -swipeThreshold {
                    exitCard(direction: .unknown)
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private var swipeHints: some View {
        VStack(spacing: 10) {
            Text("Slide to answer")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 20) {
                Label("Don't know", systemImage: "arrow.left")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red.opacity(0.9))

                Spacer()

                Label("Know it", systemImage: "arrow.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green.opacity(0.9))
            }
        }
        .padding(.horizontal, 8)
    }

    private var noWordsState: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.book.closed")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)

            Text("No words yet")
                .font(.title2.weight(.bold))

            Text("Add words on the previous screen, then come back to learn.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.green)

            Text("All done!")
                .font(.title2.weight(.bold))

            Text("You've reviewed every card in this deck.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }

    private func prepareDeck() {
        deck = store.weightedLearningDeck()
        currentIndex = 0
        isFlipped = false
        dragOffset = .zero
        isExiting = false
    }

    private func flipCard() {
        guard abs(dragOffset.width) < 10 else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            isFlipped.toggle()
        }
    }

    private func exitCard(direction: SwipeDirection) {
        if direction == .known, let card = currentCard {
            store.recordCorrectAnswer(for: card.id)
        }

        isExiting = true
        let exitX: CGFloat = direction == .known ? 520 : -520

        withAnimation(.easeInOut(duration: 0.32)) {
            dragOffset = CGSize(width: exitX, height: dragOffset.height + 40)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            advanceToNextCard()
            dragOffset = .zero
            isFlipped = false
            isExiting = false
        }
    }

    private func advanceToNextCard() {
        currentIndex += 1

        guard isInfiniteMode else { return }

        if currentIndex >= deck.count {
            deck = store.weightedLearningDeck()
            currentIndex = 0
        }
    }
}

private enum LearningSide: String, CaseIterable, Identifiable {
    case english
    case translation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .english: "English"
        case .translation: "Translation"
        }
    }

    var opposite: LearningSide {
        switch self {
        case .english: .translation
        case .translation: .english
        }
    }

    var faceLabel: String {
        switch self {
        case .english: "English"
        case .translation: "Translation"
        }
    }

    func text(for card: WordCard) -> String {
        switch self {
        case .english: card.word
        case .translation: card.translation
        }
    }
}

private struct FlipCardView: View {
    let card: WordCard
    let frontSide: LearningSide
    let isFlipped: Bool
    let onFlip: () -> Void

    var body: some View {
        ZStack {
            CardFace(
                sideLabel: frontSide.opposite.faceLabel,
                text: frontSide.opposite.text(for: card)
            )
            .opacity(isFlipped ? 1 : 0)
            .rotation3DEffect(
                .degrees(isFlipped ? 0 : -90),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.5
            )

            CardFace(
                sideLabel: frontSide.faceLabel,
                text: frontSide.text(for: card)
            )
            .opacity(isFlipped ? 0 : 1)
            .rotation3DEffect(
                .degrees(isFlipped ? 90 : 0),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.5
            )
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: isFlipped)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture(perform: onFlip)
    }
}

private struct CardFace: View {
    let sideLabel: String
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            Spacer()

            Text(sideLabel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .tracking(1.2)

            Text(text)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .lineLimit(4)
                .padding(.horizontal, 24)

            Spacer()

            Label("Tap to flip", systemImage: "arrow.triangle.2.circlepath")
                .font(.caption.weight(.medium))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
    }
}

private enum SwipeDirection {
    case known
    case unknown
}

struct MasteryBadge: View {
    let level: MasteryLevel

    var body: some View {
        Text(level.title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(backgroundColor, in: Capsule())
    }

    private var foregroundColor: Color {
        switch level {
        case .new: .orange
        case .practicing: .blue
        case .mastered: .green
        }
    }

    private var backgroundColor: Color {
        switch level {
        case .new: Color.orange.opacity(0.15)
        case .practicing: Color.blue.opacity(0.15)
        case .mastered: Color.green.opacity(0.15)
        }
    }
}

private struct SwipeBadge: View {
    let text: String
    let color: Color
    let icon: String

    var body: some View {
        Label(text, systemImage: icon)
            .font(.headline.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(color, lineWidth: 3)
            )
    }
}

#Preview("Light") {
    NavigationStack {
        FlashcardsView()
    }
    .environment(previewStore)
}

#Preview("Dark") {
    NavigationStack {
        FlashcardsView()
    }
    .environment(previewStore)
    .preferredColorScheme(.dark)
}

@MainActor
private var previewStore: WordStore {
    let store = WordStore()
    store.add(word: "Hello", translation: "Привет")
    store.add(word: "Beautiful", translation: "Красивый")
    return store
}

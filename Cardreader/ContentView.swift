//
//  ContentView.swift
//  Cardreader
//
//  Created by леша on 15.05.2026.
//

import SwiftUI

private enum HomeRoute: Hashable {
    case addWords
}

struct ContentView: View {
    @Environment(WordStore.self) private var store

    @State private var showLearning = false
    @State private var showInfiniteMode = false
    @State private var showNoWordsAlert = false
    @State private var learningSession = UUID()
    @State private var infiniteSession = UUID()
    @State private var showLearnMode = false
    @State private var learnSession = UUID()
    @State private var learnProgressTracker = ProgressTracker()

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    header
                        .padding(.top, 48)
                        .padding(.bottom, 40)

                    VStack(spacing: 16) {
                        Button {
                            if store.cardCount == 0 {
                                showNoWordsAlert = true
                            } else {
                                learningSession = UUID()
                                showLearning = true
                            }
                        } label: {
                            ActionCardContent(
                                title: "Start Learning",
                                subtitle: store.cardCount == 0
                                    ? "Add words to begin"
                                    : "\(store.cardCount) cards ready",
                                icon: "play.fill",
                                accent: .blue
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            if store.cardCount == 0 {
                                showNoWordsAlert = true
                            } else {
                                infiniteSession = UUID()
                                showInfiniteMode = true
                            }
                        } label: {
                            ActionCardContent(
                                title: "Infinite Mode",
                                subtitle: "Practice cards without stopping",
                                icon: "infinity",
                                accent: .purple
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            if store.cardCount == 0 {
                                showNoWordsAlert = true
                            } else {
                                learnSession = UUID()
                                showLearnMode = true
                            }
                        } label: {
                            ActionCardContent(
                                title: "Learn",
                                subtitle: learnProgressTracker.hasSavedSession
                                    ? "Resume your session"
                                    : "Quiz-style rounds like Quizlet",
                                icon: "graduationcap.fill",
                                accent: .orange
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(value: HomeRoute.addWords) {
                            ActionCardContent(
                                title: "Add Words",
                                subtitle: "Build your vocabulary",
                                icon: "plus.circle.fill",
                                accent: .green
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 24)

                    Spacer()
                }
            }
            .navigationDestination(isPresented: $showLearning) {
                FlashcardsView()
                    .id(learningSession)
            }
            .navigationDestination(isPresented: $showInfiniteMode) {
                FlashcardsView(isInfiniteMode: true)
                    .id(infiniteSession)
            }
            .navigationDestination(isPresented: $showLearnMode) {
                LearnModeView(deck: store.cards, tracker: learnProgressTracker)
                    .id(learnSession)
            }
            .navigationDestination(for: HomeRoute.self) { route in
                if route == .addWords {
                    AddWordView()
                }
            }
            .alert("No Words Yet", isPresented: $showNoWordsAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Add new words in Add Words before you start learning.")
            }
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "text.book.closed.fill")
                .font(.system(size: 44))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)

            Text("Word Cards")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.primary)

            Text("Learn English, one card at a time")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
    }
}

private struct ActionCardContent: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: 52, height: 52)
                .background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
    }
}

private struct ActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ActionCardContent(
                title: title,
                subtitle: subtitle,
                icon: icon,
                accent: accent
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview("Light") {
    ContentView()
        .environment(WordStore())
}

#Preview("Dark") {
    ContentView()
        .environment(WordStore())
        .preferredColorScheme(.dark)
}

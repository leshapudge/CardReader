//
//  LearnRoundSummaryView.swift
//  Cardreader
//

import SwiftUI

struct LearnRoundSummaryView: View {
    let payload: RoundStatisticsPayload
    let wrongCards: [WordCard]
    /// 0…1, progress within the current session.
    let sessionProgress: Double
    let totalBatches: Int
    let onContinue: () -> Void

    private var isFinalRound: Bool { sessionProgress >= 1.0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("Round \(payload.roundIndex) · \(payload.stageTitle)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)

                    Text(wrongCards.isEmpty ? "Clean round!" : "Keep going!")
                        .font(.largeTitle.weight(.bold))
                }

                // Stats
                statGrid

                // Session progress
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Session progress")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(sessionProgress * 100))%")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                    }

                    ProgressView(value: sessionProgress)
                        .tint(.accentColor)
                        .animation(.easeOut(duration: 0.5), value: sessionProgress)

                    Text(progressDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                // Wrong words list
                if wrongCards.isEmpty {
                    Label("No mistakes — amazing!", systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(.green)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Words to work on")
                            .font(.headline)

                        ForEach(wrongCards) { card in
                            HStack(spacing: 12) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.red)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(card.word)
                                        .font(.body.weight(.semibold))
                                    Text(card.translation)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }

                Button(action: onContinue) {
                    Text(isFinalRound ? "See final results" : "Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
            }
            .padding(24)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var progressDescription: String {
        let pct = Int(sessionProgress * 100)
        if pct == 0 { return "Just getting started" }
        if pct < 30 { return "Warming up" }
        if pct < 60 { return "Making good progress" }
        if pct < 90 { return "Almost there!" }
        return "Nearly done!"
    }

    private var statGrid: some View {
        let pct = Int(round(payload.accuracyPercent))
        return HStack(spacing: 12) {
            statTile(title: "Score", value: "\(pct)%", tint: .accentColor)
            statTile(title: "Correct", value: "\(payload.correctCount)", tint: .green)
            statTile(title: "Wrong", value: "\(payload.incorrectCount)", tint: .red)
        }
    }

    private func statTile(title: String, value: String, tint: Color) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

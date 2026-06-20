//
//  TranslationLanguageGuideView.swift
//  Cardreader
//

import SwiftUI
import Translation

struct TranslationLanguageGuideView: View {
    var onFinished: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var prepareConfiguration: TranslationSession.Configuration?
    @State private var shouldPrepare = false
    @State private var isDownloading = false
    @State private var failureMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header

                    VStack(alignment: .leading, spacing: 16) {
                        guideStep(
                            number: 1,
                            title: "Start the download",
                            detail: "Tap the button below. iOS will show a system dialog to download English and Russian."
                        )
                        guideStep(
                            number: 2,
                            title: "Confirm in the dialog",
                            detail: "Tap Download in the system popup and wait until it finishes."
                        )
                        guideStep(
                            number: 3,
                            title: "Add words",
                            detail: "Type an English word — Russian translation will appear as a suggestion."
                        )
                    }

                    VStack(spacing: 12) {
                        Button {
                            startDownload()
                        } label: {
                            Group {
                                if isDownloading {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text("Download language pack")
                                }
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isDownloading)

                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    }

                    if let failureMessage {
                        Label(failureMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.orange)
                    }

                    Text("Uses Apple Translation on your device. English does not need to be your system language.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Translation setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { dismiss() }
                }
            }
            .translationTask(prepareConfiguration) { session in
                guard shouldPrepare else { return }
                isDownloading = true
                failureMessage = nil
                do {
                    try await session.prepareTranslation()
                    shouldPrepare = false
                    isDownloading = false
                    WordTranslationService.shared.invalidateLanguageCache()
                    if await WordTranslationService.shared.isLanguagePairInstalled() {
                        onFinished()
                        dismiss()
                    } else {
                        failureMessage = "Download may still be in progress. Try again in a moment."
                    }
                } catch {
                    shouldPrepare = false
                    isDownloading = false
                    failureMessage = WordTranslationService.shared.userFacingMessage(for: error)
                }
            }
        }
    }

    private func startDownload() {
        shouldPrepare = true
        failureMessage = nil
        prepareConfiguration = WordTranslationService.shared.triggerConfiguration()
    }

    private var header: some View {
        VStack(spacing: 14) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.orange)
                .symbolRenderingMode(.hierarchical)

            Text("Language pack required")
                .font(.title2.weight(.bold))

            Text("To suggest Russian translations, download the English → Russian pack once.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func guideStep(number: Int, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Color.accentColor, in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

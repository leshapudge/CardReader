//
//  TranslationEngine.swift
//  Cardreader
//
//  Runs Apple Translation in an isolated view so the main screen does not re-trigger tasks.
//

import SwiftUI
import Translation

struct TranslationJob: Equatable {
    let id: UUID
    let text: String
    let configuration: TranslationSession.Configuration
}

@MainActor
@Observable
final class TranslationEngine {
    private(set) var activeJob: TranslationJob?
    private var latestRequestID: UUID?
    private var onComplete: ((UUID, Result<String, Error>) -> Void)?

    func translate(
        _ text: String,
        completion: @escaping (UUID, Result<String, Error>) -> Void
    ) {
        let id = UUID()
        latestRequestID = id
        onComplete = completion
        activeJob = TranslationJob(
            id: id,
            text: text,
            configuration: WordTranslationService.shared.triggerConfiguration()
        )
    }

    func cancel() {
        latestRequestID = nil
        onComplete = nil
        activeJob = nil
    }

    fileprivate func complete(jobID: UUID, result: Result<String, Error>) {
        guard jobID == latestRequestID else { return }
        activeJob = nil
        onComplete?(jobID, result)
        onComplete = nil
    }
}

struct TranslationEngineHost: View {
    @Bindable var engine: TranslationEngine

    var body: some View {
        if let job = engine.activeJob {
            Color.clear
                .frame(width: 0, height: 0)
                .id(job.id)
                .translationTask(job.configuration) { session in
                    let jobID = job.id
                    let text = job.text
                    do {
                        let response = try await session.translate(text)
                        let translated = response.targetText
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !translated.isEmpty else {
                            await MainActor.run {
                                engine.complete(jobID: jobID, result: .failure(TranslationError.nothingToTranslate))
                            }
                            return
                        }
                        await MainActor.run {
                            engine.complete(jobID: jobID, result: .success(translated))
                        }
                    } catch {
                        await MainActor.run {
                            engine.complete(jobID: jobID, result: .failure(error))
                        }
                    }
                }
        }
    }
}

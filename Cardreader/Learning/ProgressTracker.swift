//
//  ProgressTracker.swift
//  Cardreader
//
//  Persists Learn-mode progress locally with an abstraction ready for remote sync.
//

import Foundation

struct LearningModuleProgressSnapshot: Codable, Equatable, Sendable {
    /// Words that finished an entire Learn session (optional badge).
    var learnedWordIds: [UUID]
    /// Accumulated accuracy-weighted progress 0...1 for UX bars.
    var cumulativeAccuracyWeightedSum: Double
    var roundsFinishedTotal: Int
    /// Last time snapshot was updated (for future conflict resolution).
    var updatedAt: Date

    static let empty = LearningModuleProgressSnapshot(
        learnedWordIds: [],
        cumulativeAccuracyWeightedSum: 0,
        roundsFinishedTotal: 0,
        updatedAt: Date()
    )
}

protocol LearningProgressPersisting {
    func loadSnapshot(moduleID: LearningModuleID) throws -> LearningModuleProgressSnapshot
    func saveSnapshot(_ snapshot: LearningModuleProgressSnapshot, moduleID: LearningModuleID) throws
    func loadSessionState(moduleID: LearningModuleID) throws -> LearnSessionState?
    func saveSessionState(_ state: LearnSessionState, moduleID: LearningModuleID) throws
    func clearSessionState(moduleID: LearningModuleID)
}

/// Local-only persistence via UserDefaults. Swap implementation later for synced backend.
final class UserDefaultsLearningProgressStore: LearningProgressPersisting {
    private let defaults: UserDefaults
    private let snapshotKeyPrefix = "learning.progress."
    private let sessionKeyPrefix  = "learning.session."

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadSnapshot(moduleID: LearningModuleID) throws -> LearningModuleProgressSnapshot {
        let key = snapshotKeyPrefix + moduleID.rawValue
        guard let data = defaults.data(forKey: key) else { return .empty }
        return try JSONDecoder().decode(LearningModuleProgressSnapshot.self, from: data)
    }

    func saveSnapshot(_ snapshot: LearningModuleProgressSnapshot, moduleID: LearningModuleID) throws {
        let key = snapshotKeyPrefix + moduleID.rawValue
        let data = try JSONEncoder().encode(snapshot)
        defaults.set(data, forKey: key)
    }

    func loadSessionState(moduleID: LearningModuleID) throws -> LearnSessionState? {
        let key = sessionKeyPrefix + moduleID.rawValue
        guard let data = defaults.data(forKey: key) else { return nil }
        return try JSONDecoder().decode(LearnSessionState.self, from: data)
    }

    func saveSessionState(_ state: LearnSessionState, moduleID: LearningModuleID) throws {
        let key = sessionKeyPrefix + moduleID.rawValue
        let data = try JSONEncoder().encode(state)
        defaults.set(data, forKey: key)
    }

    func clearSessionState(moduleID: LearningModuleID) {
        defaults.removeObject(forKey: sessionKeyPrefix + moduleID.rawValue)
    }
}

@MainActor
@Observable
final class ProgressTracker {
    private let store: LearningProgressPersisting
    private(set) var snapshot: LearningModuleProgressSnapshot
    /// Observable so views update automatically when a session is saved or cleared.
    private(set) var hasSavedSession: Bool

    let moduleID: LearningModuleID

    init(moduleID: LearningModuleID = .default, store: LearningProgressPersisting = UserDefaultsLearningProgressStore()) {
        self.moduleID = moduleID
        self.store = store
        self.snapshot = (try? store.loadSnapshot(moduleID: moduleID)) ?? .empty
        self.hasSavedSession = (try? store.loadSessionState(moduleID: moduleID)) != nil
    }

    /// Fraction of words in `deck` marked learned via Learn completion (0...1).
    func moduleCompletionFraction(totalCards: Int) -> Double {
        guard totalCards > 0 else { return 1 }
        let learned = Set(snapshot.learnedWordIds).count
        return min(1, Double(learned) / Double(totalCards))
    }

    /// After full Learn session: mark words mastered set + persist.
    func markWordsLearnedFromSession(wordIds: Set<UUID>) throws {
        var merged = Set(snapshot.learnedWordIds)
        merged.formUnion(wordIds)
        snapshot = LearningModuleProgressSnapshot(
            learnedWordIds: Array(merged),
            cumulativeAccuracyWeightedSum: snapshot.cumulativeAccuracyWeightedSum,
            roundsFinishedTotal: snapshot.roundsFinishedTotal,
            updatedAt: Date()
        )
        try store.saveSnapshot(snapshot, moduleID: moduleID)
    }

    func applyRoundFinished(roundAccuracyPercent: Double, roundQuestionsCount: Int) throws {
        let contribution = roundAccuracyPercent * Double(roundQuestionsCount) / 100
        snapshot = LearningModuleProgressSnapshot(
            learnedWordIds: snapshot.learnedWordIds,
            cumulativeAccuracyWeightedSum: snapshot.cumulativeAccuracyWeightedSum + contribution,
            roundsFinishedTotal: snapshot.roundsFinishedTotal + 1,
            updatedAt: Date()
        )
        try store.saveSnapshot(snapshot, moduleID: moduleID)
    }

    func reload() throws {
        snapshot = try store.loadSnapshot(moduleID: moduleID)
    }

    // MARK: - Session resume

    func saveSession(_ state: LearnSessionState) {
        try? store.saveSessionState(state, moduleID: moduleID)
        hasSavedSession = true
    }

    func loadSavedSession() -> LearnSessionState? {
        try? store.loadSessionState(moduleID: moduleID)
    }

    func clearSavedSession() {
        store.clearSessionState(moduleID: moduleID)
        hasSavedSession = false
    }
}

//
//  WordTranslationService.swift
//  Cardreader
//
//  Apple Translation helpers (EN → RU). Use with SwiftUI `.translationTask`.
//

import Foundation
import Translation

@MainActor
final class WordTranslationService {
    static let shared = WordTranslationService()

    private let availability = LanguageAvailability()
    private let sourceLanguage = Locale.Language(identifier: "en")
    private let targetLanguage = Locale.Language(identifier: "ru")
    private var cachedNeedsDownload: Bool?
    private var cacheCheckedAt = Date.distantPast

    private init() {}

    var baseConfiguration: TranslationSession.Configuration {
        TranslationSession.Configuration(source: sourceLanguage, target: targetLanguage)
    }

    /// New configuration instance that retriggers `.translationTask`.
    func triggerConfiguration() -> TranslationSession.Configuration {
        var config = baseConfiguration
        config.invalidate()
        return config
    }

    func needsLanguagePackDownload() async -> Bool {
        if let cachedNeedsDownload,
           Date().timeIntervalSince(cacheCheckedAt) < 120 {
            return cachedNeedsDownload
        }
        let needs = await availability.status(from: sourceLanguage, to: targetLanguage) == .supported
        cachedNeedsDownload = needs
        cacheCheckedAt = Date()
        return needs
    }

    func invalidateLanguageCache() {
        cachedNeedsDownload = nil
        cacheCheckedAt = .distantPast
    }

    func isLanguagePairInstalled() async -> Bool {
        await availability.status(from: sourceLanguage, to: targetLanguage) == .installed
    }

    func requiresLanguagePack(_ error: Error) -> Bool {
        TranslationError.notInstalled ~= error
    }

    func userFacingMessage(for error: Error) -> String {
        if TranslationError.notInstalled ~= error {
            return "Language pack is not installed. Confirm the download in the system dialog."
        }
        if TranslationError.unsupportedLanguagePairing ~= error {
            return "English → Russian translation is not supported on this device."
        }
        if let urlError = error as? URLError,
           urlError.code == .notConnectedToInternet || urlError.code == .networkConnectionLost {
            return "No internet connection. Connect to Wi‑Fi or cellular to download the language pack."
        }
        return "Could not set up translation. Try again or add English and Russian in Settings → General → Language & Region."
    }
}

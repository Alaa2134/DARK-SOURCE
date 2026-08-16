//
//  LocalizationManager.swift
//  HORUS ARM
//
//  Arabic-first localization with an in-app language toggle. Every user facing
//  string is looked up in the selected language's .lproj bundle, so the UI can
//  switch between العربية and English without relaunching and without any
//  hard-coded mixed-language text.
//

import Foundation
import SwiftUI
import Combine

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case arabic = "ar"
    case english = "en"

    var id: String { rawValue }

    /// Language name written in its own script.
    var endonym: String {
        switch self {
        case .arabic: return "العربية"
        case .english: return "English"
        }
    }

    var shortCode: String {
        switch self {
        case .arabic: return "ع"
        case .english: return "EN"
        }
    }

    var layoutDirection: LayoutDirection {
        self == .arabic ? .rightToLeft : .leftToRight
    }

    var locale: Locale { Locale(identifier: rawValue) }

    /// Arabic first, matching the team's primary language.
    static var preferredDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "ar"
        return preferred.hasPrefix("en") ? .english : .arabic
    }
}

final class LocalizationManager: ObservableObject {
    static let storageKey = "horus.language.v1"

    @Published var language: AppLanguage {
        didSet {
            guard oldValue != language else { return }
            bundle = LocalizationManager.bundle(for: language)
            defaults.set(language.rawValue, forKey: LocalizationManager.storageKey)
        }
    }

    private var bundle: Bundle
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.string(forKey: LocalizationManager.storageKey)
        let initial = stored.flatMap(AppLanguage.init(rawValue:)) ?? AppLanguage.preferredDefault
        language = initial
        bundle = LocalizationManager.bundle(for: initial)
    }

    private static func bundle(for language: AppLanguage) -> Bundle {
        guard let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
              let localized = Bundle(path: path) else {
            return .main
        }
        return localized
    }

    /// Localized string for `key`, falling back to the key itself so a missing
    /// entry is obvious during development instead of silently blank.
    func t(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: "Localizable")
    }

    /// Localized format string filled with `arguments`.
    func t(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: Locale(identifier: "en_US_POSIX"), arguments: arguments)
    }

    func toggleLanguage() {
        language = (language == .arabic) ? .english : .arabic
    }

    // MARK: - Bidirectional text helpers

    /// Wraps text in Unicode isolates so numbers, angles, UUIDs and protocol
    /// strings always read left-to-right inside Arabic sentences.
    func ltr(_ text: String) -> String {
        "\u{2066}" + text + "\u{2069}"
    }

    /// An angle rendered with western digits and a degree sign, kept LTR.
    func degrees(_ value: Int) -> String {
        ltr("\(value)°")
    }

    /// A plain integer kept LTR.
    func number(_ value: Int) -> String {
        ltr("\(value)")
    }
}

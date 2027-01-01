import Foundation

/// What a manual press of the language key was.
nonisolated enum PressKind: Sendable, Equatable {
    /// He changed the app's choice before typing anything here: a real correction.
    case correction
    /// He switched in the middle of typing (Arabic sentence, then the English word "otp"): teaches nothing.
    case midText
}

/// Learns his language per kind of field from his corrections. Stores languages and keys only, never typed text.
/// A place counts as learned when his last 3 corrections there are the same language (the last 5 are kept).
nonisolated struct Learner: Sendable, Codable, Equatable {
    static let keep = 5
    static let needed = 3

    private(set) var corrections: [String: [Lang]] = [:]

    /// A press is a correction only when nothing was typed in this place and the field is still empty
    /// (or unreadable). Anything else is a switch in the middle of text.
    static func classify(typedSinceFocus: Int, fieldValue: String?) -> PressKind {
        guard typedSinceFocus == 0 else { return .midText }
        let value = fieldValue?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value == nil || value!.isEmpty ? .correction : .midText
    }

    /// Browsers: every website is the same text field under one bundle ID, so per-browser learning would be wrong.
    static let browsers: Set<String> = [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview", "com.google.Chrome", "com.google.Chrome.canary",
        "company.thebrowser.Browser", "org.mozilla.firefox", "com.microsoft.edgemac", "com.brave.Browser",
        "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
    ]

    /// The learning key for a field, or nil where nothing is learned: link and system fields, chats the
    /// WhatsApp reader recognised and Claude (their messages decide), and browsers.
    static func key(for field: FieldInfo, isChat: Bool) -> String? {
        if field.isLinkField || field.isSystemField || isChat || browsers.contains(field.bundleID) { return nil }
        return "\(field.bundleID)|\(field.role)|\(field.subrole)"
    }

    /// Why a field has no learning key, for the usage log.
    static func whyNoKey(for field: FieldInfo) -> UsageLog.Note {
        if field.isLinkField || field.isSystemField { return .noKeyLinkOrSystem }
        return browsers.contains(field.bundleID) ? .noKeyBrowser : .noKeyChat
    }

    /// Why a press is a switch in the middle of text, for the usage log.
    static func whyMidText(typedSinceFocus: Int) -> UsageLog.Note { typedSinceFocus > 0 ? .typedBefore : .fieldHasText }

    mutating func record(_ lang: Lang, for key: String) {
        corrections[key, default: []].append(lang)
        if corrections[key]!.count > Self.keep { corrections[key]!.removeFirst(corrections[key]!.count - Self.keep) }
    }

    /// X only when the last 3 recorded corrections are all X.
    func learned(for key: String) -> Lang? {
        guard let last = corrections[key]?.suffix(Self.needed), last.count == Self.needed,
              let first = last.first, last.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    mutating func clear() { corrections = [:] }

    mutating func forget(_ key: String) { corrections[key] = nil }

    /// One place with corrections, for the "what it learned" screen: the language of his last correction there and
    /// how many of the last corrections in a row were that language (3 = learned).
    struct Place: Sendable, Equatable, Identifiable {
        var key: String
        var lang: Lang
        var streak: Int
        var isLearned: Bool { streak >= Learner.needed }
        var id: String { key }
        /// The app's bundle ID and the field's Accessibility role, out of the key.
        var bundleID: String { key.split(separator: "|", omittingEmptySubsequences: false).first.map(String.init) ?? key }
        var role: String {
            let parts = key.split(separator: "|", omittingEmptySubsequences: false)
            return parts.count > 1 ? String(parts[1]) : ""
        }
    }

    /// Every place that has a correction, learned ones first, then by key.
    var places: [Place] {
        corrections.compactMap { key, langs -> Place? in
            guard let last = langs.last else { return nil }
            let streak = langs.reversed().prefix { $0 == last }.count
            return Place(key: key, lang: last, streak: min(streak, Self.needed))
        }
        .sorted { ($0.isLearned ? 0 : 1, $0.key) < ($1.isLearned ? 0 : 1, $1.key) }
    }

    /// Places that currently have a learned language.
    var count: Int { corrections.keys.filter { learned(for: $0) != nil }.count }
}

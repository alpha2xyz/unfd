import Foundation

/// Words learned from his own fixes: kept per language, plus typed words he undid (never auto-fixed again).
/// Saved as JSON in Application Support; only words that he fixed or undid, never anything else he types.
nonisolated struct PersonalWords: Sendable, Codable, Equatable {
    var ar: Set<String> = []
    var en: Set<String> = []
    var skip: Set<String> = []

    /// Words learned (Arabic + English); the panel shows this number.
    var count: Int { ar.count + en.count }

    /// Trailing and leading punctuation dropped, Latin lowercased; nil under 2 letters.
    static func normalized(_ word: String) -> String? {
        let letters = word.drop(while: { !$0.isLetter })
        guard let trimmed = AutoFixDetector.trimmed(String(letters)), trimmed.filter(\.isLetter).count >= 2 else { return nil }
        return trimmed.lowercased()
    }

    mutating func learn(_ word: String, as lang: Lang) {
        guard let word = Self.normalized(word) else { return }
        if lang == .ar { ar.insert(word) } else { en.insert(word) }
    }

    /// Kept exactly as typed (lowercased): in «;jhf» the ";" is the key of ك, so trimming it would save another word.
    mutating func skipForever(_ typed: String) {
        let word = typed.lowercased()
        guard word.filter(\.isLetter).count >= 2 else { return }
        skip.insert(word)
    }

    func skips(_ typed: String) -> Bool { skip.contains(typed.lowercased()) }

    enum List: Sendable { case ar, en, skip }

    /// Forget one learned word or one skipped word (the delete button on the "what it learned" screen).
    mutating func remove(_ word: String, from list: List) {
        switch list {
        case .ar: ar.remove(word)
        case .en: en.remove(word)
        case .skip: skip.remove(word)
        }
    }

    func knows(_ word: String, in lang: Lang) -> Bool {
        (lang == .ar ? ar : en).contains(word.lowercased())
    }

    mutating func clear() { ar = []; en = []; skip = [] }

    static var fileURL: URL? { AppSupport.file("my-words.json") }

    static func load() -> PersonalWords {
        guard let url = fileURL, let data = try? Data(contentsOf: url),
              let saved = try? JSONDecoder().decode(PersonalWords.self, from: data) else { return PersonalWords() }
        return saved
    }

    func save() {
        guard let url = Self.fileURL, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// ~/Library/Application Support/unfd/
nonisolated enum AppSupport {
    static func file(_ name: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("unfd", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(name)
    }
}

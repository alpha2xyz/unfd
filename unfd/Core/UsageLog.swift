import Foundation

/// Optional usage log for improving the app (off by default). One JSON line per event in
/// ~/Library/Application Support/unfd/usage.jsonl. Never holds typed text: only kinds, app IDs, field roles,
/// languages, reasons, notes (fixed names) and word counts. Written off the main thread; rotated to usage-old.jsonl above 5 MB.
nonisolated enum UsageLog {
    enum Kind: String, Codable, Sendable {
        case autoSwitch, correction, midText, hotkeyFix, autoFix, autoFixUndo, slash, spotlight
        /// The app looked at a place and did not switch; `note` says why.
        case skipped
    }

    /// Why something did or did not happen. Fixed names only, so a line still cannot hold text.
    enum Note: String, Codable, Sendable {
        // A switch that did not happen.
        case notTextField    // the focused thing is not a text field as far as Accessibility says (`field` holds its role)
        case heldManual      // he chose the language by hand in this place; it holds until he leaves
        case slashActive     // a slash command is being typed
        case ruleOff         // the rule for this kind of field is switched off
        case noLayout        // no keyboard layout for that language is enabled on the Mac
        case alreadyRight    // the keyboard was already in the picked language
        // What a correction did.
        case learned         // this kind of field is learned now
        case counting        // recorded; not enough same corrections in a row yet
        case savedForChat    // remembered for this WhatsApp chat
        case keptForChatApp  // kept for this chat app until unfd quits
        case learnOff        // the learning switch is off
        case noKeyBrowser    // browsers are not learned: every site is the same field
        case noKeyLinkOrSystem
        case noKeyChat       // a chat follows its messages
        case movedAway       // he left the place before the press was read
        // Why a press counted as a switch in the middle of text.
        case typedBefore     // keys were typed in this field before the press
        case fieldHasText    // the field already held text
    }

    /// The only fields a line can have: there is no text field by design.
    struct Event: Codable, Sendable, Equatable {
        var t: String
        var kind: Kind
        var app: String
        var field: String
        var picked: Lang?
        var chosen: Lang?
        var reason: String?
        var words: Int?
        var note: Note?
    }

    static let maxBytes = 5_000_000
    private static let queue = DispatchQueue(label: "unfd.usagelog", qos: .utility)

    /// One JSON line (no trailing newline), keys sorted.
    static func encode(_ event: Event) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(event)).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func record(_ kind: Kind, app: String, field: String, picked: Lang? = nil, chosen: Lang? = nil,
                       reason: String? = nil, words: Int? = nil, note: Note? = nil) {
        let event = Event(t: Date().ISO8601Format(), kind: kind, app: app, field: field, picked: picked, chosen: chosen,
                          reason: reason, words: words, note: note)
        guard let line = encode(event) else { return }
        queue.async { append(line + "\n") }
    }

    private static func append(_ line: String) {
        guard let url = AppSupport.file("usage.jsonl"), let data = line.data(using: .utf8) else { return }
        let manager = FileManager.default
        if let size = (try? manager.attributesOfItem(atPath: url.path)[.size]) as? Int, size > maxBytes {
            let old = url.deletingLastPathComponent().appendingPathComponent("usage-old.jsonl")
            try? manager.removeItem(at: old)
            try? manager.moveItem(at: url, to: old)
        }
        if !manager.fileExists(atPath: url.path) { manager.createFile(atPath: url.path, contents: nil) }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    }
}

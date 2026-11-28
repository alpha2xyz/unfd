import Foundation

/// Optional usage log for improving the app (off by default). One JSON line per event in
/// ~/Library/Application Support/unfd/usage.jsonl. Never holds typed text: only kinds, app IDs, field roles,
/// languages, reasons and word counts. Written off the main thread; rotated to usage-old.jsonl above 5 MB.
nonisolated enum UsageLog {
    enum Kind: String, Codable, Sendable {
        case autoSwitch, correction, midText, hotkeyFix, autoFix, autoFixUndo, slash, spotlight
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
                       reason: String? = nil, words: Int? = nil) {
        let event = Event(t: Date().ISO8601Format(), kind: kind, app: app, field: field, picked: picked, chosen: chosen,
                          reason: reason, words: words)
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

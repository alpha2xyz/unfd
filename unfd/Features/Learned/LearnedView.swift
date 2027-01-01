import AppKit
import SwiftUI

/// What the app has learned and saved, in one place: places, his words, words it leaves alone, WhatsApp chats.
/// Each line has a delete button; one button clears everything.
struct LearnedView: View {
    let model: AppModel
    let back: () -> Void

    private struct Row: Identifiable {
        let id: String
        let title: String
        var caption = ""
        var detail = ""
        let delete: () -> Void
    }

    var body: some View {
        let sections = [(Panel.arabic("أماكن"), places), (Panel.arabic("كلمات"), words),
                        (Panel.arabic("كلمات ما ألمسها"), skipped), (Panel.arabic("محادثات واتساب"), chats)]
            .filter { !$0.1.isEmpty }
        let lines = sections.reduce(0) { $0 + $1.1.count + 1 }
        return VStack(alignment: .leading, spacing: 10) {
            PageHeader(title: Panel.arabic("اللي تعلّمته"), back: back)
            if sections.isEmpty {
                Text(verbatim: Panel.arabic("ما تعلّم شي للحين")).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(sections, id: \.0) { section in
                            Text(verbatim: section.0).font(.caption).foregroundStyle(.secondary).padding(.top, 4)
                            ForEach(section.1) { row in line(row) }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // A fixed height: a scroll view has no size of its own inside the menu bar panel.
                .frame(height: min(340, CGFloat(lines) * 24))
            }
            Divider()
            Button(Panel.arabic("امسح الكل")) { model.clearAllLearned() }
                .controlSize(.small).disabled(sections.isEmpty)
        }
    }

    private func line(_ row: Row) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: row.title).lineLimit(1)
            if !row.caption.isEmpty { Text(verbatim: row.caption).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            Spacer(minLength: 8)
            Text(verbatim: row.detail).foregroundStyle(.secondary).lineLimit(1)
            Button(action: row.delete) { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.plain).foregroundStyle(.secondary)
                .accessibilityLabel(Text(verbatim: Panel.arabic("حذف")))
        }
    }

    /// "Notes ← عربي", or "عربي 2/3" while the corrections are still being counted.
    private var places: [Row] {
        model.learner.places.map { place in
            Row(id: "place|" + place.key, title: Self.appName(place.bundleID), caption: Self.fieldName(place.role),
                detail: place.isLearned ? place.lang.arabicName : "\(place.lang.arabicName) \(place.streak)/\(Learner.needed)") {
                model.forgetPlace(place.key)
            }
        }
    }

    private var words: [Row] {
        model.personal.ar.sorted().map { word in Row(id: "ar|" + word, title: word) { model.forgetWord(word, from: .ar) } }
            + model.personal.en.sorted().map { word in Row(id: "en|" + word, title: word) { model.forgetWord(word, from: .en) } }
    }

    private var skipped: [Row] {
        model.personal.skip.sorted().map { word in Row(id: "skip|" + word, title: word) { model.forgetWord(word, from: .skip) } }
    }

    private var chats: [Row] {
        model.memory.keys.sorted().map { key in
            let name = key.split(separator: "|", maxSplits: 1).dropFirst().first.map(String.init) ?? key
            return Row(id: "chat|" + key, title: name, detail: model.memory[key]?.arabicName ?? "") { model.forgetChat(key) }
        }
    }

    /// The app's name as Finder shows it; its bundle ID when the app is not on this Mac any more.
    private static func appName(_ bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path)
    }

    private static func fieldName(_ role: String) -> String {
        switch role {
        case "AXTextArea": Panel.arabic("خانة نص")
        case "AXTextField", "AXComboBox": Panel.arabic("خانة قصيرة")
        case "AXSearchField": Panel.arabic("خانة بحث")
        default: ""
        }
    }
}

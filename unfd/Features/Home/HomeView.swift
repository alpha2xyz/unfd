import SwiftUI

/// The panel that opens from the menu bar: the few things used every day, and two doors
/// ("what it learned" and "more") to the rest.
struct HomeView: View {
    @Bindable var model: AppModel
    /// Debug snapshots only: show the main panel even before the permission is granted.
    var forceTrusted = false

    private enum Page { case home, learned, more }
    @State private var page = Page.home

    var body: some View {
        Group {
            if !(model.trusted || forceTrusted) {
                PermissionView(model: model)
            } else {
                switch page {
                case .home: panel
                case .learned: LearnedView(model: model) { page = .home }
                case .more: MoreView(model: model) { page = .home }
                }
            }
        }
        .padding(14)
        .onAppear { if !forceTrusted { model.refresh() } }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 10) {
            SwitchRow(Text("تبديل اللغة تلقائياً").font(.headline), $model.enabled)

            nowBox

            SwitchRow(Text(Panel.arabic("صحّح الكلمة تلقائيًا وأنا أكتب")), $model.rules.autoFix)
            HStack {
                Text("زر تصليح الكلام الغلط")
                Spacer()
                Text(verbatim: "⌥⇧Space").font(.callout.monospaced()).foregroundStyle(.secondary)
                    .environment(\.layoutDirection, .leftToRight)
            }

            Divider()
            DoorRow(title: Panel.arabic("اللي تعلّمته"),
                    detail: String(model.learner.count + model.personal.count + model.memory.count)) { page = .learned }
            DoorRow(title: Panel.arabic("المزيد"), detail: "") { page = .more }

            Divider()
            Button("إنهاء unfd") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    private var nowBox: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("الآن").font(.caption).foregroundStyle(.secondary)
            if let lang = model.nowLang, let reason = model.nowReason {
                // Each name sits in its own isolate (U+2068 ... U+2069) so two English names never merge in the RTL line.
                Text("\u{200F}\u{2068}\(model.nowApp)\u{2069}\(model.nowPlace.isEmpty ? "" : " · \u{2068}\(model.nowPlace)\u{2069}") ← \(lang.arabicName)")
                    .lineLimit(2)
                Text("\u{200F}السبب: \(reason.arabic)").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("اضغط على أي خانة كتابة وبيختار اللغة قبل ما تكتب").foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
    }
}

/// Shared by the panel's pages.
enum Panel {
    /// The panel is Arabic only today; a string that also has an English entry in the catalog is read from the
    /// Arabic table on purpose, so one row never shows up in English on an English-language Mac.
    static func arabic(_ key: String) -> String {
        guard let path = Bundle.main.path(forResource: "ar", ofType: "lproj"), let bundle = Bundle(path: path) else { return key }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }
}

/// Label on one side, switch on the other, so every switch lines up.
struct SwitchRow: View {
    let label: Text
    @Binding var isOn: Bool

    init(_ label: Text, _ isOn: Binding<Bool>) {
        self.label = label
        _isOn = isOn
    }

    var body: some View {
        HStack {
            label.accessibilityHidden(true)
            Spacer(minLength: 8)
            // VoiceOver reads the row's text as the switch's name.
            Toggle("", isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.mini)
                .accessibilityLabel(label)
        }
    }
}

/// A row that opens another page of the panel.
struct DoorRow: View {
    let title: String
    let detail: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack {
                Text(verbatim: title)
                Spacer()
                Text(verbatim: detail).foregroundStyle(.secondary).monospacedDigit()
                Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The top of an inner page: its name and the way back.
struct PageHeader: View {
    let title: String
    let back: () -> Void

    var body: some View {
        Button(action: back) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.backward").font(.caption)
                Text(verbatim: title).font(.headline)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Panel.arabic("رجوع")))
    }
}

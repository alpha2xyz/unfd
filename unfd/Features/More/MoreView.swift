import SwiftUI

/// Everything that is set once and left alone: the rules, the keyboard options, the usage log, today's numbers.
struct MoreView: View {
    @Bindable var model: AppModel
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PageHeader(title: Panel.arabic("المزيد"), back: back)

            SwitchRow(Text("شريط العنوان والروابط ← إنجليزي"), $model.rules.linkFields)
            SwitchRow(Text("بحث Spotlight والإعدادات ← لغة الجهاز"), $model.rules.systemFields)
            SwitchRow(Text("الخانة تأخذ لغة آخر الكلام"), $model.rules.textDecides)
            SwitchRow(Text("تذكّر لغتي لكل محادثة"), $model.rules.chatMemory)
            SwitchRow(Text("تعلّم من تصحيحاتي"), $model.rules.learn)
            SwitchRow(Text("بعد / ← إنجليزي، والمسافة ترجّع لغتك"), $model.rules.slashCommands)

            Divider()
            SwitchRow(Text("الأرقام دائماً 1234"), $model.westernDigits)
            if model.westernDigits && !model.arabic123Enabled {
                HStack {
                    Text("لوحة Arabic – 123 غير مفعّلة").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("فعّلها") { model.enableArabic123() }.controlSize(.small)
                }
            }
            SwitchRow(Text("أظهر اللغة عند المؤشر لما تتغير"), $model.showIndicator)
            SwitchRow(Text("يشتغل مع تشغيل الجهاز"), Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))

            Divider()
            SwitchRow(Text("سجّل استخدامي (بدون نص) لتحسين البرنامج"), $model.rules.usageLog)
            if model.rules.usageLog {
                HStack {
                    Spacer()
                    Button(Panel.arabic("أظهر الملف")) { model.revealUsageLog() }.controlSize(.small)
                }
            }

            Divider()
            Text(verbatim: String(format: Panel.arabic("اليوم: %1$@ تصحيح · %2$@ وسط الكتابة · %3$@ تلقائي · %4$@ تراجع"),
                                  String(model.correctionsToday), String(model.midTextToday),
                                  String(model.autoFixesToday), String(model.undoneFixesToday)))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }
}

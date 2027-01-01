import SwiftUI

/// First run: the one permission the app needs, and why.
struct PermissionView: View {
    let model: AppModel

    /// macOS 27.3 moved apps like this one out of "Accessibility" (now only for assistive apps) into
    /// "System & App Protection Override". The system no longer shows a prompt: the user adds the app with "+",
    /// and must pick the full grant, because with "Choose Apps" key presses never reach the app.
    private static let overrideEra = ProcessInfo.processInfo.isOperatingSystemAtLeast(
        OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0))

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            title.font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text("عشان يعرف أي خانة أنت فيها ويقرأ آخر الرسائل. النص يُقرأ على جهازك فقط ولا يُحفظ ولا يُرسل.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("افتح الإعدادات") { model.askForPermission() }
                .buttonStyle(.borderedProminent)
            if Self.overrideEra {
                note("في الإعدادات: اضغط «+» واختر unfd، ثم اختر Override System Protections ووافق على البنود الخمسة.")
                note("لا تختر Choose Apps: معها ما توصل المفاتيح لـ unfd وما يشتغل.")
                note("البنود الخمسة نص عام يعرضه macOS لأي تطبيق يأخذ هذا الإذن. unfd ما يتصل بالإنترنت وما يلمس رسائلك ولا صورك ولا متصفحك.")
            } else {
                Text("فعّل unfd في القائمة، وبعدها تشتغل هذي القائمة لحالها.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            Button("إنهاء unfd") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain).foregroundStyle(.secondary)
        }
    }

    private var title: Text {
        Self.overrideEra
            ? Text(verbatim: Panel.arabic("يحتاج unfd إذن «System & App Protection Override» مرة وحدة"))
            : Text("يحتاج unfd إذن «تسهيلات الاستخدام» مرة وحدة")
    }

    private func note(_ key: String) -> some View {
        Text(verbatim: Panel.arabic(key))
            .font(.caption).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

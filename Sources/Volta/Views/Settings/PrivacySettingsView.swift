import SwiftUI

extension SettingsView {
    @ViewBuilder
    var privacySection: some View {
        let section = "Privacy"
        if sectionVisible(section, [["privacy", "diagnostics", "crash reports", "share anonymous crash reports", "crashes", "anonymous"]]) {
            Section {
                AnonymousCrashReportingToggle()
            } header: {
                Text(sectionTitle(section))
            } footer: {
                Text("自动发送匿名崩溃诊断信息以帮助改进 Volta，不包含音乐库内容、账号、服务器地址或密码。")
            }
            .listRowBackground(Theme.secondaryBackground)
        }
    }
}

private struct AnonymousCrashReportingToggle: View {
    @AppStorage(CrashReportingService.preferenceKey) private var isEnabled = false

    var body: some View {
        Toggle(isOn: $isEnabled) {
            Label("共享匿名崩溃报告", systemImage: "exclamationmark.shield")
        }
        .tint(Theme.accent)
        .onChangeCompat(of: isEnabled) { _, enabled in
            CrashReportingService.shared.setEnabled(enabled)
        }
    }
}

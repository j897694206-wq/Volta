import SwiftUI

extension SettingsView {
    // MARK: - Notifications

    @ViewBuilder
    var notificationsSection: some View {
        let s = "Notifications"
        if sectionVisible(s, [["test all notifications", "notifications", "toast", "error", "warning", "success", "queue", "info"]]) {
            Section {
                Button {
                    VoltaNotificationCenter.shared.postTestNotifications()
                } label: {
                    Label("测试所有通知", systemImage: "bell.badge")
                }
                .foregroundStyle(Theme.primaryText)

                ForEach(VoltaNotificationTone.allCases) { tone in
                    Button {
                        VoltaNotificationCenter.shared.post(tone.testMessage, tone: tone)
                    } label: {
                        Label("Test \(tone.settingsLabel)", systemImage: tone.icon)
                    }
                    .foregroundStyle(Theme.primaryText)
                }
            } header: {
                Text(sectionTitle(s))
            } footer: {
                Text("应用记录的警告和错误会自动提示，可用下方按钮预览各类通知样式。")
            }
            .listRowBackground(Theme.secondaryBackground)
        }
    }
}

struct NotificationSettingsView: View {
    @AppStorage("showWarningNotifications") private var showWarningNotifications = false
    @AppStorage("showOfflineErrorNotifications") private var showOfflineErrorNotifications = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            List {
                Section {
                    Toggle(isOn: $showWarningNotifications) {
                        Label("显示警告通知", systemImage: Symbols.warning)
                    }
                    .tint(Theme.accent)

                    Toggle(isOn: $showOfflineErrorNotifications) {
                        Label("显示离线错误通知", systemImage: "wifi.slash")
                    }
                    .tint(Theme.accent)
                } footer: {
                    Text("关闭后将隐藏警告和离线错误弹窗，但仍会记录到日志中。")
                }
                .listRowBackground(Theme.secondaryBackground)

                Section {
                    Button {
                        VoltaNotificationCenter.shared.postTestNotifications()
                    } label: {
                        Label("预览全部", systemImage: "bell.badge")
                    }
                    .foregroundStyle(Theme.primaryText)

                    ForEach(VoltaNotificationTone.allCases) { tone in
                        Button {
                            VoltaNotificationCenter.shared.post(tone.testMessage, tone: tone, force: true)
                        } label: {
                            Label("Preview \(tone.settingsLabel)", systemImage: tone.icon)
                        }
                        .foregroundStyle(Theme.primaryText)
                    }
                } header: {
                    Text("样式预览")
                }
                .listRowBackground(Theme.secondaryBackground)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
        }
        .navigationTitle("通知")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { GlassBackButton() }
        }
        .preferredColorScheme(Theme.colorScheme)
    }
}

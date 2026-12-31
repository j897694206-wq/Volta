import SwiftUI

struct AutoMixSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage("automixStyle") private var automixStyle = AutoMixStyle.balanced.rawValue
    @AppStorage("automixMinimumEndLeadSeconds") private var minimumEndLead = 8.0

    private var audio: AudioPlayer { appState.audioPlayer }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            List {
                Section {
                    Picker(selection: Binding(
                        get: { audio.transitionMode },
                        set: { audio.setTransitionMode($0) }
                    )) {
                        ForEach(PlaybackTransitionMode.allCases) { mode in
                            Text(mode.settingsLabel).tag(mode)
                        }
                    } label: {
                        Label(L(.settings_track_transition), systemImage: audio.transitionMode.icon)
                    }
                    .tint(Theme.accent)
                } header: {
                    Text("切歌过渡")
                } footer: {
                    Text("淡入淡出使用固定重叠时长。AutoMix 会分析前后两首歌曲，自动选择无缝衔接、静音裁剪、自适应渐变或节拍混音。")
                }
                .listRowBackground(Theme.secondaryBackground)

                if audio.transitionMode == .automix {
                    Section {
                        Picker("AutoMix 风格", selection: $automixStyle) {
                            Text("紧凑").tag(AutoMixStyle.tight.rawValue)
                            Text("均衡").tag(AutoMixStyle.balanced.rawValue)
                            Text("舒缓").tag(AutoMixStyle.wide.rawValue)
                        }
                        .tint(Theme.accent)
                        .onChangeCompat(of: automixStyle) { _, _ in
                            audio.setTransitionMode(.automix)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            LabeledContent(
                                "结尾保留时长",
                                value: "\(Int(minimumEndLead.rounded()))s"
                            )
                            Slider(value: $minimumEndLead, in: 4...20, step: 1)
                                .tint(Theme.accent)
                        }
                        .onChangeCompat(of: minimumEndLead) { _, _ in
                            audio.setTransitionMode(.automix)
                        }
                    } footer: {
                        Text("控制 AutoMix 触发混音前歌曲结尾至少保留多少可听时长。")
                    }
                    .listRowBackground(Theme.secondaryBackground)
                }

                Section {
                    SettingsDetailNavigationLink(.autoMixPreview) {
                        Label("预览与诊断", systemImage: "waveform.badge.magnifyingglass")
                    }
                } footer: {
                    Text("使用与实际播放相同的分析与调度引擎测试两首歌曲的混音效果。")
                }
                .listRowBackground(Theme.secondaryBackground)

                Section {
                    Label("分析仅在本机进行", systemImage: "lock.shield")
                        .foregroundStyle(Theme.primaryText)
                } footer: {
                    Text("节奏直接从解码音频计算，结果缓存在本地，不会上传任何音频或数据。")
                }
                .listRowBackground(Theme.secondaryBackground)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
        }
        .navigationTitle("AutoMix")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { GlassBackButton() }
        }
        .preferredColorScheme(Theme.colorScheme)
    }
}

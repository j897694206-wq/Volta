import SwiftUI

extension SettingsView {
    // MARK: - Performance

    @ViewBuilder
    var performanceSection: some View {
        let s = "Performance"
        if sectionVisible(s, [["performance mode", "battery", "power save", "saver", "low power"], ["image loading", "images", "speed", "power", "threads", "fast", "conservative"], ["data caching", "cache", "aggressive", "memory"], ["prefetch artist images", "prefetch", "artist", "profile", "pictures"]]) {
            Section {
                if rowVisible(s, ["performance mode", "battery", "power save", "saver", "low power"]) {
                    SettingsDetailNavigationLink(.performanceMode) {
                        Label("性能模式", systemImage: "bolt.badge.a")
                    }
                    .foregroundStyle(Theme.primaryText)
                }

                if rowVisible(s, ["image loading", "images", "speed", "power", "threads", "fast", "conservative"]) {
                    Picker(selection: $imageLoadMode) {
                        Text("极速").tag("fast")
                        Text("均衡").tag("balanced")
                        Text("省电").tag("conservative")
                    } label: {
                        Label("图片加载", systemImage: "bolt.horizontal")
                    }
                    .tint(Theme.accent)
                }

                if rowVisible(s, ["data caching", "cache", "aggressive", "memory"]) {
                    Picker(selection: $cacheMode) {
                        Text("激进").tag("aggressive")
                        Text("均衡").tag("balanced")
                        Text("轻量").tag("light")
                    } label: {
                        Label("数据缓存", systemImage: "memorychip")
                    }
                    .tint(Theme.accent)
                }

                if rowVisible(s, ["prefetch artist images", "prefetch", "artist", "profile", "pictures"]) {
                    Toggle(isOn: $prefetchArtistImages) {
                        Label("预加载艺人图片", systemImage: "person.crop.square.badge.camera")
                    }
                    .tint(Theme.accent)
                }
            } header: {
                Text(sectionTitle(s))
            } footer: {
                Text("极速模式加载更快但更耗电；省电模式更省续航。激进缓存会在内存中保留更多封面。修改后下次启动生效。")
            }
            .listRowBackground(Theme.secondaryBackground)
        }
    }
}

struct PerformanceOverlaySettingsView: View {
    @AppStorage("developerPerformanceOverlay") private var overlayEnabled = false
    @AppStorage(PerformanceOverlayConfiguration.itemsKey) private var overlayItemsRaw = PerformanceOverlayConfiguration.defaultRaw

    private var selectedItems: [PerformanceOverlayItem] {
        PerformanceOverlayConfiguration.items(from: overlayItemsRaw)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            List {
                Section {
                    Toggle(isOn: $overlayEnabled) {
                        Label("实时性能浮窗", systemImage: "chart.xyaxis.line")
                    }
                    .tint(Theme.accent)
                }
                .listRowBackground(Theme.secondaryBackground)

                Section {
                    HStack {
                        Spacer(minLength: 0)
                        PerformanceOverlay()
                            .allowsHitTesting(false)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)
                } header: {
                    Text("预览")
                }
                .listRowBackground(Theme.secondaryBackground)

                Section {
                    ForEach(PerformanceOverlayItem.allCases) { item in
                        Toggle(isOn: metricBinding(for: item)) {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .foregroundStyle(Theme.primaryText)
                                    Text(item.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(Theme.secondaryText)
                                }
                            } icon: {
                                Image(systemName: item.systemImage)
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .tint(Theme.accent)
                    }
                } header: {
                    Text("显示项")
                }
                .listRowBackground(Theme.secondaryBackground)

                Section {
                    Button {
                        overlayItemsRaw = PerformanceOverlayConfiguration.defaultRaw
                    } label: {
                        Label("显示全部", systemImage: "checklist.checked")
                    }
                    .foregroundStyle(Theme.primaryText)

                    Button(role: .destructive) {
                        overlayItemsRaw = ""
                    } label: {
                        Label("Remove All Items", systemImage: "checklist.unchecked")
                    }
                }
                .listRowBackground(Theme.secondaryBackground)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
        }
        .navigationTitle("Performance Overlay")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { GlassBackButton() }
        }
        .preferredColorScheme(Theme.colorScheme)
    }

    private func metricBinding(for item: PerformanceOverlayItem) -> Binding<Bool> {
        Binding {
            selectedItems.contains(item)
        } set: { enabled in
            var updated = selectedItems
            if enabled {
                if !updated.contains(item) { updated.append(item) }
                updated.sort { lhs, rhs in
                    guard let li = PerformanceOverlayItem.allCases.firstIndex(of: lhs),
                          let ri = PerformanceOverlayItem.allCases.firstIndex(of: rhs) else {
                        return lhs.rawValue < rhs.rawValue
                    }
                    return li < ri
                }
            } else {
                updated.removeAll { $0 == item }
            }
            overlayItemsRaw = PerformanceOverlayConfiguration.raw(from: updated)
        }
    }
}

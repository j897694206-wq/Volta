import SwiftUI
import Charts

enum StatsTab: String, CaseIterable, Identifiable {
    case listening = "收听"
    case library = "音乐库"
    var id: String { rawValue }
    var icon: String { self == .listening ? "headphones" : "music.note.house" }
}

struct StatsView: View {
    @StateObject private var vm = StatsViewModel()
    @StateObject private var libraryVM = LibraryStatsViewModel()
    @State private var tab: StatsTab = .listening
    @State private var path = NavigationPath()
    @State private var showShareSheet = false
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        statsHeader
                        StatsTabSelector(selection: $tab)

                        if tab == .listening {
                            listeningContent
                        } else {
                            LibraryStatsContentView(vm: libraryVM)
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .settingsDestinations()
        }
        .tint(Theme.accent)
        .preferredColorScheme(Theme.colorScheme)
        .sheet(isPresented: $showShareSheet) {
            StatsShareSheet(
                listening: vm,
                library: libraryVM,
                initialTemplate: tab == .library ? .library : .rhythm
            )
            .environmentObject(appState)
        }
        .onChangeCompat(of: vm.period) { _, _ in vm.offset = 0; vm.recompute() }
        .onChangeCompat(of: vm.offset) { _, _ in vm.recompute() }
        .task { vm.recompute() }
        .onAppear {
            applyWidgetDestinationIfNeeded()
            vm.recompute()
        }
        .onChangeCompat(of: appState.requestedWidgetStatsDestination) { _, destination in
            guard let destination else { return }
            tab = destination == .library ? .library : .listening
            _ = appState.consumeWidgetStatsDestination()
        }
        .onReceive(NotificationCenter.default.publisher(for: .playEventRecorded)) { _ in
            vm.recompute()
        }
    }

    @ViewBuilder
    private var listeningContent: some View {
        VStack(spacing: 24) {
            periodSelector
            periodNavigation
            Divider().background(Theme.secondaryText.opacity(0.2))

            switch vm.period {
            case .allTime: AllTimeStatsSection(vm: vm)
            case .daily: DailyStatsSection(vm: vm)
            case .weekly: WeeklyStatsSection(vm: vm)
            case .monthly: MonthlyStatsSection(vm: vm)
            case .yearly: YearlyStatsSection(vm: vm)
            }

            Color.clear.frame(height: 80)
        }
    }

    private func exportStats() {
        do {
            let urls = try StatsExporter.exportURLs()
            VoltaNotificationCenter.shared.post(L(.notif_stats_exported), tone: .success)
            ShareSheet.present(urls)
        } catch {
            AppLogger.shared.log("Stats export failed: \(error.localizedDescription)", category: .library, level: .error)
            VoltaNotificationCenter.shared.post(L(.notif_stats_export_failed), tone: .error)
        }
    }

    private func applyWidgetDestinationIfNeeded() {
        guard let destination = appState.consumeWidgetStatsDestination() else { return }
        tab = destination == .library ? .library : .listening
    }

    private var statsHeader: some View {
        HStack(spacing: 10) {
            Text("统计")
                .font(.largeTitle.bold())
                .foregroundStyle(Theme.primaryText)

            Spacer(minLength: 8)

            statsOptionsButton
            ServerMenuButton(onOpenSettings: { path.append(SettingsRoute.root) })
        }
        .padding(.horizontal, Theme.Layout.screenPadding)
        .padding(.top, 14)
        .padding(.bottom, 2)
    }

    private var statsOptionsButton: some View {
        Menu {
            Button {
                showShareSheet = true
            } label: {
                Label(L(.stats_share_title), systemImage: "square.and.arrow.up")
            }

            if tab == .listening {
                Button {
                    exportStats()
                } label: {
                    Label(L(.stats_share_export_data), systemImage: "arrow.down.doc")
                }
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.primaryText)
                .frame(width: 38, height: 38)
                .glassCircle()
        }
        .menuStyle(.button)
        .accessibilityLabel("Stats options")
    }

    private var periodSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(StatsPeriod.allCases) { p in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { vm.period = p }
                    } label: {
                        Text(localizedPeriodName(p.rawValue))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(vm.period == p ? Theme.background : Theme.primaryText)
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .background(vm.period == p ? Theme.accent : Theme.secondaryBackground, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var periodNavigation: some View {
        if vm.period != .allTime {
            HStack {
                Button {
                    withAnimation { vm.offset += 1 }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.primaryText)
                        .frame(width: 36, height: 36)
                        .glassCircle()
                }
                .buttonStyle(.plain)

                Spacer()
                Text(vm.periodLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.primaryText)
                Spacer()

                Button {
                    withAnimation { if vm.offset > 0 { vm.offset -= 1 } }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(vm.offset > 0 ? Theme.primaryText : Theme.secondaryText)
                        .frame(width: 36, height: 36)
                        .glassCircle()
                }
                .buttonStyle(.plain)
                .disabled(vm.offset == 0)
            }
            .padding(.horizontal, 20)
        }
    }
}

// MARK: - Tab selector

struct StatsTabSelector: View {
    @Binding var selection: StatsTab
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 4) {
            ForEach(StatsTab.allCases) { t in
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { selection = t }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: t.icon).font(.system(size: 13, weight: .semibold))
                        Text(t.rawValue).font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(selection == t ? Theme.background : Theme.primaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if selection == t {
                            Capsule().fill(Theme.accent)
                                .matchedGeometryEffect(id: "statsTab", in: ns)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Theme.secondaryBackground, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.06), lineWidth: 0.5))
        .padding(.horizontal, 20)
    }
}

// MARK: - Stat card

struct StatCard: View {
    let label: String
    let value: String
    var sub: String? = nil
    var wide = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(Theme.secondaryText)
            Text(value).font(.title3.bold().monospacedDigit()).foregroundStyle(Theme.primaryText)
            if let sub { Text(sub).font(.caption2).foregroundStyle(Theme.secondaryText) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.secondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.06), lineWidth: 0.5))
    }
}

// MARK: - Section helpers

func statsGrid2(pad: CGFloat = 20, @ViewBuilder content: () -> some View) -> some View {
    let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    return LazyVGrid(columns: cols, spacing: 12) { content() }.padding(.horizontal, pad)
}

func formatHoursMinutes(_ seconds: Int) -> (String, String) {
    let h = seconds / 3600; let m = (seconds % 3600) / 60
    return (h > 0 ? "\(h) 小时" : "\(m) 分钟", h > 0 ? "\(m) 分钟" : "")
}

func formatDuration(_ seconds: Int) -> String {
    let h = seconds / 3600; let m = (seconds % 3600) / 60; let s = seconds % 60
    if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
    return String(format: "%d:%02d", m, s)
}

struct GenreBreakdownChart: View {
    let data: [GenreBucket]

    var body: some View {
        if #available(iOS 17.0, *) {
            sectorChart
        } else {
            barChart
        }
    }

    @available(iOS 17.0, *)
    private var sectorChart: some View {
        Chart(data) { bucket in
            SectorMark(angle: .value("Count", bucket.count), angularInset: 2)
                .foregroundStyle(by: .value("Genre", bucket.genre))
                .cornerRadius(4)
        }
        .chartLegend(position: .bottom, alignment: .leading)
    }

    private var barChart: some View {
        Chart(data) { bucket in
            BarMark(x: .value("Count", bucket.count), y: .value("Genre", bucket.genre))
                .foregroundStyle(Theme.accent.gradient)
        }
    }
}

// MARK: - Top entry row

struct TopEntryRow: View {
    let rank: Int
    let entry: TopEntry
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 20, alignment: .center)

            ArtworkView(coverArtID: entry.coverArt, size: 80, cornerRadius: 6)
                .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.footnote.weight(.medium)).foregroundStyle(Theme.primaryText).lineLimit(1)
                if !entry.subtitle.isEmpty {
                    Text(entry.subtitle).font(.caption2).foregroundStyle(Theme.secondaryText).lineLimit(1)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text("\(entry.plays)").font(.footnote.bold().monospacedDigit()).foregroundStyle(Theme.primaryText)
                Text(formatDuration(entry.totalDuration)).font(.caption2.monospacedDigit()).foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
    }
}

// MARK: - Chart wrapper

struct ChartCard<C: View>: View {
    let title: String
    @ViewBuilder var chart: () -> C

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.secondaryText).padding(.horizontal, 20)
            chart().frame(height: 160).padding(.horizontal, 20)
        }
    }
}

// MARK: - All Time Stats

struct AllTimeStatsSection: View {
    var vm: StatsViewModel
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // stat grid
            statsGrid2 {
                let (listenVal, listenSub) = formatHoursMinutes(vm.totalSeconds)
                StatCard(label: "总播放次数", value: "\(vm.totalPlays)")
                StatCard(label: "收听时长", value: listenVal, sub: listenSub.isEmpty ? nil : listenSub)
                StatCard(label: "不重复歌曲", value: "\(vm.uniqueSongs)")
                StatCard(label: "不重复专辑", value: "\(vm.uniqueAlbums)")
                StatCard(label: "不重复艺人", value: "\(vm.uniqueArtists)")
                StatCard(label: "日均播放", value: String(format: "%.1f", vm.avgPlaysPerDay), sub: "\(vm.periodDays) 天")
                StatCard(label: "最常听流派", value: vm.topGenre)
                StatCard(label: "当前连续", value: "\(vm.streak) 天", sub: "最高：\(vm.longestStreak) 天")
            }

            // charts
            if !vm.hourlyData.isEmpty {
                ChartCard(title: "时段分布") {
                    Chart(vm.hourlyData) { b in
                        BarMark(x: .value("Hour", b.id), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                    .chartXAxis {
                        AxisMarks(values: [0, 6, 12, 18, 23]) { v in
                            AxisValueLabel { if let i = v.as(Int.self) { Text("\(i)h").font(.caption2) } }
                        }
                    }
                }
            }

            if !vm.dayOfWeekData.isEmpty {
                ChartCard(title: "星期分布") {
                    Chart(vm.dayOfWeekData) { b in
                        BarMark(x: .value("Day", b.label), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                }
            }

            if !vm.genreData.isEmpty {
                ChartCard(title: "流派分布") {
                    GenreBreakdownChart(data: vm.genreData)
                }
            }

            topSection(title: "最常听歌曲", entries: vm.topSongs, limit: 10)
            topSection(title: "最常听艺人", entries: vm.topArtists, limit: 10)
            topSection(title: "最常听专辑", entries: vm.topAlbums, limit: 10)
        }
    }

    func topSection(title: String, entries: [TopEntry], limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).foregroundStyle(Theme.primaryText).padding(.horizontal, 20)
            ForEach(Array(entries.prefix(limit).enumerated()), id: \.element.id) { i, e in
                TopEntryRow(rank: i + 1, entry: e)
                Divider().background(Theme.secondaryText.opacity(0.1)).padding(.leading, 72)
            }
        }
    }
}

// MARK: - Daily Stats

struct DailyStatsSection: View {
    var vm: StatsViewModel

    var body: some View {
        VStack(spacing: 24) {
            statsGrid2 {
                StatCard(label: "总播放次数", value: "\(vm.totalPlays)")
                let (v, s) = formatHoursMinutes(vm.totalSeconds)
                StatCard(label: "收听时长", value: v, sub: s.isEmpty ? nil : s)
                StatCard(label: "不重复歌曲", value: "\(vm.uniqueSongs)")
                StatCard(label: "不重复艺人", value: "\(vm.uniqueArtists)")
                StatCard(label: "不重复专辑", value: "\(vm.uniqueAlbums)")
                StatCard(label: "收听次数", value: "\(vm.sessions)")
                StatCard(label: "平均曲目时长", value: formatDuration(Int(vm.avgTrackLength)))
                StatCard(label: "最长单次收听", value: formatDuration(vm.longestSession))
            }

            if !vm.hourlyData.isEmpty {
                ChartCard(title: "每小时播放") {
                    Chart(vm.hourlyData) { b in
                        BarMark(x: .value("Hour", b.id), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                }
            }

            if !vm.genreData.isEmpty {
                ChartCard(title: "流派分布") {
                    GenreBreakdownChart(data: vm.genreData)
                }
            }

            topSection(title: "最常听歌曲", entries: vm.topSongs, limit: 10)
            topSection(title: "最常听艺人", entries: vm.topArtists, limit: 10)
            topSection(title: "最常听专辑", entries: vm.topAlbums, limit: 10)
        }
    }

    func topSection(title: String, entries: [TopEntry], limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).foregroundStyle(Theme.primaryText).padding(.horizontal, 20)
            ForEach(Array(entries.prefix(limit).enumerated()), id: \.element.id) { i, e in
                TopEntryRow(rank: i + 1, entry: e)
                Divider().background(Theme.secondaryText.opacity(0.1)).padding(.leading, 72)
            }
        }
    }
}

// MARK: - Weekly Stats

struct WeeklyStatsSection: View {
    var vm: StatsViewModel

    var body: some View {
        VStack(spacing: 24) {
            statsGrid2 {
                StatCard(label: "播放曲目数", value: "\(vm.totalPlays)")
                let (v, s) = formatHoursMinutes(vm.totalSeconds)
                StatCard(label: "收听时长", value: v, sub: s.isEmpty ? nil : s)
                StatCard(label: "不重复歌曲", value: "\(vm.uniqueSongs)")
                StatCard(label: "不重复艺人", value: "\(vm.uniqueArtists)")
                StatCard(label: "不重复专辑", value: "\(vm.uniqueAlbums)")
                StatCard(label: "日均曲目", value: String(format: "%.1f", vm.avgTracksPerDay))
            }

            if !vm.dailyData.isEmpty {
                ChartCard(title: "每日收听") {
                    Chart(vm.dailyData) { b in
                        BarMark(x: .value("Day", b.date, unit: .day), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                    .chartXAxis { AxisMarks(values: .stride(by: .day)) { AxisValueLabel(format: .dateTime.weekday(.abbreviated)) } }
                }
            }

            if !vm.genreData.isEmpty {
                ChartCard(title: "流派分布") {
                    GenreBreakdownChart(data: vm.genreData)
                }
            }

            if !vm.dailyData.isEmpty {
                ChartCard(title: "每日收听时长（分钟）") {
                    Chart(vm.dailyData) { b in
                        BarMark(x: .value("Day", b.date, unit: .day), y: .value("Minutes", b.minutes))
                            .foregroundStyle(Theme.accent.opacity(0.7).gradient)
                    }
                    .chartXAxis { AxisMarks(values: .stride(by: .day)) { AxisValueLabel(format: .dateTime.weekday(.abbreviated)) } }
                }
            }

            if !vm.hourlyData.isEmpty {
                ChartCard(title: "每小时活跃度") {
                    Chart(vm.hourlyData) { b in
                        LineMark(x: .value("Hour", b.id), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent)
                        AreaMark(x: .value("Hour", b.id), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.opacity(0.2).gradient)
                    }
                }
            }

            topSection(title: "最常听歌曲", entries: vm.topSongs, limit: 10)
            topSection(title: "最常听艺人", entries: vm.topArtists, limit: 10)
            topSection(title: "最常听专辑", entries: vm.topAlbums, limit: 10)
        }
    }

    func topSection(title: String, entries: [TopEntry], limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).foregroundStyle(Theme.primaryText).padding(.horizontal, 20)
            ForEach(Array(entries.prefix(limit).enumerated()), id: \.element.id) { i, e in
                TopEntryRow(rank: i + 1, entry: e)
                Divider().background(Theme.secondaryText.opacity(0.1)).padding(.leading, 72)
            }
        }
    }
}

// MARK: - Monthly Stats

struct MonthlyStatsSection: View {
    var vm: StatsViewModel

    var body: some View {
        VStack(spacing: 24) {
            statsGrid2 {
                StatCard(label: "播放曲目数", value: "\(vm.totalPlays)")
                let (v, s) = formatHoursMinutes(vm.totalSeconds)
                StatCard(label: "收听时长", value: v, sub: s.isEmpty ? nil : s)
                StatCard(label: "不重复专辑", value: "\(vm.uniqueAlbums)")
                StatCard(label: "不重复艺人", value: "\(vm.uniqueArtists)")
                StatCard(label: "日均曲目", value: String(format: "%.1f", vm.avgTracksPerDay))
                StatCard(label: "日均收听", value: String(format: "%.0f 分钟", vm.avgListenPerDay))
                StatCard(label: "最长连续", value: "\(vm.streak) 天")
            }

            if !vm.dailyData.isEmpty {
                ChartCard(title: "每日活跃度") {
                    Chart(vm.dailyData) { b in
                        BarMark(x: .value("Day", b.date, unit: .day), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                    .chartXAxis { AxisMarks(values: .stride(by: .day, count: 7)) { AxisValueLabel(format: .dateTime.day()) } }
                }
            }

            if !vm.genreData.isEmpty {
                ChartCard(title: "流派分布") {
                    GenreBreakdownChart(data: vm.genreData)
                }
            }

            if !vm.dailyData.isEmpty {
                ChartCard(title: "每日收听时长（分钟）") {
                    Chart(vm.dailyData) { b in
                        BarMark(x: .value("Day", b.date, unit: .day), y: .value("Minutes", b.minutes))
                            .foregroundStyle(Theme.accent.opacity(0.7).gradient)
                    }
                }
            }

            topSection(title: "最常听歌曲", entries: vm.topSongs, limit: 10)
            topSection(title: "最常听艺人", entries: vm.topArtists, limit: 10)
            topSection(title: "最常听专辑", entries: vm.topAlbums, limit: 10)
        }
    }

    func topSection(title: String, entries: [TopEntry], limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).foregroundStyle(Theme.primaryText).padding(.horizontal, 20)
            ForEach(Array(entries.prefix(limit).enumerated()), id: \.element.id) { i, e in
                TopEntryRow(rank: i + 1, entry: e)
                Divider().background(Theme.secondaryText.opacity(0.1)).padding(.leading, 72)
            }
        }
    }
}

// MARK: - Yearly Stats

struct YearlyStatsSection: View {
    var vm: StatsViewModel

    var body: some View {
        VStack(spacing: 24) {
            statsGrid2 {
                StatCard(label: "播放曲目数", value: "\(vm.totalPlays)")
                let (v, s) = formatHoursMinutes(vm.totalSeconds)
                StatCard(label: "收听时长", value: v, sub: s.isEmpty ? nil : s)
                StatCard(label: "不重复专辑", value: "\(vm.uniqueAlbums)")
                StatCard(label: "不重复艺人", value: "\(vm.uniqueArtists)")
                StatCard(label: "不重复歌曲", value: "\(vm.uniqueSongs)")
                StatCard(label: "活跃天数", value: "\(vm.activeDays)", sub: "占全年 \(Int(Double(vm.activeDays)/3.65))%")
                StatCard(label: "最佳月份", value: vm.bestMonth, sub: "\(vm.bestMonthCount) 次播放")
                StatCard(label: "月均曲目", value: String(format: "%.0f", vm.avgTracksPerMonth))
                StatCard(label: "最长连续", value: "\(vm.longestStreak) 天")
            }

            if !vm.monthlyData.isEmpty {
                ChartCard(title: "每月播放") {
                    Chart(vm.monthlyData) { b in
                        BarMark(x: .value("Month", b.label), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                }

                ChartCard(title: "每月收听时长（分钟）") {
                    Chart(vm.monthlyData) { b in
                        BarMark(x: .value("Month", b.label), y: .value("Minutes", b.minutes))
                            .foregroundStyle(Theme.accent.opacity(0.7).gradient)
                    }
                }
            }

            if !vm.dayOfWeekData.isEmpty {
                ChartCard(title: "星期活跃度") {
                    Chart(vm.dayOfWeekData) { b in
                        BarMark(x: .value("Day", b.label), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                }
            }

            if !vm.hourlyData.isEmpty {
                ChartCard(title: "时段活跃度") {
                    Chart(vm.hourlyData) { b in
                        LineMark(x: .value("Hour", b.id), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent)
                        AreaMark(x: .value("Hour", b.id), y: .value("Plays", b.count))
                            .foregroundStyle(Theme.accent.opacity(0.2).gradient)
                    }
                }
            }

            if !vm.genreData.isEmpty {
                ChartCard(title: "流派分布") {
                    GenreBreakdownChart(data: vm.genreData)
                }

                ChartCard(title: "流派播放次数") {
                    Chart(vm.genreData) { b in
                        BarMark(x: .value("Count", b.count), y: .value("Genre", b.genre))
                            .foregroundStyle(Theme.accent.gradient)
                    }
                }
            }

            topSection(title: "最常听歌曲", entries: vm.topSongs, limit: 15)
            topSection(title: "最常听艺人", entries: vm.topArtists, limit: 15)
            topSection(title: "最常听专辑", entries: vm.topAlbums, limit: 15)
        }
    }

    func topSection(title: String, entries: [TopEntry], limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).foregroundStyle(Theme.primaryText).padding(.horizontal, 20)
            ForEach(Array(entries.prefix(limit).enumerated()), id: \.element.id) { i, e in
                TopEntryRow(rank: i + 1, entry: e)
                Divider().background(Theme.secondaryText.opacity(0.1)).padding(.leading, 72)
            }
        }
    }
}

private func localizedPeriodName(_ raw: String) -> String {
    switch raw {
    case "All Time": return "全部"
    case "Daily": return "按日"
    case "Weekly": return "按周"
    case "Monthly": return "按月"
    case "Yearly": return "按年"
    default: return raw
    }
}

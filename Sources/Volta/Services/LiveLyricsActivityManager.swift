import Combine
import Foundation

#if os(iOS)
import UIKit
#endif

#if canImport(ActivityKit)
import ActivityKit
#endif

#if canImport(VoltaLiveActivitySupport)
import VoltaLiveActivitySupport
#endif

enum LiveLyricsPreferences {
    static let enabledKey = "liveLyricsActivityEnabled"
}

@MainActor
final class LiveLyricsActivityManager {
    static let shared = LiveLyricsActivityManager()

    private weak var appState: AppState?
    private var controller: LockScreenLyricsController?

    private init() {}

    func connect(appState: AppState) {
        guard self.appState !== appState else { return }
        self.appState = appState
        controller = LockScreenLyricsController(appState: appState)
    }

    func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: LiveLyricsPreferences.enabledKey)
        controller?.setEnabled(enabled)
    }
}

@MainActor
private final class LockScreenLyricsController {
    private struct LyricGroup {
        let time: TimeInterval
        let text: String
    }

    private weak var appState: AppState?
    private let audio: AudioPlayer
    private var cancellables: Set<AnyCancellable> = []
    private var songTask: Task<Void, Never>?
    private var lyricGroups: [LyricGroup] = []
    private var lyricsSongID: String?
    private var lastPublishedLine: String?

    private var isEnabled: Bool {
        UserDefaults.standard.object(forKey: LiveLyricsPreferences.enabledKey) as? Bool ?? true
    }

    init(appState: AppState) {
        self.appState = appState
        audio = appState.audioPlayer
        Task { @MainActor in
            await Self.endAllLiveActivities()
        }
        observePlayback()
        handleSongChange(audio.currentSong)
    }

    deinit {
        songTask?.cancel()
    }

    func setEnabled(_ enabled: Bool) {
        lastPublishedLine = nil
        if enabled {
            loadLyricsForCurrentSong()
        } else {
            lyricGroups = []
            lyricsSongID = nil
            songTask?.cancel()
            audio.setLockScreenLyric(nil)
        }
        Task { @MainActor in
            await Self.endAllLiveActivities()
        }
    }

    private func observePlayback() {
        audio.$currentSong
            .sink { [weak self] song in
                Task { @MainActor [weak self] in
                    self?.handleSongChange(song)
                }
            }
            .store(in: &cancellables)

        Publishers.CombineLatest3(
            audio.$currentTime,
            audio.$isPlaying,
            audio.$hasActivePlaybackSession
        )
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshLockScreenLyric()
                }
            }
            .store(in: &cancellables)

        appState?.$client
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self,
                          self.isEnabled,
                          let songID = self.audio.currentSong?.id,
                          self.lyricsSongID != songID else { return }
                    self.loadLyricsForCurrentSong()
                }
            }
            .store(in: &cancellables)
    }

    private func handleSongChange(_ song: Song?) {
        lyricGroups = []
        lyricsSongID = nil
        lastPublishedLine = nil
        songTask?.cancel()
        audio.setLockScreenLyric(nil)

        guard song != nil, isEnabled else { return }
        loadLyricsForCurrentSong()
    }

    private func loadLyricsForCurrentSong() {
        songTask?.cancel()
        guard isEnabled,
              let song = audio.currentSong else {
            audio.setLockScreenLyric(nil)
            return
        }

        songTask = Task { @MainActor [weak self] in
            guard let self else { return }
            guard !Task.isCancelled,
                  let client = self.appState?.client else { return }

            let lines = await LyricsService.shared.lyrics(for: song, client: client)
            guard !Task.isCancelled,
                  self.isEnabled,
                  self.audio.currentSong?.id == song.id else { return }

            self.lyricGroups = Self.makeGroups(from: lines)
            self.lyricsSongID = song.id
            self.lastPublishedLine = nil

            guard !self.lyricGroups.isEmpty else {
                self.audio.setLockScreenLyric(nil)
                return
            }

            self.refreshLockScreenLyric()
        }
    }

    private func refreshLockScreenLyric() {
        guard isEnabled,
              audio.hasActivePlaybackSession,
              let song = audio.currentSong,
              lyricsSongID == song.id,
              !lyricGroups.isEmpty else { return }

        let elapsed = audio.playbackTimeSnapshot().elapsed
        guard let currentText = resolveLyric(at: elapsed) else {
            if lastPublishedLine != nil {
                lastPublishedLine = nil
                audio.setLockScreenLyric(nil)
            }
            return
        }

        guard lastPublishedLine != currentText else { return }
        lastPublishedLine = currentText
        audio.setLockScreenLyric(currentText)
    }

    private func resolveLyric(at elapsed: TimeInterval) -> String? {
        guard !lyricGroups.isEmpty else { return nil }
        guard let currentIndex = lyricGroups.lastIndex(where: { $0.time <= elapsed + 0.001 }) else {
            return nil
        }
        return lyricGroups[currentIndex].text
    }

    private static func makeGroups(from lines: [LyricLine]) -> [LyricGroup] {
        let timed = lines.enumerated()
            .filter { $0.element.time >= 0 && nonempty($0.element.text) != nil }
            .sorted { lhs, rhs in
                if abs(lhs.element.time - rhs.element.time) <= 0.001 {
                    return lhs.offset < rhs.offset
                }
                return lhs.element.time < rhs.element.time
            }

        var groups: [(time: TimeInterval, lines: [String])] = []
        for item in timed {
            let line = item.element
            guard let text = nonempty(line.text) else { continue }
            if let last = groups.indices.last,
               abs(groups[last].time - line.time) <= 0.001 {
                groups[last].lines.append(text)
            } else {
                groups.append((line.time, [text]))
            }
        }

        return groups.map { group in
            LyricGroup(time: group.time, text: group.lines.first ?? "")
        }
    }

    private static func nonempty(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func endAllLiveActivities() async {
#if os(iOS) && canImport(ActivityKit) && canImport(VoltaLiveActivitySupport)
        if #available(iOS 16.1, *) {
            for existing in Activity<LiveLyricsActivityAttributes>.activities {
                if #available(iOS 16.2, *) {
                    await existing.end(nil, dismissalPolicy: .immediate)
                } else {
                    await existing.end(using: nil, dismissalPolicy: .immediate)
                }
            }
        }
#endif
    }
}

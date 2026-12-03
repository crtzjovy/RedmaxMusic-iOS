import Foundation
import AVFoundation
import MediaPlayer
import UIKit

enum RepeatMode { case off, all, one }

final class Player: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var current: Song?
    @Published var isPlaying = false
    @Published var position: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var shuffle = false
    @Published var repeatMode: RepeatMode = .off
    @Published var queue: [Song] = []
    @Published var index = 0
    @Published var showFull = false
    @Published var sleepMinutes = 0

    var onPlay: ((Song) -> Void)?

    private var audio: AVAudioPlayer?
    private var ticker: Timer?
    private var sleepTimer: Timer?
    private var history: [Int] = []
    private var failures = 0

    override init() {
        super.init()
        setupRemote()
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(onInterruption(_:)),
                       name: AVAudioSession.interruptionNotification, object: nil)
        nc.addObserver(self, selector: #selector(onRoute(_:)),
                       name: AVAudioSession.routeChangeNotification, object: nil)
    }

    // MARK: public controls

    func play(_ songs: [Song], at i: Int) {
        guard songs.indices.contains(i) else { return }
        queue = songs
        history = []
        failures = 0
        load(i, autoplay: true)
    }

    func playShuffled(_ songs: [Song]) {
        guard !songs.isEmpty else { return }
        shuffle = true
        play(songs, at: Int.random(in: 0..<songs.count))
    }

    func playNext(_ song: Song) {
        if queue.isEmpty || current == nil {
            play([song], at: 0)
            return
        }
        queue.insert(song, at: min(index + 1, queue.count))
    }

    func addToQueue(_ song: Song) {
        if queue.isEmpty || current == nil {
            play([song], at: 0)
            return
        }
        queue.append(song)
    }

    func jump(to i: Int) {
        guard queue.indices.contains(i) else { return }
        history.append(index)
        load(i, autoplay: true)
    }

    func toggle() {
        if isPlaying { pause() } else { resume() }
    }

    func resume() {
        guard let a = audio else { return }
        activateSession()
        a.play()
        isPlaying = true
        startTicker()
        updateNowPlaying()
    }

    func pause() {
        audio?.pause()
        isPlaying = false
        stopTicker()
        if let a = audio { position = a.currentTime }
        updateNowPlaying()
    }

    func seek(_ t: TimeInterval) {
        guard let a = audio else { return }
        let target = max(0, min(t, max(duration - 0.1, 0)))
        a.currentTime = target
        position = target
        updateNowPlaying()
    }

    func next(auto: Bool = false) {
        guard !queue.isEmpty else { return }
        if auto && repeatMode == .one {
            load(index, autoplay: true)
            return
        }
        if shuffle && queue.count > 1 {
            var n = index
            while n == index { n = Int.random(in: 0..<queue.count) }
            history.append(index)
            load(n, autoplay: true)
            return
        }
        var n = index + 1
        if n >= queue.count {
            if repeatMode == .all || !auto {
                n = 0
            } else {
                stopAtEnd()
                return
            }
        }
        history.append(index)
        load(n, autoplay: true)
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if position > 3 {
            seek(0)
            return
        }
        if let h = history.popLast() {
            load(h, autoplay: true)
        } else {
            load((index - 1 + queue.count) % queue.count, autoplay: true)
        }
    }

    func cycleRepeat() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func setSleep(_ minutes: Int) {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepMinutes = minutes
        guard minutes > 0 else { return }
        let t = Timer(timeInterval: TimeInterval(minutes * 60), repeats: false) { [weak self] _ in
            self?.pause()
            self?.sleepMinutes = 0
        }
        RunLoop.main.add(t, forMode: .common)
        sleepTimer = t
    }

    // MARK: loading

    private func load(_ i: Int, autoplay: Bool) {
        guard queue.indices.contains(i) else { return }
        let song = queue[i]
        do {
            let p = try AVAudioPlayer(contentsOf: song.url)
            p.delegate = self
            p.prepareToPlay()
            audio = p
            index = i
            current = song
            duration = p.duration
            position = 0
            failures = 0
            if autoplay {
                activateSession()
                p.play()
                isPlaying = true
                startTicker()
                onPlay?(song)
            }
            updateNowPlaying()
            Art.load(song) { [weak self] _ in
                guard let self = self, self.current?.id == song.id else { return }
                self.updateNowPlaying()
            }
        } catch {
            failures += 1
            if autoplay && failures < queue.count {
                next(auto: true)
            } else {
                isPlaying = false
                stopTicker()
            }
        }
    }

    private func stopAtEnd() {
        audio?.stop()
        audio?.currentTime = 0
        audio?.prepareToPlay()
        isPlaying = false
        position = 0
        stopTicker()
        updateNowPlaying()
    }

    // MARK: AVAudioPlayerDelegate

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { self.next(auto: true) }
    }

    // MARK: session, timer, remote

    private func activateSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [])
        try? s.setActive(true)
    }

    private func startTicker() {
        stopTicker()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self, let a = self.audio else { return }
            self.position = a.currentTime
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func setupRemote() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            self?.resume()
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            self?.pause()
            return .success
        }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.toggle()
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in
            self?.next()
            return .success
        }
        c.previousTrackCommand.addTarget { [weak self] _ in
            self?.previous()
            return .success
        }
        c.changePlaybackPositionCommand.isEnabled = true
        c.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let e = event as? MPChangePlaybackPositionCommandEvent {
                self?.seek(e.positionTime)
            }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard let s = current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: s.title,
            MPMediaItemPropertyArtist: s.artist,
            MPMediaItemPropertyAlbumTitle: s.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: audio?.currentTime ?? 0,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let img = Art.cached(s) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    @objc private func onInterruption(_ n: Notification) {
        guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        let optRaw = n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
        DispatchQueue.main.async {
            if type == .began {
                self.pause()
            } else if let o = optRaw,
                      AVAudioSession.InterruptionOptions(rawValue: o).contains(.shouldResume) {
                self.resume()
            }
        }
    }

    @objc private func onRoute(_ n: Notification) {
        guard let raw = n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else { return }
        if reason == .oldDeviceUnavailable {
            DispatchQueue.main.async { self.pause() }
        }
    }
}

import Foundation
import AVFoundation
import UIKit

struct ArtistGroup: Identifiable {
    let id: String
    let songs: [Song]
    var name: String { id }
}

final class Library: ObservableObject {
    static let documents: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    static let exts: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "aif", "aiff", "caf"]

    @Published var songs: [Song] = []
    @Published var scanning = false
    @Published var state = SavedState() {
        didSet { saveState() }
    }

    private let supportDir: URL
    private var metaCache: [String: Meta] = [:]
    private let scanQueue = DispatchQueue(label: "redmax.scan")

    private var stateURL: URL { supportDir.appendingPathComponent("state.json") }
    private var metaURL: URL { supportDir.appendingPathComponent("meta.json") }

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        supportDir = base.appendingPathComponent("Redmax", isDirectory: true)
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: stateURL),
           let s = try? JSONDecoder().decode(SavedState.self, from: d) {
            state = s
        }
        if let d = try? Data(contentsOf: metaURL),
           let m = try? JSONDecoder().decode([String: Meta].self, from: d) {
            metaCache = m
        }
    }

    // MARK: saving

    private func saveState() {
        if let d = try? JSONEncoder().encode(state) {
            try? d.write(to: stateURL, options: .atomic)
        }
    }

    private func saveMeta() {
        if let d = try? JSONEncoder().encode(metaCache) {
            try? d.write(to: metaURL, options: .atomic)
        }
    }

    // MARK: scanning

    func rescan() {
        DispatchQueue.main.async { self.scanning = true }
        scanQueue.async { [weak self] in
            guard let self = self else { return }
            let fm = FileManager.default
            let root = Library.documents
            let rootPath = root.resolvingSymlinksInPath().path
            var found: [Song] = []
            var cache = self.metaCache
            var seen = Set<String>()
            let keys: [URLResourceKey] = [.creationDateKey]
            if let en = fm.enumerator(at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) {
                for case let url as URL in en {
                    guard Library.exts.contains(url.pathExtension.lowercased()) else { continue }
                    let full = url.resolvingSymlinksInPath().path
                    guard full.hasPrefix(rootPath) else { continue }
                    var rel = String(full.dropFirst(rootPath.count))
                    if rel.hasPrefix("/") { rel.removeFirst() }
                    seen.insert(rel)
                    let meta: Meta
                    if let m = cache[rel] {
                        meta = m
                    } else {
                        let added = (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date()
                        meta = Library.readMeta(url: url, added: added)
                        cache[rel] = meta
                    }
                    found.append(Song(id: rel, title: meta.title, artist: meta.artist,
                                      album: meta.album, duration: meta.duration, addedAt: meta.added))
                }
            }
            cache = cache.filter { seen.contains($0.key) }
            self.metaCache = cache
            self.saveMeta()
            found.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            DispatchQueue.main.async {
                self.songs = found
                self.scanning = false
            }
        }
    }

    private static func readMeta(url: URL, added: Date) -> Meta {
        let asset = AVURLAsset(url: url)
        var title = "", artist = "", album = ""
        for item in asset.commonMetadata {
            guard let key = item.commonKey else { continue }
            let value = (item.stringValue ?? "").trimmingCharacters(in: .whitespaces)
            if value.isEmpty { continue }
            if key == AVMetadataKey.commonKeyTitle { title = value }
            else if key == AVMetadataKey.commonKeyArtist { artist = value }
            else if key == AVMetadataKey.commonKeyAlbumName { album = value }
        }
        let base = url.deletingPathExtension().lastPathComponent
        if title.isEmpty {
            let parts = base.components(separatedBy: " - ")
            if parts.count >= 2 {
                if artist.isEmpty { artist = parts[0].trimmingCharacters(in: .whitespaces) }
                title = parts.dropFirst().joined(separator: " - ").trimmingCharacters(in: .whitespaces)
            } else {
                title = base.replacingOccurrences(of: "_", with: " ")
            }
        }
        if artist.isEmpty { artist = "Unknown artist" }
        if album.isEmpty { album = "Unknown album" }
        var dur = CMTimeGetSeconds(asset.duration)
        if dur.isNaN || dur.isInfinite || dur <= 0 {
            dur = (try? AVAudioPlayer(contentsOf: url))?.duration ?? 0
        }
        return Meta(title: title, artist: artist, album: album, duration: dur, added: added)
    }

    // MARK: import / delete

    func importFiles(_ urls: [URL]) {
        scanQueue.async { [weak self] in
            guard let self = self else { return }
            let fm = FileManager.default
            let dest = Library.documents.appendingPathComponent("Music", isDirectory: true)
            try? fm.createDirectory(at: dest, withIntermediateDirectories: true)
            for u in urls {
                let ok = u.startAccessingSecurityScopedResource()
                let target = dest.appendingPathComponent(u.lastPathComponent)
                if !fm.fileExists(atPath: target.path) {
                    try? fm.copyItem(at: u, to: target)
                }
                if ok { u.stopAccessingSecurityScopedResource() }
            }
            DispatchQueue.main.async { self.rescan() }
        }
    }

    func delete(_ song: Song) {
        try? FileManager.default.removeItem(at: song.url)
        state.favorites.removeAll { $0 == song.id }
        for i in state.playlists.indices {
            state.playlists[i].songIDs.removeAll { $0 == song.id }
        }
        songs.removeAll { $0.id == song.id }
        rescan()
    }

    // MARK: derived lists

    func songs(for ids: [String]) -> [Song] {
        let map = Dictionary(songs.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return ids.compactMap { map[$0] }
    }

    var favoriteSongs: [Song] { songs(for: state.favorites) }

    var artists: [ArtistGroup] {
        let grouped = Dictionary(grouping: songs, by: { $0.artist })
        return grouped
            .map { ArtistGroup(id: $0.key, songs: $0.value) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: favorites / plays

    func isFavorite(_ s: Song) -> Bool { state.favorites.contains(s.id) }

    func toggleFavorite(_ s: Song) {
        if let i = state.favorites.firstIndex(of: s.id) {
            state.favorites.remove(at: i)
        } else {
            state.favorites.append(s.id)
        }
    }

    func markPlayed(_ s: Song) {
        state.plays[s.id, default: 0] += 1
        state.lastPlayed[s.id] = Date()
    }

    // MARK: playlists

    func addPlaylist(_ name: String) {
        state.playlists.append(Playlist(name: name))
    }

    func rename(_ pl: Playlist, to name: String) {
        if let i = state.playlists.firstIndex(where: { $0.id == pl.id }) {
            state.playlists[i].name = name
        }
    }

    func deletePlaylist(_ pl: Playlist) {
        state.playlists.removeAll { $0.id == pl.id }
    }

    func add(_ s: Song, to pl: Playlist) {
        if let i = state.playlists.firstIndex(where: { $0.id == pl.id }),
           !state.playlists[i].songIDs.contains(s.id) {
            state.playlists[i].songIDs.append(s.id)
        }
    }

    func remove(_ s: Song, from pl: Playlist) {
        if let i = state.playlists.firstIndex(where: { $0.id == pl.id }) {
            state.playlists[i].songIDs.removeAll { $0 == s.id }
        }
    }
}

import SwiftUI
import UIKit

struct Song: Identifiable, Hashable {
    let id: String            // path relative to the Documents folder
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var addedAt: Date

    var url: URL { Library.documents.appendingPathComponent(id) }
}

struct Playlist: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var songIDs: [String] = []
}

struct SavedState: Codable {
    var favorites: [String] = []
    var plays: [String: Int] = [:]
    var lastPlayed: [String: Date] = [:]
    var playlists: [Playlist] = []
}

struct Meta: Codable {
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var added: Date
}

enum Theme {
    static let accent = Color(red: 0.898, green: 0.157, blue: 0.231)   // #E5283B
    static let bg = Color(red: 0.07, green: 0.07, blue: 0.07)
    static let card = Color(red: 0.11, green: 0.11, blue: 0.11)
    static let sub = Color(white: 0.62)
}

func formatTime(_ t: TimeInterval) -> String {
    if t.isNaN || t.isInfinite || t < 0 { return "0:00" }
    let s = Int(t)
    return String(format: "%d:%02d", s / 60, s % 60)
}

func stableHash(_ s: String) -> Int {
    var h = 7
    for u in s.unicodeScalars { h = (h &* 31 &+ Int(u.value)) % 100_003 }
    return h
}

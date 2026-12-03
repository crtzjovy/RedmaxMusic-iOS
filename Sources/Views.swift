import SwiftUI
import UniformTypeIdentifiers

// MARK: - Artwork

struct ArtView: View {
    let song: Song
    var size: CGFloat = 48
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image = image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .cornerRadius(size > 120 ? 14 : 6)
        .onAppear { fetch() }
        .onChange(of: song.id) { _ in
            image = nil
            fetch()
        }
    }

    private var placeholder: some View {
        let h = Double(stableHash(song.album + song.artist) % 360) / 360.0
        return ZStack {
            LinearGradient(colors: [Color(hue: h, saturation: 0.6, brightness: 0.55),
                                    Color(hue: h, saturation: 0.7, brightness: 0.30)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(String(song.title.prefix(1)).uppercased())
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundColor(Color.white.opacity(0.9))
        }
    }

    private func fetch() {
        Art.load(song) { img in
            image = img
        }
    }
}

// MARK: - Mini player

struct MiniPlayer: View {
    @EnvironmentObject var player: Player

    var body: some View {
        if let s = player.current {
            VStack(spacing: 0) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Color.white.opacity(0.12))
                        Rectangle().fill(Theme.accent)
                            .frame(width: g.size.width * CGFloat(player.duration > 0 ? min(player.position / player.duration, 1) : 0))
                    }
                }
                .frame(height: 2)
                HStack(spacing: 12) {
                    ArtView(song: s, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(s.artist).font(.caption).foregroundColor(Theme.sub).lineLimit(1)
                    }
                    Spacer()
                    Button { player.toggle() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3).foregroundColor(.white).frame(width: 44, height: 44)
                    }
                    Button { player.next() } label: {
                        Image(systemName: "forward.fill")
                            .font(.title3).foregroundColor(.white).frame(width: 44, height: 44)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .background(Theme.card)
            .contentShape(Rectangle())
            .onTapGesture { player.showFull = true }
        }
    }
}

struct MiniPlayerInset: ViewModifier {
    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            MiniPlayer()
        }
    }
}

extension View {
    func miniPlayerInset() -> some View { modifier(MiniPlayerInset()) }
}

// MARK: - Song rows and lists

struct SongRow: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var player: Player
    let song: Song

    var body: some View {
        HStack(spacing: 12) {
            ArtView(song: song, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(.body)
                    .lineLimit(1)
                    .foregroundColor(player.current?.id == song.id ? Theme.accent : Color.primary)
                Text(song.artist)
                    .font(.caption)
                    .foregroundColor(Theme.sub)
                    .lineLimit(1)
            }
            Spacer()
            if lib.isFavorite(song) {
                Image(systemName: "heart.fill").font(.caption).foregroundColor(Theme.accent)
            }
            Text(formatTime(song.duration))
                .font(.caption).foregroundColor(Theme.sub).monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}

struct SongListView: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var player: Player
    let songs: [Song]
    var playlist: Playlist? = nil
    var emptyText: String = "No songs here yet."
    @State private var toDelete: Song?

    var body: some View {
        Group {
            if songs.isEmpty {
                VStack {
                    Spacer()
                    Text(emptyText)
                        .foregroundColor(Theme.sub)
                        .multilineTextAlignment(.center)
                        .padding(30)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List {
                    ForEach(Array(songs.enumerated()), id: \.element.id) { i, song in
                        SongRow(song: song)
                            .onTapGesture { player.play(songs, at: i) }
                            .contextMenu { menu(song, index: i) }
                            .swipeActions(edge: .trailing) {
                                Button { lib.toggleFavorite(song) } label: {
                                    Label("Favorite", systemImage: "heart")
                                }
                                .tint(Theme.accent)
                            }
                    }
                }
                .listStyle(.plain)
            }
        }
        .miniPlayerInset()
        .confirmationDialog("Delete this song from the phone?",
                            isPresented: Binding(get: { toDelete != nil },
                                                 set: { if !$0 { toDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete from phone", role: .destructive) {
                if let s = toDelete { lib.delete(s) }
                toDelete = nil
            }
            Button("Cancel", role: .cancel) { toDelete = nil }
        }
    }

    @ViewBuilder
    private func menu(_ song: Song, index: Int) -> some View {
        Button { player.play(songs, at: index) } label: {
            Label("Play", systemImage: "play.fill")
        }
        Button { player.playNext(song) } label: {
            Label("Play next", systemImage: "text.insert")
        }
        Button { player.addToQueue(song) } label: {
            Label("Add to queue", systemImage: "text.append")
        }
        Button { lib.toggleFavorite(song) } label: {
            Label(lib.isFavorite(song) ? "Remove from favorites" : "Add to favorites",
                  systemImage: lib.isFavorite(song) ? "heart.slash" : "heart")
        }
        Menu {
            if lib.state.playlists.isEmpty {
                Text("Create a playlist in the Playlists tab first")
            }
            ForEach(lib.state.playlists) { pl in
                Button(pl.name) { lib.add(song, to: pl) }
            }
        } label: {
            Label("Add to playlist", systemImage: "music.note.list")
        }
        if let pl = playlist {
            Button { lib.remove(song, from: pl) } label: {
                Label("Remove from this playlist", systemImage: "minus.circle")
            }
        }
        Button(role: .destructive) { toDelete = song } label: {
            Label("Delete from phone", systemImage: "trash")
        }
    }
}

// MARK: - Songs tab

struct EmptyLibrary: View {
    @EnvironmentObject var lib: Library
    @Binding var importing: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "music.note.list").font(.system(size: 54)).foregroundColor(Theme.accent)
                Text("No songs yet").font(.title2.weight(.bold))
                Text("Tap Import songs and pick music from Files, iCloud Drive or Google Drive.")
                    .multilineTextAlignment(.center).foregroundColor(Theme.sub)
                Text("From a PC: plug in the iPhone, open iTunes (or Apple Devices), go to File Sharing, choose Redmax and drag your music in. Then tap Rescan.")
                    .multilineTextAlignment(.center).foregroundColor(Theme.sub).font(.footnote)
                Button { importing = true } label: {
                    Text("Import songs").bold().frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Theme.accent).foregroundColor(.white).cornerRadius(24)
                }
                Button { lib.rescan() } label: {
                    Text("Rescan").foregroundColor(Theme.accent)
                }
            }
            .padding(30)
        }
        .miniPlayerInset()
    }
}

struct SongsTab: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var player: Player
    @State private var mode = 0
    @State private var query = ""
    @State private var importing = false

    private var base: [Song] {
        switch mode {
        case 1:
            return lib.songs.sorted { $0.addedAt > $1.addedAt }
        case 2:
            return lib.songs
                .filter { (lib.state.plays[$0.id] ?? 0) > 0 }
                .sorted { (lib.state.plays[$0.id] ?? 0) > (lib.state.plays[$1.id] ?? 0) }
        default:
            return lib.songs
        }
    }

    private var shown: [Song] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return base }
        return base.filter {
            $0.title.localizedCaseInsensitiveContains(q) ||
            $0.artist.localizedCaseInsensitiveContains(q) ||
            $0.album.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if lib.songs.isEmpty {
                    EmptyLibrary(importing: $importing)
                } else {
                    Picker("", selection: $mode) {
                        Text("All").tag(0)
                        Text("Recent").tag(1)
                        Text("Most played").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.bottom, 6)
                    SongListView(songs: shown,
                                 emptyText: mode == 2 ? "Songs you play will appear here." : "No matching songs.")
                }
            }
            .navigationTitle("Songs")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { player.playShuffled(shown) } label: {
                        Image(systemName: "shuffle")
                    }
                    .disabled(shown.isEmpty)
                    Menu {
                        Button { importing = true } label: {
                            Label("Import songs", systemImage: "square.and.arrow.down")
                        }
                        Button { lib.rescan() } label: {
                            Label("Rescan library", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { lib.importFiles(urls) }
        }
    }
}

// MARK: - Favorites

struct FavoritesTab: View {
    @EnvironmentObject var lib: Library

    var body: some View {
        NavigationView {
            SongListView(songs: lib.favoriteSongs,
                         emptyText: "Long-press a song or swipe it left to add it to your favorites.")
                .navigationTitle("Favorites")
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Artists

struct ArtistsTab: View {
    @EnvironmentObject var lib: Library

    var body: some View {
        NavigationView {
            Group {
                if lib.artists.isEmpty {
                    Text("Import songs to see artists.").foregroundColor(Theme.sub)
                } else {
                    List(lib.artists) { a in
                        NavigationLink(destination:
                            SongListView(songs: a.songs)
                                .navigationTitle(a.name)
                                .navigationBarTitleDisplayMode(.inline)
                        ) {
                            HStack(spacing: 12) {
                                ArtView(song: a.songs[0], size: 48).clipShape(Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(a.name).lineLimit(1)
                                    Text("\(a.songs.count) song\(a.songs.count == 1 ? "" : "s")")
                                        .font(.caption).foregroundColor(Theme.sub)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .miniPlayerInset()
            .navigationTitle("Artists")
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Playlists

enum NameSheetKind: Identifiable {
    case new
    case rename(Playlist)

    var id: String {
        switch self {
        case .new: return "new"
        case .rename(let p): return p.id.uuidString
        }
    }
}

struct NameSheet: View {
    @Environment(\.presentationMode) private var pm
    let title: String
    @State private var text: String
    let onSave: (String) -> Void

    init(title: String, initial: String, onSave: @escaping (String) -> Void) {
        self.title = title
        self._text = State(initialValue: initial)
        self.onSave = onSave
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationView {
            Form {
                TextField("Playlist name", text: $text)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { pm.wrappedValue.dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if !trimmed.isEmpty { onSave(trimmed) }
                        pm.wrappedValue.dismiss()
                    }
                    .disabled(trimmed.isEmpty)
                }
            }
        }
    }
}

struct PlaylistDetail: View {
    @EnvironmentObject var lib: Library
    let id: UUID

    var body: some View {
        let pl = lib.state.playlists.first { $0.id == id }
        SongListView(songs: lib.songs(for: pl?.songIDs ?? []),
                     playlist: pl,
                     emptyText: "This playlist is empty. Long-press a song and choose Add to playlist.")
            .navigationTitle(pl?.name ?? "Playlist")
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct PlaylistsTab: View {
    @EnvironmentObject var lib: Library
    @State private var sheet: NameSheetKind?

    var body: some View {
        NavigationView {
            Group {
                if lib.state.playlists.isEmpty {
                    VStack(spacing: 12) {
                        Text("No playlists yet").foregroundColor(Theme.sub)
                        Button { sheet = .new } label: {
                            Text("Create playlist").bold().padding(.horizontal, 24).padding(.vertical, 10)
                                .background(Theme.accent).foregroundColor(.white).cornerRadius(22)
                        }
                    }
                } else {
                    List {
                        ForEach(lib.state.playlists) { pl in
                            NavigationLink(destination: PlaylistDetail(id: pl.id)) {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 6).fill(Theme.card)
                                        Image(systemName: "music.note.list").foregroundColor(Theme.accent)
                                    }
                                    .frame(width: 48, height: 48)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pl.name).lineLimit(1)
                                        Text("\(pl.songIDs.count) song\(pl.songIDs.count == 1 ? "" : "s")")
                                            .font(.caption).foregroundColor(Theme.sub)
                                    }
                                }
                            }
                            .contextMenu {
                                Button { sheet = .rename(pl) } label: {
                                    Label("Rename", systemImage: "pencil")
                                }
                                Button(role: .destructive) { lib.deletePlaylist(pl) } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { lib.deletePlaylist(pl) } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .miniPlayerInset()
            .navigationTitle("Playlists")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { sheet = .new } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $sheet) { kind in
                switch kind {
                case .new:
                    NameSheet(title: "New playlist", initial: "") { name in
                        lib.addPlaylist(name)
                    }
                case .rename(let pl):
                    NameSheet(title: "Rename playlist", initial: pl.name) { name in
                        lib.rename(pl, to: name)
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Now playing

struct QueueView: View {
    @EnvironmentObject var player: Player
    @Environment(\.presentationMode) private var pm

    var body: some View {
        NavigationView {
            List {
                ForEach(Array(player.queue.enumerated()), id: \.offset) { i, song in
                    HStack(spacing: 12) {
                        ArtView(song: song, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(song.title).lineLimit(1)
                                .foregroundColor(i == player.index ? Theme.accent : Color.primary)
                            Text(song.artist).font(.caption).foregroundColor(Theme.sub).lineLimit(1)
                        }
                        Spacer()
                        if i == player.index {
                            Image(systemName: "speaker.wave.2.fill").foregroundColor(Theme.accent)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { player.jump(to: i) }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Up next")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { pm.wrappedValue.dismiss() }
                }
            }
        }
    }
}

struct NowPlayingView: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var lib: Library
    @State private var scrubbing = false
    @State private var scrubValue: Double = 0
    @State private var showQueue = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if let s = player.current {
                VStack(spacing: 18) {
                    HStack {
                        Button { player.showFull = false } label: {
                            Image(systemName: "chevron.down").font(.title2)
                                .foregroundColor(.white).frame(width: 44, height: 44)
                        }
                        Spacer()
                        Text("Now playing").font(.subheadline).foregroundColor(Theme.sub)
                        Spacer()
                        Button { showQueue = true } label: {
                            Image(systemName: "list.bullet").font(.title3)
                                .foregroundColor(.white).frame(width: 44, height: 44)
                        }
                    }
                    Spacer(minLength: 0)
                    ArtView(song: s, size: min(UIScreen.main.bounds.width - 60, 340))
                        .shadow(color: Color.black.opacity(0.5), radius: 18, y: 8)
                    Spacer(minLength: 0)
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.title).font(.title2.weight(.bold)).lineLimit(2)
                            Text(s.artist).font(.body).foregroundColor(Theme.sub).lineLimit(1)
                        }
                        Spacer()
                        Button { lib.toggleFavorite(s) } label: {
                            Image(systemName: lib.isFavorite(s) ? "heart.fill" : "heart")
                                .font(.title2)
                                .foregroundColor(lib.isFavorite(s) ? Theme.accent : .white)
                                .frame(width: 44, height: 44)
                        }
                    }
                    VStack(spacing: 2) {
                        Slider(
                            value: Binding(
                                get: { scrubbing ? scrubValue : player.position },
                                set: { scrubValue = $0 }),
                            in: 0...max(player.duration, 1),
                            onEditingChanged: { editing in
                                if editing {
                                    scrubValue = player.position
                                    scrubbing = true
                                } else {
                                    player.seek(scrubValue)
                                    scrubbing = false
                                }
                            })
                        .accentColor(Theme.accent)
                        HStack {
                            Text(formatTime(scrubbing ? scrubValue : player.position))
                            Spacer()
                            Text("-" + formatTime(max(player.duration - (scrubbing ? scrubValue : player.position), 0)))
                        }
                        .font(.caption).foregroundColor(Theme.sub).monospacedDigit()
                    }
                    HStack {
                        Button { player.shuffle.toggle() } label: {
                            Image(systemName: "shuffle").font(.title3)
                                .foregroundColor(player.shuffle ? Theme.accent : .white)
                                .frame(width: 48, height: 48)
                        }
                        Spacer()
                        Button { player.previous() } label: {
                            Image(systemName: "backward.fill").font(.title)
                                .foregroundColor(.white).frame(width: 52, height: 52)
                        }
                        Spacer()
                        Button { player.toggle() } label: {
                            ZStack {
                                Circle().fill(Color.white).frame(width: 70, height: 70)
                                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.title).foregroundColor(.black)
                            }
                        }
                        Spacer()
                        Button { player.next() } label: {
                            Image(systemName: "forward.fill").font(.title)
                                .foregroundColor(.white).frame(width: 52, height: 52)
                        }
                        Spacer()
                        Button { player.cycleRepeat() } label: {
                            Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat").font(.title3)
                                .foregroundColor(player.repeatMode == .off ? .white : Theme.accent)
                                .frame(width: 48, height: 48)
                        }
                    }
                    Menu {
                        Button("Off") { player.setSleep(0) }
                        ForEach([15, 30, 45, 60], id: \.self) { m in
                            Button("\(m) minutes") { player.setSleep(m) }
                        }
                    } label: {
                        Label(player.sleepMinutes > 0 ? "Sleep in \(player.sleepMinutes) min" : "Sleep timer",
                              systemImage: "moon.zzz")
                            .font(.footnote)
                            .foregroundColor(player.sleepMinutes > 0 ? Theme.accent : Theme.sub)
                    }
                    .padding(.bottom, 6)
                }
                .padding(.horizontal, 24)
            }
        }
        .sheet(isPresented: $showQueue) {
            QueueView().environmentObject(player).preferredColorScheme(.dark)
        }
    }
}

// MARK: - Root

struct ContentView: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var player: Player

    var body: some View {
        TabView {
            SongsTab().tabItem { Label("Songs", systemImage: "music.note") }
            FavoritesTab().tabItem { Label("Favorites", systemImage: "heart.fill") }
            ArtistsTab().tabItem { Label("Artists", systemImage: "music.mic") }
            PlaylistsTab().tabItem { Label("Playlists", systemImage: "music.note.list") }
        }
        .accentColor(Theme.accent)
        .fullScreenCover(isPresented: $player.showFull) {
            NowPlayingView()
                .environmentObject(player)
                .environmentObject(lib)
                .preferredColorScheme(.dark)
        }
    }
}

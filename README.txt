REDMAX MUSIC FOR iPHONE  (standalone - songs live on the phone)
================================================================
This is a separate project from the Android one. Put it in its OWN GitHub repository.

1) BUILD THE IPA ON GITHUB
   - Create a new repository (e.g. RedmaxMusic-iOS) and upload everything in this folder,
     keeping the folder structure (.github/workflows, Sources, project.yml).
   - Open the Actions tab > "Build iPhone IPA". It starts by itself on every push
     (or press Run workflow). It takes about 3-6 minutes.
   - Open the finished run > Artifacts > RedmaxMusic-ipa > download and unzip to get RedmaxMusic.ipa.

2) INSTALL ON THE iPHONE 13 (Windows PC, free Apple ID)
   The IPA is unsigned, so a sideloading tool signs it with your Apple ID:
   - Install iTunes and iCloud from apple.com (NOT the Microsoft Store versions), then Sideloadly (sideloadly.io).
   - Plug in the iPhone, tap Trust. Drag RedmaxMusic.ipa into Sideloadly, enter your Apple ID, press Start.
   - iPhone: Settings > General > VPN & Device Management > your Apple ID > Trust.
   - iOS 16 or newer: Settings > Privacy & Security > Developer Mode > On (the phone restarts).
   - A free Apple ID app stops opening after 7 days: install it again the same way (your songs and
     playlists stay). A paid Apple Developer account (99 USD/year) lasts a year and allows TestFlight.

3) PUT MUSIC ON THE IPHONE
   - In the app: Songs > + > Import songs, and pick files from Files / iCloud Drive / Google Drive.
   - Or from the PC: iTunes (or Apple Devices) > the iPhone > File Sharing > Redmax > drag in mp3/m4a files,
     then in the app press + > Rescan library.
   - Or in the Files app: On My iPhone > Redmax.
   - Formats: mp3, m4a, aac, wav, flac, aiff, caf.

WHAT IT DOES
   - Songs (All / Recent / Most played), Favorites, Artists, Playlists, search.
   - Mini player and full Now Playing screen: seek bar, shuffle, repeat all / one, previous / next,
     favorite heart, Up next queue, sleep timer.
   - Long-press a song: play next, add to queue, favorite, add to / remove from playlist, delete.
   - Keeps playing with the screen locked or in the background; lock-screen and headphone controls.
   - Album art is read from the song files; otherwise a coloured letter tile.
   - No internet is used. iPhone 13, iOS 15 or newer.

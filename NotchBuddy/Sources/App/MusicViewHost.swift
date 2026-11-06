#if !APPSTORE
import SwiftUI

// The app's side of the Music view (option D): the note in the island's top bar (MusicNoteButton, in IslandHeader) and the `.music` view (MusicViewHost, in
// IslandViewContent), both fed from MusicController and AppState. What they draw takes plain values (MusicViewCard.swift).

extension MusicController {
    /// The note's look now: the running apps, the shown app and whether a track plays (MusicViewRules.noteLook). The island's three callers use it.
    func noteLook(playing: Bool) -> MusicNoteLook {
        MusicViewRules.noteLook(running: runningApps, shown: shownApp, playing: playing)
    }

    /// What a music card shows: card C's card on the overview (MusicCardView) and the Music view share it.
    func cardModel(playing: Bool, onScreen: Bool) -> MusicCardModel {
        let face = MusicCardRules.face(denied: deniedApp, shown: shownApp, lastShown: lastShown)
        guard case .track(let app) = face else { return MusicCardModel(face: face, idleLine: MusicViewRules.idleLine(lastShown: lastShown)) }
        return MusicCardModel(
            face: face,
            title: MusicCardRules.title(trackTitle, app: app),
            subtitle: MusicCardRules.subtitle(artist: artist, album: album),
            playing: playing,
            onScreen: onScreen,
            clock: clock,
            shuffle: shuffle,
            repeatMode: repeatMode,
            volume: volume,
            cover: cover)
    }

    /// What a music card's buttons do: every control goes to the shown app through the controller's one guarded path; Open is a click's.
    var cardActions: MusicCardActions {
        MusicCardActions(
            open: { self.openMusic() },
            openSettings: { self.openAutomationSettings() },
            playPause: { self.playPause() },
            previous: { self.previousTrack() },
            next: { self.nextTrack() },
            seek: { self.seek(toFraction: $0) },
            shuffle: { self.toggleShuffle() },
            cycleRepeat: { self.cycleRepeat() },
            volume: { self.setVolume($0, final: $1) },
            openApp: { self.open($0) })
    }
}

/// The note in the island's top bar, after the folder: shown while Spotify or Apple Music runs; a tap opens the Music view (the house goes back to the overview).
struct MusicNoteButton: View {
    @ObservedObject var state: AppState
    @ObservedObject private var music = MusicController.shared

    var body: some View {
        MusicNoteIcon(look: music.noteLook(playing: state.musicPlaying),
                      selected: state.view == .music,
                      accent: MusicFollow.openApp(shown: music.shownApp, lastShown: music.lastShown)) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { state.view = .music }
        }
    }
}

/// The `.music` view: built only while it is the active view (IslandViewContent), as the shelf's is. While the island is open it tells the controller the view's
/// card is on screen (one read of the shown app; the clock runs only then). When both apps quit it goes back to the overview, as the house would.
struct MusicViewHost: View {
    /// scripts/check-app-binary.sh looks for this marker (24 bytes): the GitHub build has the Music view, the App Store build has none of its code.
    static let marker = "NM_MUSIC_VIEW_IN_TOP_BAR"

    @ObservedObject var state: AppState
    @ObservedObject private var music = MusicController.shared

    var body: some View {
        let onScreen = state.mode == .expanded
        let look = music.noteLook(playing: state.musicPlaying)
        MusicViewContent(model: music.cardModel(playing: state.musicPlaying, onScreen: onScreen), actions: music.cardActions)
            .accessibilityIdentifier(Self.marker)
            .onAppear {
                // Both apps may have quit while the island was folded on this view: it reopens on the overview, not on a view with no note.
                if MusicViewRules.leavesMusicView(onMusicView: state.view == .music, look: look) { state.view = .overview; return }
                music.cardShown(onScreen, place: .view)
            }
            .onChange(of: onScreen) { _, now in music.cardShown(now, place: .view) }
            .onDisappear { music.cardShown(false, place: .view) }
            .onChange(of: look) { _, now in
                guard MusicViewRules.leavesMusicView(onMusicView: state.view == .music, look: now) else { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { state.view = .overview }
            }
    }
}
#endif

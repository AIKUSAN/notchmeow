#if !APPSTORE
import Foundation

// The Music view's rules (option D, the owner's choice of 2026-11-05): the note in the island's top bar, when the view goes back to the
// overview, where a music card is on screen, the idle face's line and the peek on play. Pure Foundation: MusicController and the views (MusicViewHost.swift) apply them.

/// How the note in the top bar looks: absent while neither app runs, plain while one runs, with a dot in the playing app's colour while a track plays.
enum MusicNoteLook: Equatable, Sendable {
    case hidden, plain, playing(MusicApp)
}

/// Where a music card is on screen: card C's card on the overview (the pill's), or the Music view's.
enum MusicCardPlace: Hashable, Sendable {
    case overview, view
}

enum MusicViewRules {
    /// The note shows while Spotify or Apple Music runs (the apps in `running`). A shown app that is playing shows the note with its dot even when `running` does not list it yet (its launch was not seen).
    static func noteLook(running: Set<MusicApp>, shown: MusicApp?, playing: Bool) -> MusicNoteLook {
        if playing, let shown { return .playing(shown) }
        return running.isEmpty ? .hidden : .plain
    }

    /// The colour of the selected note and of the view's idle face: the shown app's, else the last one shown, else Apple Music's (as Open picks it).
    static func accentApp(shown: MusicApp?, lastShown: MusicApp?) -> MusicApp {
        MusicFollow.openApp(shown: shown, lastShown: lastShown)
    }

    /// The Music view goes back to the overview when the note goes (both apps quit while it is open), as the house would take it.
    static func leavesMusicView(onMusicView: Bool, look: MusicNoteLook) -> Bool {
        onMusicView && look == .hidden
    }

    /// A card is on screen while either place shows it: the overview's going does not take the Music view's off screen, nor the other way round.
    static func places(_ current: Set<MusicCardPlace>, _ place: MusicCardPlace, onScreen: Bool) -> Set<MusicCardPlace> {
        var next = current
        if onScreen { next.insert(place) } else { next.remove(place) }
        return next
    }

    /// The idle face's second line: the last app that played since launch (memory only), or no line.
    static func idleLine(lastShown: MusicApp?) -> String? {
        lastShown.map { "Last played in \($0.label)" }
    }

    /// The island peeks when music starts only for the pill's users, as it did before the Music view (without the pill, music never makes it peek).
    static func reveals(pillShown: Bool, wasPlaying: Bool, playing: Bool) -> Bool {
        pillShown && playing && !wasPlaying
    }

    /// Reopening after a fold goes back to the Music view while Spotify or Apple Music still runs (owner's ruling, 2026-11-06), whatever
    /// the user has in sessions (the empty view too). With both apps quit the island opens on the default view. A pending approval is not
    /// decided here: `defaultView()` returns it first, before this rule is asked.
    static func reopensOnMusicView(foldedOnMusicView: Bool, look: MusicNoteLook) -> Bool {
        foldedOnMusicView && look != .hidden
    }
}
#endif

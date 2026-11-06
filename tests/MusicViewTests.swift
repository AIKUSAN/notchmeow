import Foundation

// The Music view's rules (MusicViewRules.swift, option D): the note's three looks, its colour, when the view goes back to the overview, where a card is on screen,
// the idle line and the peek on play. Run it through scripts/test-music-view.sh.

@main
enum MusicViewTests {
    @MainActor static func main() {
        CT.section("the note: absent while neither app runs, plain while one runs, a dot in the playing app's colour")
        CT.check("both closed", MusicViewRules.noteLook(running: [], shown: nil, playing: false), .hidden)
        CT.check("Spotify open, nothing shown yet", MusicViewRules.noteLook(running: [.spotify], shown: nil, playing: false), .plain)
        CT.check("Apple Music open and paused", MusicViewRules.noteLook(running: [.appleMusic], shown: .appleMusic, playing: false), .plain)
        CT.check("both open, Spotify playing", MusicViewRules.noteLook(running: [.spotify, .appleMusic], shown: .spotify, playing: true), .playing(.spotify))
        CT.check("Apple Music playing", MusicViewRules.noteLook(running: [.appleMusic], shown: .appleMusic, playing: true), .playing(.appleMusic))
        CT.check("a play announced before its launch was seen still shows the note", MusicViewRules.noteLook(running: [], shown: .spotify, playing: true), .playing(.spotify))
        CT.check("playing with nothing shown reads as the running set says", [MusicViewRules.noteLook(running: [], shown: nil, playing: true), MusicViewRules.noteLook(running: [.spotify], shown: nil, playing: true)], [.hidden, .plain])

        CT.section("the colour of the selected note and of the view")
        CT.check("the shown app", MusicViewRules.accentApp(shown: .spotify, lastShown: .appleMusic), .spotify)
        CT.check("else the last one shown", MusicViewRules.accentApp(shown: nil, lastShown: .spotify), .spotify)
        CT.check("else Apple Music", MusicViewRules.accentApp(shown: nil, lastShown: nil), .appleMusic)

        CT.section("the Music view goes back to the overview only when the note goes")
        CT.check("on the view, both apps quit", MusicViewRules.leavesMusicView(onMusicView: true, look: .hidden), true)
        CT.check("on the view, one app still open", MusicViewRules.leavesMusicView(onMusicView: true, look: .plain), false)
        CT.check("on the view, playing", MusicViewRules.leavesMusicView(onMusicView: true, look: .playing(.spotify)), false)
        CT.check("on another view, nothing moves", MusicViewRules.leavesMusicView(onMusicView: false, look: .hidden), false)

        CT.section("where a card is on screen: each place on its own")
        let both = MusicViewRules.places([.overview], .view, onScreen: true)
        CT.check("the view comes while the overview's card is there", both, [.overview, .view])
        CT.check("the overview's card going leaves the view's", MusicViewRules.places(both, .overview, onScreen: false), [.view])
        CT.check("the view going leaves the overview's", MusicViewRules.places(both, .view, onScreen: false), [.overview])
        CT.check("a place said twice is one place", MusicViewRules.places([.view], .view, onScreen: true), [.view])
        CT.check("off twice is still off", MusicViewRules.places([], .view, onScreen: false), [])

        CT.section("the idle face's line")
        CT.check("after Spotify", MusicViewRules.idleLine(lastShown: .spotify), "Last played in Spotify")
        CT.check("after Apple Music", MusicViewRules.idleLine(lastShown: .appleMusic), "Last played in Apple Music")
        CT.check("nothing played since launch: no line", MusicViewRules.idleLine(lastShown: nil), nil)

        CT.section("the island peeks when music starts only for the pill's users, as it did before the Music view")
        CT.check("pill shown, a play starts", MusicViewRules.reveals(pillShown: true, wasPlaying: false, playing: true), true)
        CT.check("no pill: no peek", MusicViewRules.reveals(pillShown: false, wasPlaying: false, playing: true), false)
        CT.check("already playing: no peek", MusicViewRules.reveals(pillShown: true, wasPlaying: true, playing: true), false)
        CT.check("stopping: no peek", MusicViewRules.reveals(pillShown: true, wasPlaying: true, playing: false), false)

        CT.section("reopening after a fold: the Music view comes back while an app still runs (owner's ruling, 2026-11-06)")
        CT.check("folded on the view, a note shows", MusicViewRules.reopensOnMusicView(foldedOnMusicView: true, look: .plain), true)
        CT.check("folded on the view, Spotify playing", MusicViewRules.reopensOnMusicView(foldedOnMusicView: true, look: .playing(.spotify)), true)
        CT.check("both apps quit: it opens on the default view", MusicViewRules.reopensOnMusicView(foldedOnMusicView: true, look: .hidden), false)
        CT.check("not folded on the view: nothing changes", MusicViewRules.reopensOnMusicView(foldedOnMusicView: false, look: .plain), false)
        CT.check("folded on the view with no sessions (the empty view), a note shows: the Music view comes back too", MusicViewRules.reopensOnMusicView(foldedOnMusicView: true, look: .plain), true)

        CT.finish()
    }
}

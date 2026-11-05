# Music card C: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the Mac's open-island music card (`MusicCardView`, `NotchBuddy/Sources/App/IslandViewContent.swift`) as the owner's "option C" (2026-11-05). Option C takes upstream Coucou's Spotify card layout and puts it on NotchMeow's one card, which already follows both Spotify and Apple Music (`MusicFollow`). The card shows:
- 36 pt artwork; a tap opens the shown app;
- the accent dot, the title, and "artist · album · app";
- elapsed and remaining time around a seekable bar;
- shuffle, previous, a round white play/pause, next, repeat, and the app's volume slider.

It also has an idle face ("Not playing", "Open <app>") and the refusal face. The accent is the shown app's colour: Spotify #1DB954, Apple Music #FA2D48. The 108 pt cat slot, the card's shape and the pill (`MusicPill`) do not change.

**Architecture:** The plan adds three new GitHub-only files beside the existing two:
- `MusicCard.swift` (pure Foundation): the accent, repeat, the clock, each app's card state, the words, the seek and volume numbers, the scripts, the cover's allowlist and its memory cache.
- `MusicArtworkLoader.swift`: an actor that fetches a Spotify cover and decodes covers with ImageIO.
- `MusicCardViews.swift`: SwiftUI views that take plain values.

`MusicController.swift` gains the card's state, its reads (only while the card is on screen) and its controls, all through the existing guarded script path. `IslandViewContent.swift` changes only in its music-only parts: `musicIsActive`, three music branches of the generic card that no longer run, and `MusicCardView`'s body. The views take a `MusicCardModel` and `MusicCardActions`, so `render-music.sh` draws every face without the app.

**Tech stack:** Swift 6 (SwiftUI, AppKit, ImageIO, URLSession), `swiftc` test programs in the existing style (`tests/CatTestSupport.swift`), Bash.

**Base:** a new branch `music/card-c` in a git worktree, from `main` at `30de9337`. B8 runs in parallel on `b8/cards-for-every-agent`. Its overlap with this plan:
- `IslandViewContent.swift`: B8 changes two lines in `QuestionView` (about lines 539 and 548). This plan touches only the music views and the music branches of `IntegrationCardView` (about lines 2255 to 2290 and 2499 to 2511, and `MusicCardView` at about 4506 to 4598). No line is shared.
- `CLAUDE.md`: B8 changes the U1 bullet. This plan changes the `MusicFollow.swift` bullet and the Rules line about network calls.
- `.github/workflows/build.yml`: B8 does not touch it.

If a find text below no longer occurs exactly once, stop and report; do not guess.

**Rules for every task.**
- Port by hand from the saved upstream copies (MIT, Louis Raillé's notice stays): never `git merge`, `cherry-pick` or check out an upstream ref, never add an upstream remote, never write a reserved name or copy a Coucou asset.
- Identity strings and the frozen pill ID `integration_music` are unchanged.
- Everything new is under `#if !APPSTORE` (GitHub build only), as the music pill is.
- No polling and no new timer: no `Timer`, `asyncAfter`, `DispatchSource` or `Task.sleep` in any music file. The state comes from the apps' distributed notifications, from one read when the card comes on screen and from one read after a new track or a shuffle or repeat click. The card's clock is a `TimelineView` that runs only while the card is on screen and playing.
- Never launch an app to ask it something: every script starts with an `is running` check and goes through `MusicController.send`.
- Track names and covers stay in memory only: no log line, no UserDefaults key, no file. The only network call is the Spotify cover (owner's rule, 2026-11-05).
- Before every commit, run `git rev-parse --show-toplevel` and `git branch --show-current`: the first must be this worktree's folder, the second `music/card-c`. Commit with `git commit -F <file>`, ending the message with the model's `Co-Authored-By` trailer. Never push.
- Tests never run Music, Spotify or `osascript`, and never touch the network.

**Models (CLAUDE.md, "Working with AI agents"):**

| Task | Agent | Model, effort | Why |
|---|---|---|---|
| 0, 1, 5, 6 | `nm-implementer-light` | Haiku 5.5, medium | code, tests and docs are given in full |
| 2 | `nm-implementer-deep` | Sonnet 5.5, high | trigger 1: URLSession delegate, an actor and Sendable across actors |
| 3, 4 | `nm-implementer` | Haiku 5.5, high | multi-file, code given in full; on a second failure, `nm-implementer-deep` (trigger 2) |
| every task | `nm-reviewer` | Haiku 5.5, high | task review |
| 7 | `nm-reviewer-deep` plus `security-review` | Sonnet 5.5, high | trigger 4: whole branch, a new network call |

Coding agents load `ponytail:ponytail`, `superpowers:test-driven-development`, `superpowers:verification-before-completion`, `karpathy-guidelines`, `incremental-implementation` and `doubt-driven-development`. Reviewers load `ponytail:ponytail-review` and `code-review-and-quality`.

## Owner decisions (2026-11-05, final)

1. Option C as drawn in the sample (`Main.dc.html`, row C).
2. Spotify covers may be fetched from Spotify's image servers: this is the one network exception for music. Apple Music's cover comes from the app over AppleScript, with no network. The constraints the plan carries:
   - https only;
   - only the address Spotify's own AppleScript `artwork url` returns, checked against a host allowlist;
   - an ephemeral session (no cookies or cache on disk), a size cap, a timeout;
   - covers in memory only, in a small LRU cache;
   - a fetch only when the track changes and the card can be shown;
   - nothing logged (the plan logs nothing at all, not even event kinds).
3. The pill stays as it is, and no other view changes its look.

## Decisions this plan makes (within the owner's answers)

- **No oEmbed fallback.** Upstream also asks `https://open.spotify.com/oembed?url=<track page>` for a cover when Automation is not granted. The plan leaves it out, for three reasons:
  - Its address is not the one Spotify's AppleScript returned, so the owner's rule 2 excludes it.
  - It sends the track's ID (what the user is listening to) to a second Spotify host.
  - It would add JSON parsing of a network answer.

  The cost is small. Without Automation the card cannot read Spotify at all (no time, no shuffle, no volume either), so it shows the note placeholder until the first click grants Automation. Local files and some podcast episodes have no `artwork url` and keep the placeholder too.
- **Host allowlist** (upstream's own, kept): the host must end with `.scdn.co` (which covers `i.scdn.co`, the host Spotify's `artwork url` returns, and `mosaic.scdn.co`) or `.spotifycdn.com`. The scheme must be https; no user, password or fragment; no port but 443; a plain ASCII host whose encoded and decoded forms agree; at most 512 bytes. Redirects are refused, and the response's URL is checked again. The body is read as a stream and dropped past 2 MiB; the timeout is 10 s. Covers are decoded with ImageIO to at most 108 px a side (never `NSImage(data:)`), and the memory cache keeps 12.
- **The idle face moves into the card.** `musicIsActive` becomes "this is the music pill", so `MusicCardView` draws all three faces. The generic card's music branches (status dot, status line, "Open Music" and "Open Settings…" buttons) never run after that, and Task 4 removes them, with `MusicFollow.statusLine`, `MusicFollow.secondLine`, `MusicController.openLabel` and `deniedLabel`.
  - The idle face shows only "<app>" in bold in its header, with "Not playing" under it (owner, 2026-11-05: the sample's grey "Music" after the name is dropped).
  - Its app is the last app shown (memory only), else Apple Music: `MusicFollow.openApp(shown:lastShown:)`. This also changes Open while nothing plays: a Spotify user now gets "Open Spotify".
  - The buttons now say "Open Apple Music" and "Open Spotify", where they used to say "Open Music".
- **The refusal face** keeps today's words ("Allow NotchMeow to control <app>", "Open Settings…") but names the app as `MusicApp.label` ("Apple Music", not "Music") and colours the link with the accent, as the sample does.
- **Two cats mode.** With cat 2 the left card's content is shifted 34 pt (`CatIslandLayout.overviewCardShift`), which leaves 168 pt for the rows. The controls row with the volume needs about 194 pt. A `ViewThatFits` drops the volume slider there and keeps the five transport buttons; the volume stays in the app. `render-music.sh` draws both widths.
- **What triggers a read.** A read is one AppleScript `detail` read of the shown app: position, duration, shuffle, repeat, volume and Spotify's `artwork url`. It runs only while the card is on screen (the island expanded on the overview), only for a running app whose Automation flag is already set, and only one at a time per app (a request during a read runs once after it). Its triggers are:
  - the card coming on screen (Spotify does not announce a seek made in its own window, and neither app announces shuffle, repeat or volume);
  - a notification with a new track of the shown app;
  - the first Automation grant while the card is open;
  - a shuffle or repeat click (read back, so an app that ignored the change shows its real state).

  This amends the Spotify spec's line "a fake [notification] never triggers a script": a forged notification can now cause one read of a running, granted app while the card is open, and never a control. Task 6 updates the spec.
- **Volume** is sent at most every 0.12 s during a drag, with no timer: the next drag step carries the latest value, and the release always sends. Upstream's 120 ms `Task.sleep` loop and its 350 ms re-read after next and previous are not ported; next and previous already bring a notification.
- **Same track** is the app and the cleaned title, artist and album (`MusicCardRules.trackKey`), the only identity both the notifications and the existing read share. A new track restarts the clock at the notification's position, or at 0, and forgets the cover's address. Shuffle, repeat and volume belong to the app, so they stay.
- **Numbers from another app are cleaned:** a duration must be greater than 0 and a position at least 0, both finite and at most 99:59:59, else they are unknown. A forged notification therefore cannot crash `Int(...)` or draw a nonsense bar.

## The AppleScript map (checked with `sdef` on 2026-11-05, Music.app 1.6 dictionary and Spotify.app's)

| | Apple Music (`com.apple.Music`) | Spotify (`com.spotify.client`) |
|---|---|---|
| position | `player position`, real, seconds, read and write | `player position`, real, seconds, read and write |
| duration | `duration of current track`, real, **seconds** | `duration of current track`, integer: the dictionary says seconds, but Spotify answers **milliseconds** (its notification's `Duration` is milliseconds too; upstream divides by 1000). Checked at the Checkpoint. |
| shuffle | `shuffle enabled`, boolean, read and write | `shuffling`, boolean, read and write (`shuffling enabled` is read-only: whether the context allows it) |
| repeat | `song repeat`, `off`/`one`/`all`, read and write | `repeating`, boolean, read and write (on is shown as `all`) |
| volume | `sound volume`, 0 to 100, the app's own volume | `sound volume`, 0 to 100, the app's own volume |
| cover | `raw data of artwork 1 of current track`: the picture's bytes, no network. A streamed track that is not in the library often has no artwork: the note shows. | `artwork url of current track`: an `https://i.scdn.co/image/…` address, fetched by the loader |
| notification numbers | `Total Time` (ms) | `Playback Position` (s), `Duration` (ms) |

The read returns every value as text, through `as string`: whole milliseconds, `true`/`false`, `off`/`one`/`all`. The runner and the parser therefore stay string-based and independent of the locale.

## File map

| File | Task | What |
|---|---|---|
| `NotchBuddy/Sources/App/MusicCard.swift` (new) | 1 | the pure rules and scripts |
| `NotchBuddy/Sources/App/MusicFollow.swift` | 1, 4 | `openApp(shown:lastShown:)`, `tell(_:to:)`; Task 4 removes `statusLine` and `secondLine` |
| `tests/MusicCardTests.swift`, `scripts/test-music-card.sh` (new) | 1 | the rules' tests |
| `tests/MusicFollowTests.swift` | 1, 4 | Open's new rule; Task 4 removes the words' tests |
| `NotchBuddy/Sources/App/MusicArtworkLoader.swift` (new) | 2 | the cover fetch and decoder |
| `tests/MusicArtworkTests.swift`, `scripts/test-music-artwork.sh` (new) | 2 | decoder and refusal tests, no network |
| `NotchBuddy/Sources/App/MusicController.swift` | 3, 4 | the card's state, reads and controls |
| `NotchBuddy/Sources/App/MusicCardViews.swift` (new) | 4 | the card's views |
| `NotchBuddy/Sources/App/IslandViewContent.swift` | 4 | music parts only |
| `tests/MusicWiringTests.swift` | 2, 3, 4, 6 | the pins |
| `scripts/render-music.swift`, `scripts/render-music.sh` | 5 | the pictures |
| `scripts/check-app-binary.sh`, `CLAUDE.md`, `docs/superpowers/specs/2026-10-22-spotify-design.md` | 6 | the App Store proof and the docs |
| `.github/workflows/build.yml` | 1, 2 | two test steps |

XcodeGen picks up `Sources/` by folder (`project.yml`, `- path: Sources`): run `xcodegen` after adding files, and change nothing in `project.yml`.

## Task 0: Worktree

- [ ] From the repo root: `git worktree add .claude/worktrees/music-card-c -b music/card-c 30de9337`, then work only inside `.claude/worktrees/music-card-c`.
- [ ] `git rev-parse HEAD` prints `30de9337…`, and `bash scripts/test-music-follow.sh` and `bash scripts/test-music-wiring.sh` pass before any change.

## Task 1: The card's pure rules (`nm-implementer-light`, Haiku 5.5, medium)

**Files:** create `NotchBuddy/Sources/App/MusicCard.swift`, `tests/MusicCardTests.swift`, `scripts/test-music-card.sh`; modify `NotchBuddy/Sources/App/MusicFollow.swift`, `tests/MusicFollowTests.swift`, `.github/workflows/build.yml`.

**Edit `NotchBuddy/Sources/App/MusicFollow.swift`.** Find (exactly once):
```swift
    /// Open shows the shown app; with nothing shown, Apple Music as it always did.
    static func openApp(shown: MusicApp?) -> MusicApp { shown ?? .appleMusic }
```
Replace with:
```swift
    /// Open shows the shown app; with nothing shown, the last app shown (memory only), else Apple Music as it always did.
    static func openApp(shown: MusicApp?, lastShown: MusicApp? = nil) -> MusicApp { shown ?? lastShown ?? .appleMusic }
```

**Edit `NotchBuddy/Sources/App/MusicFollow.swift`.** Find (exactly once):
```swift
        let id = app.bundleId
        return """
        if application id "\(id)" is running then
            tell application id "\(id)" to \(verb)
        end if
        """
    }
```
Replace with:
```swift
        return tell(verb, to: app)
    }

    /// One command to a running app: the script checks again on its own that the app runs, so it never launches it.
    static func tell(_ verb: String, to app: MusicApp) -> String {
        let id = app.bundleId
        return """
        if application id "\(id)" is running then
            tell application id "\(id)" to \(verb)
        end if
        """
    }
```

**Edit `tests/MusicFollowTests.swift`.** Find (exactly once):
```swift
        CT.section("Open shows the shown app; with nothing shown, Apple Music as today")
        CT.check("Open: the shown app, else Apple Music", [MusicFollow.openApp(shown: .spotify), MusicFollow.openApp(shown: .appleMusic), MusicFollow.openApp(shown: nil)], [.spotify, .appleMusic, .appleMusic])
```
Replace with:
```swift
        CT.section("Open shows the shown app; with nothing shown, the last app shown, else Apple Music as before")
        CT.check("Open: the shown app, else the last shown, else Apple Music", [MusicFollow.openApp(shown: .spotify, lastShown: .appleMusic), MusicFollow.openApp(shown: .appleMusic), MusicFollow.openApp(shown: nil, lastShown: .spotify), MusicFollow.openApp(shown: nil, lastShown: nil)], [.spotify, .appleMusic, .spotify, .appleMusic])
        CT.check("a command to a running app", MusicFollow.tell("next track", to: .spotify), "if application id \"com.spotify.client\" is running then\n    tell application id \"com.spotify.client\" to next track\nend if")
```

**Create `NotchBuddy/Sources/App/MusicCard.swift` (complete):**
```swift
#if !APPSTORE
import Foundation

// The open island's music card (option C, the owner's choice of 2026-11-05), GitHub build only: the shown app's colour, its clock, the time words, the seek and volume numbers,
// repeat, the scripts that read and set them, and the cover's rules (the one network exception for music: a Spotify cover from Spotify's image servers).
// Pure Foundation: MusicController reads, sends and publishes, MusicArtworkLoader fetches and decodes, MusicCardViews.swift draws. Plan: docs/superpowers/plans/2026-11-05-music-card-c.md.

extension MusicApp {
    /// The card's accent: the shown app's own colour.
    var accentHex: String {
        switch self {
        case .appleMusic: return "#FA2D48"
        case .spotify: return "#1DB954"
        }
    }
}

/// Repeat as the card shows it. Spotify has on and off (on is `all`); Apple Music has off, all and one.
enum MusicRepeat: String, Equatable, Sendable {
    case off, all, one

    /// A read's word: Spotify's `repeating` as text ("true" or "false"), Apple Music's `song repeat` as text ("off", "all" or "one").
    static func fromScript(_ word: String, app: MusicApp) -> MusicRepeat? {
        switch app {
        case .spotify: return word == "true" ? .all : word == "false" ? .off : nil
        case .appleMusic: return MusicRepeat(rawValue: word)
        }
    }

    var isOn: Bool { self != .off }
    var symbol: String { self == .one ? "repeat.1" : "repeat" }

    var label: String {
        switch self {
        case .off: return "Repeat off"
        case .all: return "Repeat all"
        case .one: return "Repeat one"
        }
    }

    /// The mode after a click: Spotify off and all only; Apple Music off, all, one, off, as the Music app's own button.
    func next(for app: MusicApp) -> MusicRepeat {
        switch (app, self) {
        case (.spotify, .off): return .all
        case (.spotify, _): return .off
        case (.appleMusic, .off): return .all
        case (.appleMusic, .all): return .one
        case (.appleMusic, .one): return .off
        }
    }
}

/// Where playback is, with no clock of its own: a position at a moment, run on from there while playing, never past the end.
/// The card's TimelineView asks it for "now" only while the card is on screen and playing.
struct MusicClock: Equatable, Sendable {
    var anchor: Double      // seconds, at `at`
    var at: Date
    var playing: Bool
    var duration: Double?   // seconds; nil while unknown

    func position(at now: Date) -> Double {
        let run = playing ? max(0, now.timeIntervalSince(at)) : 0
        let p = max(0, anchor + run)
        guard let duration, duration > 0 else { return p }
        return min(p, duration)
    }

    /// Play or pause: the clock keeps the position it had reached.
    mutating func set(playing: Bool, at now: Date) {
        anchor = position(at: now)
        at = now
        self.playing = playing
    }

    mutating func seek(to seconds: Double, at now: Date) {
        let s = max(0, seconds)
        anchor = duration.map { min(s, $0) } ?? s
        at = now
    }
}

/// What one read of an app says beyond its notification. nil is "could not be read".
struct MusicDetail: Equatable, Sendable {
    var playback: MusicPlayback
    var duration: Double? = nil
    var position: Double? = nil
    var shuffle: Bool? = nil
    var repeatMode: MusicRepeat? = nil
    var volume: Int? = nil
    var artworkURL: String? = nil
}

/// One app's card: its track's key, its clock, and what its last read said. A new track restarts the clock and forgets the cover's address;
/// shuffle, repeat and volume belong to the app, not the track, so they stay.
struct MusicCardState: Equatable, Sendable {
    var trackKey: String?
    var clock = MusicClock(anchor: 0, at: Date(timeIntervalSince1970: 0), playing: false, duration: nil)
    var shuffle: Bool?
    var repeatMode: MusicRepeat?
    var volume: Int?
    var artworkURL: String?
    private var started = false

    init() {}

    /// A notification (or the pill's first read). True when the track changed.
    @discardableResult
    mutating func noteTrack(key: String?, playing: Bool, position: Double?, duration: Double?, now: Date) -> Bool {
        if !started || key != trackKey {
            started = true
            trackKey = key
            clock = MusicClock(anchor: position ?? 0, at: now, playing: playing, duration: duration)
            artworkURL = nil
            return true
        }
        if let duration { clock.duration = duration }
        if let position {
            clock.anchor = position
            clock.at = now
            clock.playing = playing
        } else if clock.playing != playing {
            clock.set(playing: playing, at: now)
        }
        return false
    }

    /// A read: what it knows replaces what was known; what it could not read stays.
    mutating func apply(_ detail: MusicDetail, now: Date) {
        clock = MusicClock(anchor: detail.position ?? clock.position(at: now), at: now,
                           playing: detail.playback == .playing, duration: detail.duration ?? clock.duration)
        shuffle = detail.shuffle ?? shuffle
        repeatMode = detail.repeatMode ?? repeatMode
        volume = detail.volume ?? volume
        artworkURL = detail.artworkURL ?? artworkURL
    }
}

enum MusicCardRules {
    /// The longest time the card writes (99:59:59). A number from another app beyond it is unknown.
    static let longest: Double = 359_999
    /// One step of the volume's keyboard and VoiceOver adjustment.
    static let volumeStep = 5
    /// A volume drag sends at most one change in this time; the release always sends. No clock: the next drag step carries the latest value.
    static let volumeSendGap: TimeInterval = 0.12

    /// The card's three faces: a refusal, the shown track, or idle with the app it would open.
    enum Face: Equatable, Sendable {
        case denied(MusicApp), track(MusicApp), idle(MusicApp)
    }

    static func face(denied: MusicApp?, shown: MusicApp?, lastShown: MusicApp?) -> Face {
        if let denied { return .denied(denied) }
        if let shown { return .track(shown) }
        return .idle(MusicFollow.openApp(shown: nil, lastShown: lastShown))
    }

    /// The first line: the track's title, else the app's name.
    static func title(_ title: String?, app: MusicApp) -> String {
        guard let title, !title.isEmpty else { return app.label }
        return title
    }

    /// The second line: artist · album · app, each part only when known.
    static func subtitle(artist: String?, album: String?, app: MusicApp) -> String {
        ([artist, album].compactMap { $0 }.filter { !$0.isEmpty } + [app.label]).joined(separator: " · ")
    }

    /// A track as the notifications and the pill's read describe it: the app and the cleaned title, artist and album. nil when none is known.
    static func trackKey(app: MusicApp, track: MusicTrack) -> String? {
        guard track.title != nil || track.artist != nil || track.album != nil else { return nil }
        return [app.rawValue, track.title ?? "", track.artist ?? "", track.album ?? ""].joined(separator: "\n")
    }

    /// A duration from another app, in seconds: more than 0 and at most `longest`, else unknown.
    static func cleanDuration(_ seconds: Double?) -> Double? {
        guard let seconds, seconds.isFinite, seconds > 0, seconds <= longest else { return nil }
        return seconds
    }

    /// A position from another app, in seconds: 0 to `longest`, else unknown.
    static func cleanPosition(_ seconds: Double?) -> Double? {
        guard let seconds, seconds.isFinite, seconds >= 0, seconds <= longest else { return nil }
        return seconds
    }

    /// "1:12", "1:02:05": whole seconds, rounded down.
    static func time(_ seconds: Double) -> String {
        let s = seconds.isFinite ? Int(min(max(0, seconds), longest).rounded(.down)) : 0
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
            : String(format: "%d:%02d", s / 60, s % 60)
    }

    /// "-2:31", or nothing while the duration is unknown.
    static func remaining(position: Double, duration: Double?) -> String {
        guard let duration, duration > 0 else { return "" }
        return "-" + time(max(0, duration - position))
    }

    /// The played part of the bar.
    static func fraction(position: Double, duration: Double?) -> Double {
        guard let duration, duration > 0, position.isFinite else { return 0 }
        return min(1, max(0, position / duration))
    }

    /// Where a pointer is on a bar, 0 to 1.
    static func fraction(x: Double, width: Double) -> Double {
        guard width > 0, x.isFinite else { return 0 }
        return min(1, max(0, x / width))
    }

    /// The second a seek goes to: whole seconds, never the last one (which would end the track). nil without a duration of a second or more.
    static func seekTarget(fraction: Double, duration: Double?) -> Int? {
        guard let duration = cleanDuration(duration), duration >= 1 else { return nil }
        let f = fraction.isFinite ? min(1, max(0, fraction)) : 0
        return min(Int((f * duration).rounded()), Int(duration) - 1)
    }

    static func volume(fraction: Double) -> Int {
        let f = fraction.isFinite ? min(1, max(0, fraction)) : 0
        return Int((f * 100).rounded())
    }

    static func stepped(_ volume: Int, by steps: Int) -> Int { min(100, max(0, volume + steps * volumeStep)) }

    static func volumeSymbol(_ volume: Int) -> String {
        switch volume {
        case ...0: return "speaker.slash.fill"
        case 1..<34: return "speaker.wave.1.fill"
        case 34..<67: return "speaker.wave.2.fill"
        default: return "speaker.wave.3.fill"
        }
    }

    /// Whether a volume change goes to the app now: always on release, else at most once per `volumeSendGap`.
    static func sendsVolume(lastSent: Date?, now: Date, final: Bool) -> Bool {
        guard !final, let lastSent else { return true }
        let gap = now.timeIntervalSince(lastSent)
        return gap < 0 || gap >= volumeSendGap
    }
}

enum MusicCardCommand: Equatable, Sendable {
    case seek(seconds: Int), shuffle(Bool), repeatMode(MusicRepeat), volume(Int)
}

/// The card's scripts. Each one checks first that the app runs (it never launches it) and carries only numbers and fixed words, never text from a notification.
enum MusicCardScripts {
    /// One read of what the notifications do not carry: state, duration and position (both in milliseconds), shuffle, repeat, volume and, for Spotify, its cover's address.
    /// Spotify's duration is in milliseconds (its dictionary says seconds; it answers milliseconds, as its notification does); Apple Music's is in seconds.
    static func detail(for app: MusicApp) -> String {
        let id = app.bundleId
        let toMilliseconds = app == .spotify ? "1" : "1000"
        let shuffle = app == .spotify ? "shuffling" : "shuffle enabled"
        let repeatWord = app == .spotify ? "repeating" : "song repeat"
        let address = app == .spotify ? "artwork url of current track" : "\"\""
        return """
        if application id "\(id)" is not running then return {"stopped"}
        tell application id "\(id)"
            set ps to player state as string
            if ps is "stopped" then return {ps}
            set du to ""
            set pp to ""
            set sh to ""
            set rp to ""
            set vo to ""
            set au to ""
            try
                set du to (((duration of current track) * \(toMilliseconds)) as integer) as string
            end try
            try
                set pp to (((player position) * 1000) as integer) as string
            end try
            try
                set sh to \(shuffle) as string
            end try
            try
                set rp to \(repeatWord) as string
            end try
            try
                set vo to (sound volume as integer) as string
            end try
            try
                set au to \(address)
            end try
            return {ps, du, pp, sh, rp, vo, au}
        end tell
        """
    }

    /// A read's seven answers. A stopped app is `.stopped`; a short or unknown answer is nil; a number out of range is unknown.
    static func parseDetail(_ values: [String], app: MusicApp) -> MusicDetail? {
        guard let first = values.first, let playback = MusicPlayback.fromScript(first) else { return nil }
        if playback == .stopped { return MusicDetail(playback: .stopped) }
        guard values.count == 7 else { return nil }
        let seconds = { (text: String) -> Double? in Int(text).map { Double($0) / 1000 } }
        return MusicDetail(
            playback: playback,
            duration: MusicCardRules.cleanDuration(seconds(values[1])),
            position: MusicCardRules.cleanPosition(seconds(values[2])),
            shuffle: values[3] == "true" ? true : values[3] == "false" ? false : nil,
            repeatMode: MusicRepeat.fromScript(values[4], app: app),
            volume: Int(values[5]).map { min(100, max(0, $0)) },
            artworkURL: values[6].isEmpty ? nil : values[6])
    }

    static func script(_ command: MusicCardCommand, for app: MusicApp) -> String {
        let verb: String
        switch command {
        case .seek(let seconds):
            verb = "set player position to \(max(0, seconds))"
        case .shuffle(let on):
            let property = app == .spotify ? "shuffling" : "shuffle enabled"
            verb = "set \(property) to \(on)"
        case .repeatMode(let mode):
            verb = app == .spotify ? "set repeating to \(mode.isOn)" : "set song repeat to \(mode.rawValue)"
        case .volume(let volume):
            verb = "set sound volume to \(min(100, max(0, volume)))"
        }
        return MusicFollow.tell(verb, to: app)
    }

    /// Apple Music's cover: the bytes of the current track's first artwork, from the app itself (no network). A track with no artwork (often a streamed one) answers "".
    static var appleMusicArtwork: String {
        let id = MusicApp.appleMusic.bundleId
        return """
        if application id "\(id)" is not running then return ""
        tell application id "\(id)"
            try
                if (count of artworks of current track) > 0 then return raw data of artwork 1 of current track
            end try
            return ""
        end tell
        """
    }
}

/// The cover's rules. A Spotify cover is the one network call music makes (owner's rule, 2026-11-05): https, Spotify's image servers only,
/// and only the address Spotify's own script gave. Apple Music's cover comes from the app.
enum MusicArtworkRule {
    /// Spotify's image servers (i.scdn.co, mosaic.scdn.co and the like, and its spotifycdn.com hosts): a host must end with one of these.
    static let hostSuffixes = [".scdn.co", ".spotifycdn.com"]
    static let maxAddressLength = 512
    /// A fetched cover's most bytes (Spotify's are about 100 KB).
    static let maxBytes = 2 * 1024 * 1024
    /// Apple Music's artwork bytes, read from the app, may be larger (they are the file's own picture).
    static let maxLocalBytes = 16 * 1024 * 1024
    static let timeout: TimeInterval = 10
    /// Covers kept in memory; the least recently used goes first.
    static let cacheSize = 12
    /// A cover is decoded to at most this many pixels a side (36 pt at 3×).
    static let thumbnailPixels = 108

    /// The address as a URL when it may be fetched: https, no user, password, fragment or port but 443, a plain host on Spotify's image servers. Else nil.
    static func allowedURL(_ address: String) -> URL? {
        guard address.utf8.count <= maxAddressLength, !address.contains(where: \.isWhitespace),
              let parts = URLComponents(string: address),
              parts.scheme?.lowercased() == "https", parts.user == nil, parts.password == nil, parts.fragment == nil,
              parts.port == nil || parts.port == 443,
              let host = parts.host?.lowercased(), host == parts.encodedHost?.lowercased(),
              host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }),
              hostSuffixes.contains(where: { host.hasSuffix($0) }),
              let url = parts.url else { return nil }
        return url
    }

    /// The memory cache's key for the shown track's cover: Spotify's by its allowed address (nothing to fetch without one), Apple Music's by the track.
    static func coverKey(app: MusicApp, trackKey: String?, artworkURL: String?) -> String? {
        switch app {
        case .spotify:
            guard let artworkURL, allowedURL(artworkURL) != nil else { return nil }
            return "spotify " + artworkURL
        case .appleMusic:
            return trackKey.map { "appleMusic " + $0 }
        }
    }
}

/// A small memory cache: the least recently used entry goes first.
struct MusicLRU<Value> {
    let capacity: Int
    /// Oldest first.
    private(set) var keys: [String] = []
    private var values: [String: Value] = [:]

    init(capacity: Int) { self.capacity = max(1, capacity) }

    mutating func get(_ key: String) -> Value? {
        guard let value = values[key] else { return nil }
        touch(key)
        return value
    }

    mutating func put(_ key: String, _ value: Value) {
        values[key] = value
        touch(key)
        while keys.count > capacity { values[keys.removeFirst()] = nil }
    }

    mutating func clear() {
        keys = []
        values = [:]
    }

    private mutating func touch(_ key: String) {
        keys.removeAll { $0 == key }
        keys.append(key)
    }
}
#endif
```

**Create `tests/MusicCardTests.swift` (complete):**
```swift
import Foundation

// The music card's rules (MusicCard.swift, option C): the accent, repeat, the clock, the card's state, the words, seek and volume, the scripts, the cover's address and cache.
// Run it through scripts/test-music-card.sh.

@main
enum MusicCardTests {
    @MainActor static func main() {
        CT.section("the accent is the shown app's colour")
        CT.check("Apple Music pink, Spotify green", MusicApp.allCases.map(\.accentHex), ["#FA2D48", "#1DB954"])

        CT.section("repeat")
        CT.check("Spotify: off and all only", [MusicRepeat.off.next(for: .spotify), MusicRepeat.all.next(for: .spotify), MusicRepeat.one.next(for: .spotify)], [.all, .off, .off])
        CT.check("Apple Music: off, all, one, off", [MusicRepeat.off.next(for: .appleMusic), MusicRepeat.all.next(for: .appleMusic), MusicRepeat.one.next(for: .appleMusic)], [.all, .one, .off])
        CT.check("Apple Music's words", ["off", "all", "one", "kRpO", ""].map { MusicRepeat.fromScript($0, app: .appleMusic) }, [.off, .all, .one, nil, nil])
        CT.check("Spotify's words", ["true", "false", "all", ""].map { MusicRepeat.fromScript($0, app: .spotify) }, [.all, .off, nil, nil])
        CT.check("symbols", [MusicRepeat.off, .all, .one].map(\.symbol), ["repeat", "repeat", "repeat.1"])
        CT.check("on", [MusicRepeat.off, .all, .one].map(\.isOn), [false, true, true])
        CT.check("labels", [MusicRepeat.off, .all, .one].map(\.label), ["Repeat off", "Repeat all", "Repeat one"])

        CT.section("the clock: it runs from its anchor only while playing, and stops at the end")
        let t0 = Date(timeIntervalSince1970: 1_000)
        var c = MusicClock(anchor: 72, at: t0, playing: true, duration: 223)
        CT.check("10 s later", c.position(at: t0.addingTimeInterval(10)), 82)
        CT.check("never past the end", c.position(at: t0.addingTimeInterval(1_000)), 223)
        CT.check("before its anchor it stays at the anchor", c.position(at: t0.addingTimeInterval(-5)), 72)
        c.set(playing: false, at: t0.addingTimeInterval(8))
        CT.check("a pause freezes it where it was", [c.position(at: t0.addingTimeInterval(8)), c.position(at: t0.addingTimeInterval(60))], [80, 80])
        c.set(playing: true, at: t0.addingTimeInterval(60))
        CT.check("it runs again from there", c.position(at: t0.addingTimeInterval(65)), 85)
        c.seek(to: 10, at: t0.addingTimeInterval(70))
        CT.check("a seek moves the anchor", c.position(at: t0.addingTimeInterval(71)), 11)
        c.seek(to: 999, at: t0.addingTimeInterval(70))
        CT.check("a seek past the end stops at the end", c.position(at: t0.addingTimeInterval(70)), 223)
        let unknown = MusicClock(anchor: 5, at: t0, playing: true, duration: nil)
        CT.check("no duration: no end", unknown.position(at: t0.addingTimeInterval(1_000)), 1_005)

        CT.section("the card's state follows the track")
        var s = MusicCardState()
        CT.checkTrue("a first track is a change", s.noteTrack(key: "a", playing: true, position: 12, duration: 200, now: t0))
        CT.check("its clock starts where the notification says", s.clock.position(at: t0), 12)
        s.shuffle = true
        s.volume = 50
        s.artworkURL = "https://i.scdn.co/image/x"
        CT.checkTrue("the same track is no change", !s.noteTrack(key: "a", playing: false, position: nil, duration: nil, now: t0.addingTimeInterval(3)))
        CT.check("a pause without a position freezes the clock where it was", s.clock.position(at: t0.addingTimeInterval(30)), 15)
        CT.check("and keeps the cover's address", s.artworkURL, "https://i.scdn.co/image/x")
        CT.checkTrue("a new track is a change", s.noteTrack(key: "b", playing: true, position: nil, duration: 180, now: t0.addingTimeInterval(40)))
        CT.check("it starts at 0 with its own duration", [s.clock.position(at: t0.addingTimeInterval(40)), s.clock.duration ?? -1], [0, 180])
        CT.check("and forgets the cover's address", s.artworkURL, nil)
        CT.check("shuffle and volume stay (they are the app's)", [s.shuffle == true, s.volume == 50], [true, true])
        s.noteTrack(key: "b", playing: true, position: 30, duration: nil, now: t0.addingTimeInterval(45))
        CT.check("a position in the notification (Spotify) moves the clock", s.clock.position(at: t0.addingTimeInterval(47)), 32)
        var none = MusicCardState()
        CT.checkTrue("a first track with no name is still a start", none.noteTrack(key: nil, playing: true, position: nil, duration: nil, now: t0))
        CT.checkTrue("and the next one with no name is the same", !none.noteTrack(key: nil, playing: true, position: nil, duration: nil, now: t0))
        s.apply(MusicDetail(playback: .playing, duration: 181, position: 30, shuffle: false, repeatMode: .one, volume: 70, artworkURL: "https://i.scdn.co/image/y"), now: t0.addingTimeInterval(50))
        CT.check("a read sets the clock", [s.clock.position(at: t0.addingTimeInterval(50)), s.clock.duration ?? -1], [30, 181])
        CT.check("and the rest", [s.shuffle == false, s.repeatMode == .one, s.volume == 70, s.artworkURL == "https://i.scdn.co/image/y"], [true, true, true, true])
        s.apply(MusicDetail(playback: .paused), now: t0.addingTimeInterval(60))
        CT.check("a read that knows nothing keeps what was known and pauses the clock where it was", [s.clock.position(at: t0.addingTimeInterval(90)), Double(s.volume ?? -1), s.clock.duration ?? -1], [40, 70, 181])

        CT.section("numbers from another app are cleaned")
        CT.check("durations", [223, 0, -3, Double.infinity, Double.nan, 1e12, nil].map(MusicCardRules.cleanDuration), [223, nil, nil, nil, nil, nil, nil])
        CT.check("positions", [0, 72.5, -1, Double.infinity, 1e12, nil].map(MusicCardRules.cleanPosition), [0, 72.5, nil, nil, nil, nil])

        CT.section("the words")
        CT.check("times", [0, 9.99, 72, 223, 3_599, 3_600, 3_725, -4, Double.infinity, Double.nan, 1e12].map(MusicCardRules.time),
                 ["0:00", "0:09", "1:12", "3:43", "59:59", "1:00:00", "1:02:05", "0:00", "0:00", "0:00", "99:59:59"])
        CT.check("remaining", [MusicCardRules.remaining(position: 72, duration: 223), MusicCardRules.remaining(position: 300, duration: 223),
                               MusicCardRules.remaining(position: 5, duration: nil), MusicCardRules.remaining(position: 5, duration: 0)], ["-2:31", "-0:00", "", ""])
        CT.check("the title: the track's, else the app's name", [MusicCardRules.title("Song", app: .spotify), MusicCardRules.title(nil, app: .spotify), MusicCardRules.title("", app: .appleMusic)], ["Song", "Spotify", "Apple Music"])
        CT.check("the second line: artist · album · app", [
            MusicCardRules.subtitle(artist: "Juniper Vale", album: "Northbound", app: .spotify),
            MusicCardRules.subtitle(artist: "Juniper Vale", album: nil, app: .appleMusic),
            MusicCardRules.subtitle(artist: nil, album: "Northbound", app: .spotify),
            MusicCardRules.subtitle(artist: "", album: "", app: .appleMusic),
        ], ["Juniper Vale · Northbound · Spotify", "Juniper Vale · Apple Music", "Northbound · Spotify", "Apple Music"])
        CT.check("track keys", [MusicCardRules.trackKey(app: .spotify, track: MusicTrack(name: "A", artist: "B", album: "C")),
                                MusicCardRules.trackKey(app: .appleMusic, track: MusicTrack(name: nil, artist: nil, album: nil))], ["spotify\nA\nB\nC", nil])

        CT.section("which face the card shows")
        CT.check("a refusal wins", MusicCardRules.face(denied: .spotify, shown: .spotify, lastShown: nil), .denied(.spotify))
        CT.check("a track", MusicCardRules.face(denied: nil, shown: .appleMusic, lastShown: .spotify), .track(.appleMusic))
        CT.check("idle after Spotify: Spotify", MusicCardRules.face(denied: nil, shown: nil, lastShown: .spotify), .idle(.spotify))
        CT.check("idle with nothing seen: Apple Music", MusicCardRules.face(denied: nil, shown: nil, lastShown: nil), .idle(.appleMusic))

        CT.section("seek and volume")
        CT.check("x on a bar", [MusicCardRules.fraction(x: 22, width: 44), MusicCardRules.fraction(x: -3, width: 44), MusicCardRules.fraction(x: 90, width: 44), MusicCardRules.fraction(x: 5, width: 0)], [0.5, 0, 1, 0])
        CT.check("the played part", [MusicCardRules.fraction(position: 50, duration: 200), MusicCardRules.fraction(position: 300, duration: 200), MusicCardRules.fraction(position: 5, duration: nil)], [0.25, 1, 0])
        CT.check("seek targets: whole seconds, never the last one", [MusicCardRules.seekTarget(fraction: 0.5, duration: 223), MusicCardRules.seekTarget(fraction: 1, duration: 223),
                                                                     MusicCardRules.seekTarget(fraction: -1, duration: 223), MusicCardRules.seekTarget(fraction: .nan, duration: 223)], [112, 222, 0, 0])
        CT.check("no seek without a duration of a second or more", [MusicCardRules.seekTarget(fraction: 0.5, duration: nil), MusicCardRules.seekTarget(fraction: 0.5, duration: 0.5), MusicCardRules.seekTarget(fraction: 0.5, duration: 1e12)], [nil, nil, nil])
        CT.check("volume from a bar", ([0, 0.004, 0.5, 0.626, 1, 2, -1, Double.nan] as [Double]).map(MusicCardRules.volume(fraction:)), [0, 0, 50, 63, 100, 100, 0, 0])
        CT.check("volume steps of 5, within 0 to 100", [MusicCardRules.stepped(50, by: 1), MusicCardRules.stepped(98, by: 1), MusicCardRules.stepped(3, by: -1)], [55, 100, 0])
        CT.check("the speaker", [0, 20, 50, 90].map(MusicCardRules.volumeSymbol), ["speaker.slash.fill", "speaker.wave.1.fill", "speaker.wave.2.fill", "speaker.wave.3.fill"])
        CT.check("a drag sends at most every 0.12 s; the release always", [
            MusicCardRules.sendsVolume(lastSent: nil, now: t0, final: false),
            MusicCardRules.sendsVolume(lastSent: t0, now: t0.addingTimeInterval(0.05), final: false),
            MusicCardRules.sendsVolume(lastSent: t0, now: t0.addingTimeInterval(0.2), final: false),
            MusicCardRules.sendsVolume(lastSent: t0, now: t0.addingTimeInterval(0.05), final: true),
            MusicCardRules.sendsVolume(lastSent: t0, now: t0.addingTimeInterval(-1), final: false),
        ], [true, false, true, true, true])

        CT.section("the read")
        CT.check("Spotify playing", MusicCardScripts.parseDetail(["playing", "223000", "72400", "true", "false", "62", "https://i.scdn.co/image/ab67"], app: .spotify),
                 MusicDetail(playback: .playing, duration: 223, position: 72.4, shuffle: true, repeatMode: .off, volume: 62, artworkURL: "https://i.scdn.co/image/ab67"))
        CT.check("Apple Music paused, repeat one, no cover address", MusicCardScripts.parseDetail(["paused", "245000", "41000", "false", "one", "40", ""], app: .appleMusic),
                 MusicDetail(playback: .paused, duration: 245, position: 41, shuffle: false, repeatMode: .one, volume: 40, artworkURL: nil))
        CT.check("what could not be read is unknown", MusicCardScripts.parseDetail(["playing", "", "", "", "", "", ""], app: .spotify), MusicDetail(playback: .playing))
        CT.check("numbers out of range are unknown, volume is held to 100", MusicCardScripts.parseDetail(["playing", "-5", "999999999999", "maybe", "all", "250", ""], app: .appleMusic),
                 MusicDetail(playback: .playing, repeatMode: .all, volume: 100))
        CT.check("stopped", MusicCardScripts.parseDetail(["stopped"], app: .spotify), MusicDetail(playback: .stopped))
        CT.check("a short or unknown answer is nothing", [MusicCardScripts.parseDetail(["playing", "1"], app: .spotify), MusicCardScripts.parseDetail([], app: .spotify),
                                                          MusicCardScripts.parseDetail(["kPSP", "", "", "", "", "", ""], app: .spotify)], [nil, nil, nil])

        CT.section("the scripts: each checks first that the app runs, and carries only numbers and fixed words")
        for app in MusicApp.allCases {
            let d = MusicCardScripts.detail(for: app)
            CT.checkTrue("\(app.label): the read checks first", d.hasPrefix("if application id \"\(app.bundleId)\" is not running then return {\"stopped\"}\ntell application id \"\(app.bundleId)\"\n"))
            CT.checkTrue("\(app.label): seven answers", d.contains("return {ps, du, pp, sh, rp, vo, au}") && d.hasSuffix("end tell"))
            CT.checkTrue("\(app.label): position in milliseconds, volume", d.contains("set pp to (((player position) * 1000) as integer) as string") && d.contains("set vo to (sound volume as integer) as string"))
        }
        let spotifyRead = MusicCardScripts.detail(for: .spotify), appleRead = MusicCardScripts.detail(for: .appleMusic)
        CT.checkTrue("Spotify reads shuffling, repeating and its cover's address", spotifyRead.contains("set sh to shuffling as string") && spotifyRead.contains("set rp to repeating as string") && spotifyRead.contains("set au to artwork url of current track"))
        CT.checkTrue("Apple Music reads shuffle enabled and song repeat, and no address", appleRead.contains("set sh to shuffle enabled as string") && appleRead.contains("set rp to song repeat as string") && !appleRead.contains("artwork url"))
        CT.checkTrue("Spotify's duration is already milliseconds, Apple Music's seconds become milliseconds",
                     spotifyRead.contains("set du to (((duration of current track) * 1) as integer) as string") && appleRead.contains("set du to (((duration of current track) * 1000) as integer) as string"))
        CT.check("seek", MusicCardScripts.script(.seek(seconds: 72), for: .spotify), "if application id \"com.spotify.client\" is running then\n    tell application id \"com.spotify.client\" to set player position to 72\nend if")
        CT.check("a seek before 0 is 0", MusicCardScripts.script(.seek(seconds: -4), for: .appleMusic), "if application id \"com.apple.Music\" is running then\n    tell application id \"com.apple.Music\" to set player position to 0\nend if")
        CT.check("shuffle", [MusicCardScripts.script(.shuffle(true), for: .spotify), MusicCardScripts.script(.shuffle(false), for: .appleMusic)], [
            "if application id \"com.spotify.client\" is running then\n    tell application id \"com.spotify.client\" to set shuffling to true\nend if",
            "if application id \"com.apple.Music\" is running then\n    tell application id \"com.apple.Music\" to set shuffle enabled to false\nend if",
        ])
        CT.check("repeat", [MusicCardScripts.script(.repeatMode(.one), for: .spotify), MusicCardScripts.script(.repeatMode(.off), for: .spotify),
                            MusicCardScripts.script(.repeatMode(.one), for: .appleMusic), MusicCardScripts.script(.repeatMode(.all), for: .appleMusic)], [
            "if application id \"com.spotify.client\" is running then\n    tell application id \"com.spotify.client\" to set repeating to true\nend if",
            "if application id \"com.spotify.client\" is running then\n    tell application id \"com.spotify.client\" to set repeating to false\nend if",
            "if application id \"com.apple.Music\" is running then\n    tell application id \"com.apple.Music\" to set song repeat to one\nend if",
            "if application id \"com.apple.Music\" is running then\n    tell application id \"com.apple.Music\" to set song repeat to all\nend if",
        ])
        CT.check("volume held to 0 to 100", [MusicCardScripts.script(.volume(150), for: .spotify), MusicCardScripts.script(.volume(-1), for: .appleMusic)], [
            "if application id \"com.spotify.client\" is running then\n    tell application id \"com.spotify.client\" to set sound volume to 100\nend if",
            "if application id \"com.apple.Music\" is running then\n    tell application id \"com.apple.Music\" to set sound volume to 0\nend if",
        ])
        let art = MusicCardScripts.appleMusicArtwork
        CT.checkTrue("Apple Music's cover: the app's own artwork bytes, checked first, no address", art.hasPrefix("if application id \"com.apple.Music\" is not running then return \"\"\n")
                     && art.contains("raw data of artwork 1 of current track") && !art.contains("http"))

        CT.section("the cover's address: https on Spotify's image servers only")
        let allowed = ["https://i.scdn.co/image/ab67616d0000b273", "https://mosaic.scdn.co/640/ab67", "https://image-cdn-ak.spotifycdn.com/image/ab67", "https://I.SCDN.CO/image/x", "https://i.scdn.co:443/image/x"]
        CT.check("allowed", allowed.filter { MusicArtworkRule.allowedURL($0) == nil }, [])
        let refused = ["http://i.scdn.co/image/x", "https://i.scdn.co.evil.example/x", "https://evilscdn.co/x", "https://scdn.co/x", "https://user@i.scdn.co/x", "https://u:p@i.scdn.co/x",
                       "https://i.scdn.co:8443/x", "https://i.scdn.co/x#y", "file:///etc/hosts", "", "https://open.spotify.com/oembed?url=x", "https://evil.example%2fi.scdn.co/x",
                       "https://i.scdn.co/ x", "https://i.scdn.co./x", "https://1.2.3.4/x", "ftp://i.scdn.co/x", "https://i.scdn.co/" + String(repeating: "a", count: 600)]
        CT.check("refused", refused.filter { MusicArtworkRule.allowedURL($0) != nil }, [])

        CT.section("the cover cache")
        CT.check("Spotify: by its allowed address", MusicArtworkRule.coverKey(app: .spotify, trackKey: "t", artworkURL: "https://i.scdn.co/image/a"), "spotify https://i.scdn.co/image/a")
        CT.check("Spotify without an allowed address: none, so nothing is fetched", [MusicArtworkRule.coverKey(app: .spotify, trackKey: "t", artworkURL: nil),
                                                                                  MusicArtworkRule.coverKey(app: .spotify, trackKey: "t", artworkURL: "http://i.scdn.co/a")], [nil, nil])
        CT.check("Apple Music: by the track", MusicArtworkRule.coverKey(app: .appleMusic, trackKey: "t", artworkURL: nil), "appleMusic t")
        CT.check("no track: none", MusicArtworkRule.coverKey(app: .appleMusic, trackKey: nil, artworkURL: nil), nil)
        var lru = MusicLRU<Int>(capacity: 2)
        lru.put("a", 1)
        lru.put("b", 2)
        CT.check("a hit", lru.get("a"), 1)
        lru.put("c", 3)
        CT.check("the least recently used goes", [lru.get("b"), lru.get("a"), lru.get("c")], [nil, 1, 3])
        lru.put("a", 9)
        CT.check("a put replaces and refreshes", [lru.keys, [String(lru.get("a") ?? 0)]], [["c", "a"], ["9"]])
        lru.clear()
        CT.check("clear", lru.keys, [])
        CT.check("the limits", [MusicArtworkRule.maxBytes, MusicArtworkRule.maxLocalBytes, MusicArtworkRule.cacheSize, MusicArtworkRule.thumbnailPixels, MusicArtworkRule.maxAddressLength],
                 [2_097_152, 16_777_216, 12, 108, 512])
        CT.check("the timeout", MusicArtworkRule.timeout, 10)
        CT.finish()
    }
}
```

**Create `scripts/test-music-card.sh` (complete; `chmod +x` it like the other test scripts):**
```bash
#!/usr/bin/env bash
# The music card's rules (MusicCard.swift, option C): the accent, repeat, the clock, the card's state, the words, seek and volume, the scripts, the cover's address and cache.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-music-card.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/MusicFollow.swift NotchBuddy/Sources/App/MusicCard.swift \
    tests/CatTestSupport.swift tests/MusicCardTests.swift \
    -o "$TEST_DIR/music-card-tests"
"$TEST_DIR/music-card-tests"
```

**Edit `.github/workflows/build.yml`.** Find (exactly once):
```yaml
      - name: Music pill rules (MusicFollow)
        run: bash scripts/test-music-follow.sh
```
Replace with:
```yaml
      - name: Music pill rules (MusicFollow)
        run: bash scripts/test-music-follow.sh

      - name: Music card rules (MusicCard, option C)
        run: bash scripts/test-music-card.sh
```

- [ ] Write `tests/MusicCardTests.swift`, `scripts/test-music-card.sh` and the `MusicFollowTests` edit first; run `bash scripts/test-music-card.sh` and see it fail to compile (no `MusicCard.swift`, no `tell`).
- [ ] Create `MusicCard.swift` and make the two `MusicFollow.swift` edits.
- [ ] `bash scripts/test-music-card.sh`, `bash scripts/test-music-follow.sh` and `bash scripts/test-music-wiring.sh` pass (the last unchanged: `MusicCard.swift` is not wired yet).
- [ ] `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds (run `xcodegen` once in each task that adds a file).
- [ ] Commit: `feat(music): the card's rules for option C (MusicCard.swift)`.

## Task 2: The cover loader (`nm-implementer-deep`, Sonnet 5.5, high; trigger 1)

**Why Sonnet:** a `URLSession` with a `Sendable` delegate that refuses redirects, an actor that hands a `CGImage` to the main actor, and a streamed body with a cap. The code below compiles cleanly under `swiftc -swift-version 6` (checked while writing this plan). If the app's build disagrees (a different SDK annotation on `CGImage` or `URLSessionTaskDelegate`), the implementer fixes the concurrency, not the rules: same allowlist, same caps, no redirect, no shared session.

**Files:** create `NotchBuddy/Sources/App/MusicArtworkLoader.swift`, `tests/MusicArtworkTests.swift`, `scripts/test-music-artwork.sh`; modify `tests/MusicWiringTests.swift`, `.github/workflows/build.yml`.

**Create `NotchBuddy/Sources/App/MusicArtworkLoader.swift` (complete):**
```swift
#if !APPSTORE
import Foundation
import CoreGraphics
import ImageIO

/// A decoded cover, at most MusicArtworkRule.thumbnailPixels a side. A CGImage never changes once made, so it may cross from the loader to the main actor.
struct MusicCover: @unchecked Sendable {
    let image: CGImage
}

/// The music card's covers (option C). A Spotify cover is the one network call music makes (owner's rule, 2026-11-05): https on Spotify's image servers only
/// (MusicArtworkRule.allowedURL, checked before the request and again on the response), through an ephemeral session with no cookies, no credentials and no cache,
/// no redirect followed, at most MusicArtworkRule.maxBytes within MusicArtworkRule.timeout. Apple Music's cover arrives as bytes from the app's own script.
/// Both are decoded here, off the main actor, into a small thumbnail. Nothing is logged, stored on disk or sent anywhere else.
actor MusicArtworkLoader {
    static let shared = MusicArtworkLoader()
    /// scripts/check-app-binary.sh looks for this marker: the GitHub build has it, the App Store build does not.
    static let marker = "NM_MUSIC_ARTWORK_FETCH"

    private static let noRedirect = MusicArtworkNoRedirect()
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = MusicArtworkRule.timeout
        config.timeoutIntervalForResource = MusicArtworkRule.timeout
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 2
        session = URLSession(configuration: config, delegate: Self.noRedirect, delegateQueue: nil)
        session.sessionDescription = Self.marker
    }

    /// The cover at the address Spotify's script gave, or nil: a refused address is never requested.
    func spotifyCover(_ address: String) async -> MusicCover? {
        guard let url = MusicArtworkRule.allowedURL(address) else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: MusicArtworkRule.timeout)
        request.httpShouldHandleCookies = false
        guard let (stream, response) = try? await session.bytes(for: request, delegate: Self.noRedirect),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              MusicArtworkRule.allowedURL(http.url?.absoluteString ?? "") != nil,
              http.expectedContentLength <= Int64(MusicArtworkRule.maxBytes) else { return nil }
        var bytes = Data()
        do {
            for try await byte in stream {
                bytes.append(byte)
                if bytes.count > MusicArtworkRule.maxBytes {
                    stream.task.cancel()
                    return nil
                }
            }
        } catch {
            return nil
        }
        return Self.thumbnail(bytes)
    }

    /// Apple Music's artwork bytes, decoded off the main actor.
    func decode(_ bytes: Data) -> MusicCover? { Self.thumbnail(bytes) }

    /// A small thumbnail through ImageIO, or nil for empty, oversized or unreadable bytes.
    nonisolated static func thumbnail(_ bytes: Data) -> MusicCover? {
        guard !bytes.isEmpty, bytes.count <= MusicArtworkRule.maxLocalBytes,
              let source = CGImageSourceCreateWithData(bytes as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: MusicArtworkRule.thumbnailPixels,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return MusicCover(image: image)
    }
}

/// Refuses every redirect: a cover is read from the exact address Spotify's script gave.
final class MusicArtworkNoRedirect: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        nil
    }
}
#endif
```

**Create `tests/MusicArtworkTests.swift` (complete):**
```swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// The music card's covers (MusicArtworkLoader, option C): the decoder makes a small thumbnail and refuses empty, broken and oversized bytes,
// and an address off Spotify's image servers is refused before any request. Nothing here touches the network.
// Run it through scripts/test-music-artwork.sh.

@main
enum MusicArtworkTests {
    @MainActor static func main() async {
        CT.section("the decoder: a small thumbnail, nothing else")
        let big = png(side: 640)
        let small = png(side: 40)
        let bigCover = MusicArtworkLoader.thumbnail(big)
        CT.check("a 640 px cover becomes 108 px", [bigCover?.image.width ?? 0, bigCover?.image.height ?? 0], [108, 108])
        CT.check("a 40 px cover is not blown up", MusicArtworkLoader.thumbnail(small)?.image.width ?? 0, 40)
        CT.checkTrue("the actor's decode is the same", await MusicArtworkLoader.shared.decode(big)?.image.width == 108)
        CT.checkTrue("empty bytes: nothing", MusicArtworkLoader.thumbnail(Data()) == nil)
        CT.checkTrue("bytes that are no picture: nothing", MusicArtworkLoader.thumbnail(Data("not a picture".utf8)) == nil)
        CT.checkTrue("more than the local cap: nothing", MusicArtworkLoader.thumbnail(Data(count: MusicArtworkRule.maxLocalBytes + 1)) == nil)

        CT.section("a refused address is never requested")
        for address in ["http://i.scdn.co/image/x", "https://example.com/cover.jpg", "https://open.spotify.com/oembed?url=x", "file:///etc/hosts", ""] {
            CT.checkTrue("refused before any request: \(address.isEmpty ? "(empty)" : address)", await MusicArtworkLoader.shared.spotifyCover(address) == nil)
        }
        CT.check("the marker", MusicArtworkLoader.marker, "NM_MUSIC_ARTWORK_FETCH")
        CT.finish()
    }

    /// A square PNG of one colour, made here.
    static func png(side: Int) -> Data {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return Data() }
        context.setFillColor(CGColor(red: 0.11, green: 0.73, blue: 0.33, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        guard let image = context.makeImage() else { return Data() }
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out as CFMutableData, UTType.png.identifier as CFString, 1, nil) else { return Data() }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return Data() }
        return out as Data
    }
}
```

**Create `scripts/test-music-artwork.sh` (complete; `chmod +x`):**
```bash
#!/usr/bin/env bash
# The music card's covers (MusicArtworkLoader, option C): the decoder makes a small thumbnail and refuses empty, broken and oversized bytes,
# and an address off Spotify's image servers is refused before any request. Nothing here touches the network.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-music-artwork.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/MusicFollow.swift NotchBuddy/Sources/App/MusicCard.swift NotchBuddy/Sources/App/MusicArtworkLoader.swift \
    tests/CatTestSupport.swift tests/MusicArtworkTests.swift \
    -o "$TEST_DIR/music-artwork-tests"
"$TEST_DIR/music-artwork-tests"
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.section("the view: words and the marker only")
```
Replace with:
```swift
        CT.section("the cover's fetch (option C): Spotify's image servers only, nothing kept, nothing followed")
        let loader = source("MusicArtworkLoader.swift"), card = source("MusicCard.swift")
        CT.checkTrue("MusicArtworkLoader.swift and MusicCard.swift are GitHub-only", loader.hasPrefix("#if !APPSTORE") && loader.hasSuffix("#endif\n") && card.hasPrefix("#if !APPSTORE") && card.hasSuffix("#endif\n"))
        let loaderNeedles = [
            "URLSessionConfiguration.ephemeral", "config.httpCookieStorage = nil", "config.httpShouldSetCookies = false", "config.urlCache = nil", "config.urlCredentialStorage = nil",
            "config.timeoutIntervalForResource = MusicArtworkRule.timeout", "session.sessionDescription = Self.marker", "static let marker = \"NM_MUSIC_ARTWORK_FETCH\"",
            "willPerformHTTPRedirection", "bytes.count > MusicArtworkRule.maxBytes", "kCGImageSourceThumbnailMaxPixelSize: MusicArtworkRule.thumbnailPixels",
        ]
        CT.check("the loader has every needle", loaderNeedles.filter { !loader.contains($0) }, [])
        CT.check("the address is checked before the request and again on the response", count("MusicArtworkRule.allowedURL(", in: loader), 2)
        CT.check("one request in the loader", count("session.bytes(for:", in: loader), 1)
        let fetchBanned = ["URLSession.shared", "oembed", "oEmbed", "http://", "UserDefaults", "FileManager", "write(to:", "appendAppLog", "print(", "NSLog", "Logger(", "os_log", "Timer", "asyncAfter", "Task.sleep", "NSImage(data:"]
        CT.check("no shared session, no oEmbed, no plain http, nothing stored or logged, no timer", fetchBanned.filter { loader.contains($0) || card.contains($0) }, [])

        CT.section("the view: words and the marker only")
```

**Edit `.github/workflows/build.yml`.** Find (exactly once):
```yaml
      - name: Music card rules (MusicCard, option C)
        run: bash scripts/test-music-card.sh
```
Replace with:
```yaml
      - name: Music card rules (MusicCard, option C)
        run: bash scripts/test-music-card.sh

      - name: Music card covers (the decoder and the allowlist, no network)
        run: bash scripts/test-music-artwork.sh
```

- [ ] Tests first: `bash scripts/test-music-artwork.sh` fails to compile (no loader).
- [ ] Create the loader; `bash scripts/test-music-artwork.sh` and `bash scripts/test-music-wiring.sh` pass.
- [ ] Debug build as in Task 1 succeeds with no new warning in `MusicArtworkLoader.swift`.
- [ ] Commit: `feat(music): Spotify and Apple Music covers, fetched and decoded in memory`.

## Task 3: The controller (`nm-implementer`, Haiku 5.5, high)

**Files:** replace `NotchBuddy/Sources/App/MusicController.swift`; modify `tests/MusicWiringTests.swift`.

What changes, against today's file:
- **Notifications:** the observer also takes the notification's numbers (Spotify's `Playback Position` and `Duration`, Apple Music's `Total Time`). `receive` gains `position:` and `durationMs:` (defaults nil, so `render-music.swift` and the fake events still call it as before).
- **Card state:** each app keeps a `MusicCardState` (`cards`), and a cover cache (`covers`) is added. `publish` copies the shown app's clock, shuffle, repeat, volume and cover, and remembers `lastShown`.
- **Reads:** `cardShown(_:)` and `readCard(_:)` (the read, one at a time per app), then `loadCover(_:)` (the cover).
- **Controls:** `seek(toFraction:)`, `toggleShuffle()`, `cycleRepeat()` and `setVolume(_:final:)` update the card at once and send through `cardCommand`, which uses the one guarded `send`.
- **Grant:** `noteGranted` reads the open card once on the first grant only. A read is itself a success, so reading on every success would loop.
- **Runner:** `ScriptResult` gains `.data(Data)`. When a script's answer is a single non-text, non-null descriptor (Apple Music's artwork), the runner hands back its bytes, capped at `MusicArtworkRule.maxLocalBytes`, and every other answer is extracted as before.
- **Unchanged:** `fetch`, the refusal check, `clearState`'s refusals, the generation, the queues, Open and every existing pin. `openLabel` and `deniedLabel` stay until Task 4.

**Replace `NotchBuddy/Sources/App/MusicController.swift` with (complete):**
```swift
#if !APPSTORE
import Foundation
import AppKit
import Combine

// MARK: - Music Controller

/// Follows Apple Music and Spotify through their distributed notifications and sends the controls to the app shown.
/// Singleton, @MainActor, GitHub build only. The rules (which app is shown, the scripts, the words, the card's numbers) are in MusicFollow.swift and MusicCard.swift; this file listens, reads, sends and publishes.
@MainActor
final class MusicController: ObservableObject {
    static let shared = MusicController()
    /// scripts/check-app-binary.sh looks for this marker: the GitHub build has it, the App Store build does not.
    static let marker = "NM_MUSIC_FOLLOWS_SPOTIFY"

    @Published var trackTitle: String?
    @Published var artist: String?
    @Published var album: String?
    /// The app whose track is on screen (MusicFollow.shown).
    @Published private(set) var shownApp: MusicApp?
    /// The app whose refusal is on screen (MusicFollow.deniedToShow).
    @Published private(set) var deniedApp: MusicApp?
    /// The last app shown, memory only: the idle card's app, and Open's while nothing is shown (MusicFollow.openApp).
    @Published private(set) var lastShown: MusicApp?
    /// The shown app's clock, shuffle, repeat and volume (MusicCardState) and its track's cover. Memory only.
    @Published private(set) var clock: MusicClock?
    @Published private(set) var shuffle: Bool?
    @Published private(set) var repeatMode: MusicRepeat?
    @Published private(set) var volume: Int?
    @Published private(set) var cover: MusicCover?

    private var follow = MusicFollow()
    private var denied: Set<MusicApp> = []
    private var lastDenied: MusicApp?
    /// Bumped on every emission of the pill's integrations: a read or script result from before it is dropped (MusicFollow.acceptsResult).
    private var generation = 0
    private var notifTokens: [Any] = []
    private var cancellables = Set<AnyCancellable>()
    // One queue per app: a Spotify prompt or a hung Spotify must not hold up Apple Music.
    private let appleMusicQueue = DispatchQueue(label: "io.github.aikusan.notchmeow.music.appleMusic")
    private let spotifyQueue = DispatchQueue(label: "io.github.aikusan.notchmeow.music.spotify")

    // The card (option C), memory only: each app's position, shuffle, repeat, volume and cover address, the covers, whether the card is on screen,
    // the reads in flight and the last volume sent.
    private var cards: [MusicApp: MusicCardState] = [:]
    private var covers = MusicLRU<MusicCover>(capacity: MusicArtworkRule.cacheSize)
    private var cardOnScreen = false
    private var readsInFlight: Set<MusicApp> = []
    private var readsAgain: Set<MusicApp> = []
    private var coverLoading: String?
    private var volumeSentAt: Date?

    /// The Open button's app: Spotify while Spotify is shown, else Music.
    var openLabel: String { MusicFollow.openApp(shown: shownApp, lastShown: lastShown) == .spotify ? "Spotify" : "Music" }
    /// The refused app's name for the card (the card is only shown while something is refused).
    var deniedLabel: String { deniedApp == .spotify ? "Spotify" : "Music" }

    private var isPillActive: Bool {
        AppState.shared.activeIntegrations.contains("integration_music")
    }

    private init() {
        // One observer per app. Each extracts Sendable values before crossing into @MainActor.
        for app in MusicApp.allCases {
            let token = DistributedNotificationCenter.default().addObserver(
                forName: NSNotification.Name(app.notificationName),
                object: nil,
                queue: .main
            ) { [weak self] notif in
                let info        = notif.userInfo
                let playerState = info?["Player State"] as? String
                let name        = info?["Name"]          as? String
                let artist      = info?["Artist"]        as? String
                let album       = info?["Album"]         as? String
                // Numbers only: Spotify's position (seconds) and duration (ms), Apple Music's Total Time (ms). MusicCardRules cleans them.
                let position    = (info?["Playback Position"] as? NSNumber)?.doubleValue
                let durationMs  = ((info?["Duration"] ?? info?["Total Time"]) as? NSNumber)?.doubleValue
                Task { @MainActor [weak self] in
                    self?.receive(app, playerState: playerState, name: name, artist: artist, album: album, position: position, durationMs: durationMs)
                }
            }
            notifTokens.append(token)
        }

        // An app launches: read its state only if the pill is on and macOS has granted Automation for it
        let launch = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notif in
            let bundleId = (notif.userInfo?[NSWorkspace.applicationUserInfoKey]
                as? NSRunningApplication)?.bundleIdentifier
            guard let app = MusicApp.of(bundleId: bundleId) else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard self.isPillActive, UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
                self.fetch(app)
            }
        }
        notifTokens.append(launch)

        // An app quits: forget what it announced and show what is left
        let terminate = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notif in
            let bundleId = (notif.userInfo?[NSWorkspace.applicationUserInfoKey]
                as? NSRunningApplication)?.bundleIdentifier
            guard let app = MusicApp.of(bundleId: bundleId) else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.follow.remove(app)
                self.cards[app] = nil
                self.publish()
            }
        }
        notifTokens.append(terminate)

        // The pill turned on: read every running, granted app; turned off: forget both
        AppState.shared.$activeIntegrations
            .sink { [weak self] integrations in
                guard let self else { return }
                self.generation += 1
                if integrations.contains("integration_music") {
                    for app in MusicApp.allCases where self.isRunning(app) && UserDefaults.standard.bool(forKey: app.grantedKey) {
                        self.fetch(app)
                    }
                } else {
                    self.clearState()
                }
            }
            .store(in: &cancellables)

        // The island expanded: each refused app that is running is asked once (no timer: the expansion is the only trigger)
        AppState.shared.$mode
            .removeDuplicates()
            .sink { [weak self] mode in
                guard mode == .expanded else { return }
                self?.recheckRefusals()
            }
            .store(in: &cancellables)
    }

    // MARK: - What the apps say

    /// What an app's notification says. Ignored while the pill is off, and for an unknown player state.
    func receive(_ app: MusicApp, playerState: String?, name: String?, artist: String?, album: String?, position: Double? = nil, durationMs: Double? = nil) {
        guard isPillActive, let playback = MusicPlayback.fromNotification(playerState) else { return }
        let track = MusicTrack(name: name, artist: artist, album: album)
        follow.apply(app, playback, track)
        let newTrack = noteCard(app, playback, track, position: position, duration: durationMs.map { $0 / 1000 })
        publish()
        // A new track of the shown app while the card is on screen: one read of what the notification does not carry. Never a control.
        if newTrack, follow.shown == app { readCard(app) }
    }

    /// macOS refused a script to this app (-1743). A refusal from an older generation, or while the pill is off, changes nothing.
    func noteDenied(_ app: MusicApp, generation gen: Int) {
        guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: isPillActive) else { return }
        denied.insert(app)
        lastDenied = app
        UserDefaults.standard.set(false, forKey: app.grantedKey)
        publish()
    }

    /// A script to this app ran: macOS has granted Automation for it, so an old refusal is cleared.
    private func noteGranted(_ app: MusicApp) {
        let wasGranted = UserDefaults.standard.bool(forKey: app.grantedKey)
        denied.remove(app)
        UserDefaults.standard.set(true, forKey: app.grantedKey)
        publish()
        // The first grant (the user's own click answered the prompt): the open card reads what it could not before. A later success reads nothing (a read is itself a success).
        if !wasGranted, cardOnScreen, follow.shown == app { readCard(app) }
    }

    private func fetch(_ app: MusicApp) {
        let gen = generation
        Task {
            let result = await send(app, MusicFollow.readScript(for: app), generation: gen)
            guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: isPillActive),
                  isRunning(app),
                  case .success(let values) = result, values.count >= 4,
                  let playback = MusicPlayback.fromScript(values[0]) else { return }
            let track = MusicTrack(name: values[1], artist: values[2], album: values[3])
            follow.apply(app, playback, track)
            noteCard(app, playback, track, position: nil, duration: nil)
            publish()
            if follow.shown == app { readCard(app) }
        }
    }

    /// Each refused app that is running is checked once, on its queue, with askUserIfNeeded false (it never prompts).
    private func recheckRefusals() {
        let running = Set(MusicApp.allCases.filter(isRunning))
        let gen = generation
        for app in MusicFollow.shouldRecheck(denied: denied, running: running, pillOn: isPillActive) {
            (app == .spotify ? spotifyQueue : appleMusicQueue).async {
                let desc = NSAppleEventDescriptor(bundleIdentifier: app.bundleId)
                let status = withExtendedLifetime(desc) {
                    AEDeterminePermissionToAutomateTarget(desc.aeDesc, typeWildCard, typeWildCard, false)
                }
                let allowed = MusicFollow.permissionAfterCheck(status: status)
                Task { @MainActor in MusicController.shared.applyRecheck(app, allowed: allowed, generation: gen) }
            }
        }
    }

    /// Allowed clears the app's refusal, as a script that ran would; denied or undetermined changes nothing.
    private func applyRecheck(_ app: MusicApp, allowed: Bool?, generation gen: Int) {
        guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: isPillActive), allowed == true else { return }
        noteGranted(app)
        if isPillActive { fetch(app) }
    }

    private func clearState() {
        follow.clear()
        cards = [:]
        covers.clear()
        publish()
    }

    /// The app's card follows its notification or the pill's read; a stop forgets it. True when the track changed.
    @discardableResult
    private func noteCard(_ app: MusicApp, _ playback: MusicPlayback, _ track: MusicTrack, position: Double?, duration: Double?) -> Bool {
        guard playback != .stopped else { cards[app] = nil; return false }
        var card = cards[app] ?? MusicCardState()
        let changed = card.noteTrack(key: MusicCardRules.trackKey(app: app, track: track), playing: playback == .playing,
                                     position: MusicCardRules.cleanPosition(position), duration: MusicCardRules.cleanDuration(duration), now: Date())
        cards[app] = card
        return changed
    }

    /// Copies the rules' answer into the published state, the cat's dance, the reveal and the pill's name.
    private func publish() {
        let track = follow.shownTrack
        trackTitle = track?.title
        artist     = track?.artist
        album      = track?.album
        shownApp   = follow.shown
        if let shown = follow.shown { lastShown = shown }
        deniedApp  = MusicFollow.deniedToShow(denied: denied, shown: follow.shown, lastDenied: lastDenied)
        AppState.shared.musicAutomationDenied = deniedApp != nil

        let card = follow.shown.flatMap { cards[$0] }
        clock      = card?.clock
        shuffle    = card?.shuffle
        repeatMode = card?.repeatMode
        volume     = card?.volume
        cover      = coverKey().flatMap { covers.get($0) }

        let wasPlaying = AppState.shared.musicPlaying
        let playing = follow.isPlaying
        AppState.shared.musicPlaying = playing
        syncTaskName()

        // Reveal only on the change from nothing playing to something playing, not when playback moves between the apps
        if playing && !wasPlaying {
            NotificationCenter.default.post(name: .musicReveal, object: nil)
        }
    }

    private func syncTaskName() {
        guard let idx = AppState.shared.tasks.firstIndex(where: { $0.id == "integration_music" }) else { return }
        let title = trackTitle ?? ""
        AppState.shared.tasks[idx].name = title.isEmpty
            ? (PillCatalog.definition(for: "integration_music")?.name ?? "Music")
            : title
    }

    private func isRunning(_ app: MusicApp) -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == app.bundleId }
    }

    // MARK: - The card on screen (option C)

    /// The card is on screen (the island open on the overview with the music pill's card) or not. Coming on screen it reads the shown app once:
    /// Spotify does not announce a seek made in its own window, and neither app announces shuffle, repeat or volume. Its clock runs from that read.
    func cardShown(_ onScreen: Bool) {
        let was = cardOnScreen
        cardOnScreen = onScreen
        if onScreen, !was, let app = follow.shown { readCard(app) }
    }

    /// One read of the app's position, shuffle, repeat, volume and cover address: only while the card is on screen, only for a running app whose Automation
    /// is already granted (the prompt comes only after a click), one at a time per app (a request during a read runs once after it). Then its cover.
    private func readCard(_ app: MusicApp) {
        guard cardOnScreen, isPillActive, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
        guard !readsInFlight.contains(app) else { readsAgain.insert(app); return }
        readsInFlight.insert(app)
        let gen = generation
        Task {
            let result = await send(app, MusicCardScripts.detail(for: app), generation: gen)
            readsInFlight.remove(app)
            if readsAgain.remove(app) != nil { readCard(app) }
            guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: isPillActive),
                  case .success(let values) = result,
                  let detail = MusicCardScripts.parseDetail(values, app: app), detail.playback != .stopped,
                  var card = cards[app] else { return }
            card.apply(detail, now: Date())
            cards[app] = card
            publish()
            loadCover(app)
        }
    }

    private func coverKey() -> String? {
        guard let app = follow.shown, let card = cards[app] else { return nil }
        return MusicArtworkRule.coverKey(app: app, trackKey: card.trackKey, artworkURL: card.artworkURL)
    }

    /// The shown track's cover, once per track while the card is on screen: the memory cache, else Spotify's image server (only the address Spotify's
    /// own script gave) or Apple Music's own artwork bytes (no network). A cover that could not be had is tried again the next time the card comes on screen.
    private func loadCover(_ app: MusicApp) {
        guard cardOnScreen, follow.shown == app, let key = coverKey(), coverLoading != key else { return }
        if let hit = covers.get(key) { cover = hit; return }
        coverLoading = key
        let gen = generation
        let address = cards[app]?.artworkURL
        Task {
            var found: MusicCover?
            switch app {
            case .spotify:
                if let address { found = await MusicArtworkLoader.shared.spotifyCover(address) }
            case .appleMusic:
                if case .data(let bytes) = await send(app, MusicCardScripts.appleMusicArtwork, generation: gen) {
                    found = await MusicArtworkLoader.shared.decode(bytes)
                }
            }
            if coverLoading == key { coverLoading = nil }
            guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: isPillActive), let found else { return }
            covers.put(key, found)
            publish()
        }
    }

    // MARK: - Playback controls: they go to the app shown

    func playPause() { control(.playPause) }
    func nextTrack() { control(.next) }
    func previousTrack() { control(.previous) }

    private func control(_ command: MusicCommand) {
        guard let app = follow.shown else { return }
        let gen = generation
        Task { await send(app, MusicFollow.script(command, for: app), generation: gen) }
    }

    /// The card's seek bar: the clock moves at once, the app follows.
    func seek(toFraction fraction: Double) {
        guard let app = follow.shown, var card = cards[app],
              let target = MusicCardRules.seekTarget(fraction: fraction, duration: card.clock.duration) else { return }
        card.clock.seek(to: Double(target), at: Date())
        cards[app] = card
        publish()
        cardCommand(.seek(seconds: target), to: app)
    }

    func toggleShuffle() {
        guard let app = follow.shown else { return }
        let on = !(cards[app]?.shuffle ?? false)
        cards[app]?.shuffle = on
        publish()
        cardCommand(.shuffle(on), to: app, readBack: true)
    }

    func cycleRepeat() {
        guard let app = follow.shown else { return }
        let mode = (cards[app]?.repeatMode ?? .off).next(for: app)
        cards[app]?.repeatMode = mode
        publish()
        cardCommand(.repeatMode(mode), to: app, readBack: true)
    }

    /// The card's volume: shown at once; a drag sends at most one change per MusicCardRules.volumeSendGap (the next step carries the latest value), the release always.
    func setVolume(_ value: Int, final: Bool) {
        guard let app = follow.shown else { return }
        let v = min(100, max(0, value))
        cards[app]?.volume = v
        publish()
        let now = Date()
        guard MusicCardRules.sendsVolume(lastSent: volumeSentAt, now: now, final: final) else { return }
        volumeSentAt = final ? nil : now
        cardCommand(.volume(v), to: app)
    }

    /// Shuffle and repeat are read back after they are sent: an app that ignored the change shows its real state again.
    private func cardCommand(_ command: MusicCardCommand, to app: MusicApp, readBack: Bool = false) {
        let gen = generation
        Task {
            await send(app, MusicCardScripts.script(command, for: app), generation: gen)
            if readBack { readCard(app) }
        }
    }

    /// Opens the shown app by its bundle ID (or, with nothing shown, the last one shown): activates it if it runs, else opens it (Spotify is never replaced by Music).
    func openMusic() {
        let app = MusicFollow.openApp(shown: shownApp, lastShown: lastShown)
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == app.bundleId }) {
            running.activate(options: .activateIgnoringOtherApps)
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleId) {
            NSWorkspace.shared.open(url)
        }
    }

    func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - AppleScript: the one guarded path to an app

    /// A script's answer: its text items, or (Apple Music's artwork) a picture's bytes, at most MusicArtworkRule.maxLocalBytes.
    enum ScriptResult { case success([String]), data(Data), error }

    /// Sends a script only to a running app: an app that is not running is never asked, so it is never launched.
    @discardableResult
    private func send(_ app: MusicApp, _ source: String, generation gen: Int) async -> ScriptResult {
        guard isRunning(app) else { return .error }
        return await runAppleScript(source, app: app, runningBefore: true, generation: gen)
    }

    @discardableResult
    private func runAppleScript(_ source: String, app: MusicApp, runningBefore: Bool, generation gen: Int) async -> ScriptResult {
        await withCheckedContinuation { cont in
            (app == .spotify ? spotifyQueue : appleMusicQueue).async {
                let script = NSAppleScript(source: source)!
                var errDict: NSDictionary?
                let desc = script.executeAndReturnError(&errDict)
                if let errDict {
                    let code = (errDict[NSAppleScript.errorNumber] as? Int) ?? 0
                    if code == MusicFollow.deniedCode {
                        Task { @MainActor in MusicController.shared.noteDenied(app, generation: gen) }
                        cont.resume(returning: .error)
                    } else {
                        cont.resume(returning: .error)
                    }
                    return
                }
                // The grant is recorded only if the app was running before the script and still is after it
                let runningAfter = !NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleId).isEmpty
                if MusicFollow.grantRecorded(runningBefore: runningBefore, runningAfter: runningAfter) {
                    Task { @MainActor in MusicController.shared.noteGranted(app) }
                }
                // Extract values on this queue before resuming (avoids NSAppleEventDescriptor Sendable issues)
                let count = desc.numberOfItems
                if count == 0, desc.stringValue == nil, desc.descriptorType != DescType(typeNull) {
                    // A picture (Apple Music's artwork): its bytes, within the cap
                    let bytes = desc.data
                    cont.resume(returning: bytes.isEmpty || bytes.count > MusicArtworkRule.maxLocalBytes ? .error : .data(bytes))
                    return
                }
                var values: [String] = []
                if count > 0 {
                    for i in 1...count {
                        values.append(desc.atIndex(i)?.stringValue ?? "")
                    }
                } else {
                    values = [desc.stringValue ?? ""]
                }
                cont.resume(returning: .success(values))
            }
        }
    }
}
#endif
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("openMusic asks MusicFollow.openApp for the app", c.contains("MusicFollow.openApp(shown: shownApp)"))
```
Replace with:
```swift
        CT.checkTrue("openMusic asks MusicFollow.openApp for the app (the shown one, else the last shown)", c.contains("MusicFollow.openApp(shown: shownApp, lastShown: lastShown)"))
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("the pill going off keeps both refusals: the refusal is macOS's answer, so it survives the toggle", c.contains("private func clearState() {\n        follow.clear()\n        publish()"))
```
Replace with:
```swift
        CT.checkTrue("the pill going off keeps both refusals (macOS's answer survives the toggle) and forgets the cards and covers", c.contains("private func clearState() {\n        follow.clear()\n        cards = [:]\n        covers.clear()\n        publish()"))
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.section("the view: words and the marker only")
```
Replace with:
```swift
        CT.section("the card's reads and controls (option C): only while the card is on screen, through the one guarded path, never on a timer")
        let cardNeedles = [
            "guard cardOnScreen, isPillActive, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }",
            "guard !readsInFlight.contains(app) else { readsAgain.insert(app); return }",
            "await send(app, MusicCardScripts.detail(for: app), generation: gen)",
            "await send(app, MusicCardScripts.script(command, for: app), generation: gen)",
            "await send(app, MusicCardScripts.appleMusicArtwork, generation: gen)",
            "if onScreen, !was, let app = follow.shown { readCard(app) }",
            "if newTrack, follow.shown == app { readCard(app) }",
            "if !wasGranted, cardOnScreen, follow.shown == app { readCard(app) }",
            "position: MusicCardRules.cleanPosition(position), duration: MusicCardRules.cleanDuration(duration)",
            "MusicCardRules.sendsVolume(lastSent: volumeSentAt, now: now, final: final)",
            "bytes.isEmpty || bytes.count > MusicArtworkRule.maxLocalBytes ? .error : .data(bytes)",
            "guard cardOnScreen, follow.shown == app, let key = coverKey(), coverLoading != key else { return }",
        ]
        CT.check("the controller has every card needle", cardNeedles.filter { !c.contains($0) }, [])
        CT.check("a cover is fetched in one place", count("MusicArtworkLoader.shared.spotifyCover(", in: c), 1)
        let receiveBody = c.components(separatedBy: "func receive(").dropFirst().first?.components(separatedBy: "func noteDenied(").first ?? "?"
        CT.checkTrue("a notification brings no address and no control: receive reads the card at most", !receiveBody.contains("artworkURL") && !receiveBody.contains("MusicCardScripts.script(") && !receiveBody.contains("control("))
        CT.check("the generation is still bumped by the integrations sink only", count("generation += 1", in: c), 1)

        CT.section("the view: words and the marker only")
```

- [ ] Wiring edits first: `bash scripts/test-music-wiring.sh` fails on the new needles.
- [ ] Replace the controller. `bash scripts/test-music-wiring.sh`, `test-music-follow.sh`, `test-music-card.sh`, `test-music-artwork.sh` and `test-fake-music-events.sh` pass.
- [ ] Debug build succeeds (the old card still compiles: `openLabel`, `deniedLabel`, `statusLine` and `secondLine` are still there).
- [ ] Commit: `feat(music): the controller reads and drives the card while it is on screen`.

## Task 4: The card's views (`nm-implementer`, Haiku 5.5, high)

**Files:** create `NotchBuddy/Sources/App/MusicCardViews.swift`; modify `NotchBuddy/Sources/App/IslandViewContent.swift` (music parts only), `NotchBuddy/Sources/App/MusicController.swift`, `NotchBuddy/Sources/App/MusicFollow.swift`, `tests/MusicFollowTests.swift`, `tests/MusicWiringTests.swift`.

Upstream's pieces (`NowPlayingArtwork`, `NowPlayingProgress`, `NowPlayingVolume`, `NowPlayingBar`, `NowPlayingIconButton`, `NowPlayingPressStyle`) are ported by hand under NotchMeow's own names. They follow the sample's colours: the played part and the volume are drawn in the accent, the time is `#8E939C`, previous and next are `#C5C8CD`, shuffle and repeat are `#8E939C` when off and the accent when on. The sizes are upstream's.

**Create `NotchBuddy/Sources/App/MusicCardViews.swift` (complete):**
```swift
#if !APPSTORE
import SwiftUI
import AppKit

// The open island's music card, option C (the owner's choice of 2026-11-05): upstream's Spotify card layout, ported by hand, on NotchMeow's one card for Apple Music
// and Spotify, accented in the shown app's colour. The views take plain values (MusicCardModel) and closures (MusicCardActions), so scripts/render-music.swift draws every
// face without the app; MusicCardView (IslandViewContent.swift) feeds them from MusicController.
// The left card is 322 × 98 pt and the cat keeps its 108 pt slot, so the rows have 202 pt (168 pt when the card is shifted for cat 2); the ↗ button sits top-right.

struct MusicCardModel {
    var face: MusicCardRules.Face
    var title = ""
    var subtitle = ""
    var playing = false
    /// The island is open on the overview: the clock runs only then.
    var onScreen = true
    var clock: MusicClock?
    var shuffle: Bool?
    var repeatMode: MusicRepeat?
    var volume: Int?
    var cover: MusicCover?
}

struct MusicCardActions {
    var open: @MainActor () -> Void = {}
    var openSettings: @MainActor () -> Void = {}
    var playPause: @MainActor () -> Void = {}
    var previous: @MainActor () -> Void = {}
    var next: @MainActor () -> Void = {}
    var seek: @MainActor (Double) -> Void = { _ in }
    var shuffle: @MainActor () -> Void = {}
    var cycleRepeat: @MainActor () -> Void = {}
    var volume: @MainActor (Int, Bool) -> Void = { _, _ in }
}

struct MusicCardContent: View {
    let model: MusicCardModel
    let actions: MusicCardActions

    var body: some View {
        Group {
            switch model.face {
            case .denied(let app): denied(app)
            case .track(let app): track(app)
            case .idle(let app): idle(app)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.top, 4)
    }

    // MARK: The track: artwork row, time row, controls row (4 + 36 + 7 + 10 + 4 + 18 pt, under the card's 98)

    private func track(_ app: MusicApp) -> some View {
        let accent = Color(hex: app.accentHex)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 9) {
                Button(action: actions.open) {
                    MusicArtworkView(cover: model.cover, accent: accent)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(MusicPressStyle())
                .help("Open \(app.label)")
                .accessibilityLabel("Open \(app.label)")

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Circle().fill(accent).frame(width: 7, height: 7)
                        Text(model.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(hex: "#F5F6F8"))
                            .lineLimit(1).truncationMode(.tail)
                    }
                    Text(model.subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#8E939C"))
                        .lineLimit(1).truncationMode(.tail)
                }
                Spacer(minLength: 0)
            }
            .padding(.trailing, 24)   // the ↗ button sits top-right
            .padding(.top, 4)

            // The position runs on its own only while the card is on screen and playing
            TimelineView(.animation(minimumInterval: 0.5, paused: !model.playing || !model.onScreen || model.clock == nil)) { context in
                MusicProgressRow(position: model.clock?.position(at: context.date) ?? 0, duration: model.clock?.duration, accent: accent, onSeek: actions.seek)
            }
            .padding(.top, 7)

            controls(app, accent: accent)
                .padding(.top, 4)
        }
        .padding(.leading, 108)
        .padding(.trailing, 12)
    }

    private func controls(_ app: MusicApp, accent: Color) -> some View {
        let mode = model.repeatMode ?? .off
        let shuffleOn = model.shuffle == true
        let buttons = HStack(spacing: 10) {
            MusicIconButton(icon: "shuffle", size: 10, tint: shuffleOn ? accent : Color(hex: "#8E939C"),
                            label: shuffleOn ? "Shuffle on" : "Shuffle off", action: actions.shuffle)
            MusicIconButton(icon: "backward.fill", size: 11, tint: Color(hex: "#C5C8CD"), label: "Previous", action: actions.previous)
            Button(action: actions.playPause) {
                ZStack {
                    Circle().fill(Color(hex: "#F5F6F8"))
                    Image(systemName: model.playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(Color(hex: "#0E0F11"))
                        .offset(x: model.playing ? 0 : 1)
                }
                .frame(width: 20, height: 20)
            }
            .buttonStyle(MusicPressStyle())
            .help(model.playing ? "Pause" : "Play")
            .accessibilityLabel(model.playing ? "Pause" : "Play")
            MusicIconButton(icon: "forward.fill", size: 11, tint: Color(hex: "#C5C8CD"), label: "Next", action: actions.next)
            MusicIconButton(icon: mode.symbol, size: 10, tint: mode.isOn ? accent : Color(hex: "#8E939C"), label: mode.label, action: actions.cycleRepeat)
        }
        // In the card shifted for cat 2 (168 pt) the volume steps aside; the transport keeps its place.
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                buttons
                Spacer(minLength: 8)
                MusicVolumeControl(volume: model.volume, accent: accent, onChange: actions.volume)
            }
            HStack(spacing: 0) {
                buttons
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Idle and refused (the layout of the other idle cards)

    private func idle(_ app: MusicApp) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(Color(hex: app.accentHex)).frame(width: 7, height: 7)
                Text(app.label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color(hex: "#F5F6F8"))
                Spacer(minLength: 2)
            }
            .padding(.top, 6)
            HStack(spacing: 5) {
                Circle().fill(Color(hex: "#22C55E")).frame(width: 5, height: 5)
                Text("Not playing")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#8E939C"))
            }
            .padding(.top, 2)
            Button("Open \(app.label)", action: actions.open)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Color(hex: app.accentHex))
                .buttonStyle(.plain)
        }
        .padding(.leading, 108)
        .padding(.trailing, 36)
    }

    private func denied(_ app: MusicApp) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(Color(hex: "#F4505E")).frame(width: 7, height: 7)
                Text(app.label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color(hex: "#F5F6F8"))
                Spacer(minLength: 2)
            }
            .padding(.top, 6)
            Text("Allow NotchMeow to control \(app.label)")
                .font(.system(size: 11))
                .foregroundColor(Color(hex: "#8E939C"))
            Button("Open Settings…", action: actions.openSettings)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Color(hex: app.accentHex))
                .buttonStyle(.plain)
                .padding(.top, 2)
        }
        .padding(.leading, 108)
        .padding(.trailing, 36)
    }
}

// MARK: - The pieces (ported by hand from upstream's NowPlayingViews.swift, MIT)

struct MusicArtworkView: View {
    let cover: MusicCover?
    let accent: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.06))
            if let cover {
                Image(decorative: cover.image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(accent.opacity(0.7))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
        .contentShape(Rectangle())
    }
}

/// Elapsed and remaining time around the bar; a click or drag on the bar seeks (only with a known duration).
struct MusicProgressRow: View {
    let position: Double
    let duration: Double?
    let accent: Color
    let onSeek: @MainActor (Double) -> Void
    @State private var dragFraction: Double?

    var body: some View {
        let canSeek = MusicCardRules.seekTarget(fraction: 0, duration: duration) != nil
        let shown = dragFraction.map { $0 * (duration ?? 0) } ?? position
        HStack(spacing: 6) {
            Text(MusicCardRules.time(shown))
                .frame(minWidth: 26, alignment: .trailing)
            MusicSlider(fraction: dragFraction ?? MusicCardRules.fraction(position: position, duration: duration), accent: accent, enabled: canSeek,
                        onChange: { dragFraction = $0 },
                        onCommit: { fraction in
                            onSeek(fraction)
                            dragFraction = nil
                        })
                .frame(height: 10)
                .accessibilityLabel("Seek")
                .accessibilityValue(MusicCardRules.time(shown))
            Text(MusicCardRules.remaining(position: shown, duration: duration))
                .frame(minWidth: 28, alignment: .leading)
        }
        .font(.system(size: 9.5).monospacedDigit())
        .foregroundColor(Color(hex: "#8E939C"))
    }
}

/// The app's own volume (not the Mac's), 44 pt; off until a read has said what it is.
struct MusicVolumeControl: View {
    let volume: Int?
    let accent: Color
    let onChange: @MainActor (Int, Bool) -> Void

    var body: some View {
        let v = volume ?? 0
        HStack(spacing: 5) {
            Image(systemName: MusicCardRules.volumeSymbol(v))
                .font(.system(size: 9))
                .foregroundColor(Color(hex: "#8E939C"))
                .frame(width: 13, alignment: .trailing)
            MusicSlider(fraction: Double(v) / 100, accent: accent, enabled: volume != nil,
                        onChange: { onChange(MusicCardRules.volume(fraction: $0), false) },
                        onCommit: { onChange(MusicCardRules.volume(fraction: $0), true) })
                .frame(width: 44, height: 10)
        }
        .help(Text(verbatim: "Volume \(v)%"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Volume")
        .accessibilityValue(Text(verbatim: "\(v)%"))
        .accessibilityAdjustableAction { direction in
            guard volume != nil else { return }
            switch direction {
            case .increment: onChange(MusicCardRules.stepped(v, by: 1), true)
            case .decrement: onChange(MusicCardRules.stepped(v, by: -1), true)
            @unknown default: break
            }
        }
    }
}

/// A thin bar: the played part in the accent, a knob on hover or drag. Click or drag anywhere on it.
struct MusicSlider: View {
    let fraction: Double
    let accent: Color
    let enabled: Bool
    let onChange: @MainActor (Double) -> Void
    let onCommit: @MainActor (Double) -> Void

    @State private var hovering = false
    @State private var dragging = false

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let f = min(1, max(0, fraction))
            let active = enabled && (hovering || dragging)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 4)
                Capsule()
                    .fill(enabled ? accent : Color(hex: "#6B7079"))
                    .frame(width: w * f, height: 4)
                if active {
                    Circle()
                        .fill(Color(hex: "#F5F6F8"))
                        .frame(width: 9, height: 9)
                        .shadow(color: .black.opacity(0.4), radius: 2)
                        .offset(x: min(w - 9, max(0, w * f - 4.5)))
                }
            }
            .frame(width: w, height: geo.size.height)
            .contentShape(Rectangle())
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        guard enabled else { return }
                        dragging = true
                        onChange(MusicCardRules.fraction(x: g.location.x, width: w))
                    }
                    .onEnded { g in
                        guard enabled else { return }
                        dragging = false
                        onCommit(MusicCardRules.fraction(x: g.location.x, width: w))
                    }
            )
        }
    }
}

struct MusicIconButton: View {
    let icon: String
    let size: CGFloat
    let tint: Color
    let label: String
    let action: @MainActor () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(hovered ? tint.lighter(by: 0.2) : tint)
                .frame(width: 16, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(MusicPressStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovered = h } }
        .help(label)
        .accessibilityLabel(label)
    }
}

struct MusicPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
#endif
```

**Edit `NotchBuddy/Sources/App/IslandViewContent.swift`** (`musicIsActive`: the card draws all three faces). Find (exactly once):
```swift
    // Apple Music: show card when a track is loaded (playing or paused) or automation is denied
    private var musicIsActive: Bool {
        #if !APPSTORE
        guard task.id == "integration_music" else { return false }
        if appState.musicAutomationDenied { return true }
        return MusicController.shared.trackTitle != nil
        #else
```
Replace with:
```swift
    // The music pill always shows its own card (option C): it draws the track, the idle and the refusal faces itself
    private var musicIsActive: Bool {
        #if !APPSTORE
        return task.id == "integration_music"
        #else
```

**Edit `NotchBuddy/Sources/App/IslandViewContent.swift`** (the generic card's music status dot, which no longer runs). Find (exactly once):
```swift
    private var statusDot: Color {
        #if !APPSTORE
        if task.id == "integration_music" {
            if appState.musicAutomationDenied { return Color(hex: "#F4505E") }
            return appState.musicPlaying ? Color(hex: "#FA2D48") : Color(hex: "#22C55E")
        }
        #endif
```
Replace with:
```swift
    private var statusDot: Color {
```

**Edit `NotchBuddy/Sources/App/IslandViewContent.swift`** (its music status line, which no longer runs). Find (exactly once):
```swift
    private var statusLabel: String {
        #if !APPSTORE
        if task.id == "integration_music" {
            return MusicFollow.statusLine(shown: MusicController.shared.shownApp, playing: appState.musicPlaying, title: MusicController.shared.trackTitle, denied: MusicController.shared.deniedApp)
        }
        #endif
```
Replace with:
```swift
    private var statusLabel: String {
```

**Edit `NotchBuddy/Sources/App/IslandViewContent.swift`** (its music buttons, which no longer run). Find (exactly once):
```swift
                    } else if task.id == "integration_music" {
                        #if !APPSTORE
                        Button("Open \(MusicController.shared.openLabel)") { MusicController.shared.openMusic() }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Color(hex: task.color).opacity(0.85))
                            .buttonStyle(.plain)
                        if appState.musicAutomationDenied {
                            Button("Open Settings…") { MusicController.shared.openAutomationSettings() }
                                .font(.system(size: 11))
                                .foregroundColor(Color(hex: "#8E939C"))
                                .buttonStyle(.plain)
                        }
                        #endif
                    } else if n8nHasActivity {
```
Replace with:
```swift
                    } else if n8nHasActivity {
```

**Edit `NotchBuddy/Sources/App/IslandViewContent.swift`** (`MusicCardView`). Find (exactly once):
```swift
// MARK: - Music Card View (GitHub build only)

#if !APPSTORE
struct MusicCardView: View {
    @ObservedObject private var controller = MusicController.shared
    @ObservedObject private var appState = AppState.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if appState.musicAutomationDenied {
                // Automation denied — prompt user to fix
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: "#F4505E"))
                        .frame(width: 7, height: 7)
                    Text(controller.deniedLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(hex: "#F5F6F8"))
                    Spacer(minLength: 2)
                }
                .padding(.top, 6)
                .padding(.leading, 108)
                .padding(.trailing, 36)

                Text("Allow NotchMeow to control \(controller.deniedLabel)")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#8E939C"))
                    .padding(.leading, 108)
                    .padding(.trailing, 12)

                Button("Open Settings…") { MusicController.shared.openAutomationSettings() }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Color(hex: "#FA2D48").opacity(0.85))
                    .buttonStyle(.plain)
                    .padding(.leading, 108)
                    .padding(.top, 2)
            } else {
                // Line 1: dot + title
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: "#FA2D48"))
                        .frame(width: 7, height: 7)
                    if let title = controller.trackTitle {
                        Text(title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(hex: "#F5F6F8"))
                            .lineLimit(1).truncationMode(.tail)
                            .frame(maxWidth: 150, alignment: .leading)
                    }
                }
                .padding(.top, 6)
                .padding(.leading, 108)

                // Line 2: artist
                if let line = MusicFollow.secondLine(artist: controller.artist, app: controller.shownApp) {
                    Text(line)
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#8E939C"))
                        .lineLimit(1).truncationMode(.tail)
                        .frame(maxWidth: 150, alignment: .leading)
                        .padding(.leading, 108)
                }

                // Line 3: controls
                HStack(spacing: 8) {
                    Button(action: { MusicController.shared.previousTrack() }) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: "#8E939C"))
                    }
                    .buttonStyle(.plain)
                    Button(action: { MusicController.shared.playPause() }) {
                        Image(systemName: appState.musicPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: "#FA2D48"))
                    }
                    .buttonStyle(.plain)
                    Button(action: { MusicController.shared.nextTrack() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: "#8E939C"))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, 108)
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.top, 4)
    }
}
#endif
```
Replace with:
```swift
// MARK: - Music Card View (GitHub build only)

#if !APPSTORE
/// The open island's music card (option C): MusicCardContent (MusicCardViews.swift) fed from MusicController. It tells the controller when it is on screen
/// (the island open on the overview), which then reads the shown app once; its clock runs only then.
struct MusicCardView: View {
    @ObservedObject private var controller = MusicController.shared
    @ObservedObject private var appState = AppState.shared

    var body: some View {
        let onScreen = appState.view == .overview
        MusicCardContent(model: model(onScreen: onScreen), actions: actions)
            .onAppear { MusicController.shared.cardShown(onScreen) }
            .onChange(of: onScreen) { _, now in MusicController.shared.cardShown(now) }
            .onDisappear { MusicController.shared.cardShown(false) }
    }

    private func model(onScreen: Bool) -> MusicCardModel {
        let face = MusicCardRules.face(denied: controller.deniedApp, shown: controller.shownApp, lastShown: controller.lastShown)
        guard case .track(let app) = face else { return MusicCardModel(face: face) }
        return MusicCardModel(
            face: face,
            title: MusicCardRules.title(controller.trackTitle, app: app),
            subtitle: MusicCardRules.subtitle(artist: controller.artist, album: controller.album, app: app),
            playing: appState.musicPlaying,
            onScreen: onScreen,
            clock: controller.clock,
            shuffle: controller.shuffle,
            repeatMode: controller.repeatMode,
            volume: controller.volume,
            cover: controller.cover)
    }

    private var actions: MusicCardActions {
        let music = MusicController.shared
        return MusicCardActions(
            open: { music.openMusic() },
            openSettings: { music.openAutomationSettings() },
            playPause: { music.playPause() },
            previous: { music.previousTrack() },
            next: { music.nextTrack() },
            seek: { music.seek(toFraction: $0) },
            shuffle: { music.toggleShuffle() },
            cycleRepeat: { music.cycleRepeat() },
            volume: { music.setVolume($0, final: $1) })
    }
}
#endif
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`** (the old card's labels). Find (exactly once):
```swift
    /// The Open button's app: Spotify while Spotify is shown, else Music.
    var openLabel: String { MusicFollow.openApp(shown: shownApp, lastShown: lastShown) == .spotify ? "Spotify" : "Music" }
    /// The refused app's name for the card (the card is only shown while something is refused).
    var deniedLabel: String { deniedApp == .spotify ? "Spotify" : "Music" }

    private var isPillActive: Bool {
```
Replace with:
```swift
    private var isPillActive: Bool {
```

**Edit `NotchBuddy/Sources/App/MusicFollow.swift`** (the old card's words). Find (exactly once):
```swift
    // The words.

    static func statusLine(shown: MusicApp?, playing: Bool, title: String?, denied: MusicApp?) -> String {
        if let denied { return "\(denied.label): automation not allowed" }
        guard let shown else { return "Not playing" }
        guard playing else { return "\(shown.label) · Paused" }
        let name = title.flatMap { $0.isEmpty ? nil : $0 } ?? "Unknown"
        return "\(shown.label) · Playing · \(name)"
    }

    static func secondLine(artist: String?, app: MusicApp?) -> String? {
        let name = artist.flatMap { $0.isEmpty ? nil : $0 }
        if let name, let app { return "\(name) · \(app.label)" }
        return name ?? app?.label
    }

    /// A refusal shows only for the app it concerns: the shown one, or with nothing shown the last refusal.
```
Replace with:
```swift
    /// A refusal shows only for the app it concerns: the shown one, or with nothing shown the last refusal.
```

**Edit `tests/MusicFollowTests.swift`.** Find (exactly once):
```swift
        CT.section("the words")
        CT.check("playing", MusicFollow.statusLine(shown: .spotify, playing: true, title: "S", denied: nil), "Spotify · Playing · S")
        CT.check("playing, no title", MusicFollow.statusLine(shown: .appleMusic, playing: true, title: nil, denied: nil), "Apple Music · Playing · Unknown")
        CT.check("paused", MusicFollow.statusLine(shown: .spotify, playing: false, title: "S", denied: nil), "Spotify · Paused")
        CT.check("nothing", MusicFollow.statusLine(shown: nil, playing: false, title: nil, denied: nil), "Not playing")
        CT.check("a refusal wins", MusicFollow.statusLine(shown: .spotify, playing: true, title: "S", denied: .spotify), "Spotify: automation not allowed")
        CT.check("second line", [MusicFollow.secondLine(artist: "Sam", app: .spotify), MusicFollow.secondLine(artist: nil, app: .appleMusic), MusicFollow.secondLine(artist: "Sam", app: nil), MusicFollow.secondLine(artist: nil, app: nil)], ["Sam · Spotify", "Apple Music", "Sam", nil])

        CT.section("a refusal shows only for the app it concerns")
```
Replace with:
```swift
        CT.section("a refusal shows only for the app it concerns")
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.section("the view: words and the marker only")
        let viewNeedles = [
            "MusicCardView()\n                .accessibilityIdentifier(MusicController.marker)",
            "MusicFollow.statusLine(",
            "MusicFollow.secondLine(artist: controller.artist, app: controller.shownApp)",
            "Text(controller.deniedLabel)",
            "Text(\"Allow NotchMeow to control \\(controller.deniedLabel)\")",
            "Button(\"Open \\(MusicController.shared.openLabel)\")",
        ]
        CT.check("the card and the status line read the rules", viewNeedles.filter { !v.contains($0) }, [])
        CT.checkTrue("the old Apple Music words are gone from the view", !v.contains("Text(\"Apple Music\")") && !v.contains("\"Automation not allowed\""))
```
Replace with:
```swift
        CT.section("the view: the card's three faces, fed from the controller, and the marker")
        let views = source("MusicCardViews.swift")
        CT.checkTrue("MusicCardViews.swift is GitHub-only", views.hasPrefix("#if !APPSTORE") && views.hasSuffix("#endif\n"))
        let viewNeedles = [
            "MusicCardView()\n                .accessibilityIdentifier(MusicController.marker)",
            "MusicCardContent(model: model(onScreen: onScreen), actions: actions)",
            ".onChange(of: onScreen) { _, now in MusicController.shared.cardShown(now) }",
            ".onDisappear { MusicController.shared.cardShown(false) }",
            "MusicCardRules.face(denied: controller.deniedApp, shown: controller.shownApp, lastShown: controller.lastShown)",
            "return task.id == \"integration_music\"",
        ]
        CT.check("the island feeds the card from the controller", viewNeedles.filter { !v.contains($0) }, [])
        let faceNeedles = [
            "Text(\"Allow NotchMeow to control \\(app.label)\")", "Button(\"Open Settings…\", action: actions.openSettings)", "Text(\"Not playing\")",
            "Button(\"Open \\(app.label)\", action: actions.open)", "MusicArtworkView(cover: model.cover, accent: accent)", "Color(hex: app.accentHex)",
            "TimelineView(.animation(minimumInterval: 0.5, paused: !model.playing || !model.onScreen || model.clock == nil))",
            "ViewThatFits(in: .horizontal)",
        ]
        CT.check("the card's faces, its clock and its narrow row", faceNeedles.filter { !views.contains($0) }, [])
        CT.checkTrue("the old words are gone", !v.contains("MusicFollow.statusLine(") && !v.contains("MusicFollow.secondLine(") && !v.contains("openLabel") && !v.contains("deniedLabel")
                     && !c.contains("openLabel") && !c.contains("deniedLabel") && !r.contains("func statusLine(") && !r.contains("func secondLine(")
                     && !v.contains("Text(\"Apple Music\")") && !v.contains("\"Automation not allowed\""))
        CT.checkTrue("the pill is as it was", v.contains("MusicControlButton(icon: isPlaying ? \"pause.fill\" : \"play.fill\", color: task.color) {")
                     && v.contains("private var showControls: Bool { isHovered && MusicController.shared.trackTitle != nil }"))
        let viewBanned = ["appendAppLog", "print(", "NSLog", "Logger(", "os_log", "Timer", "asyncAfter", "DispatchSource", "Task.sleep", "UserDefaults", "URLSession"]
        CT.check("the card's views log, store and fetch nothing, and keep no time of their own", viewBanned.filter { views.contains($0) }, [])
```

- [ ] Wiring and `MusicFollowTests` edits first: `bash scripts/test-music-wiring.sh` fails (no `MusicCardViews.swift`, old words still there).
- [ ] Create the views file and make the code edits. `bash scripts/test-music-wiring.sh`, `test-music-follow.sh`, `test-music-card.sh`, `test-music-artwork.sh`, `test-fake-music-events.sh` pass; `grep -n "MusicFollow.statusLine\|MusicFollow.secondLine\|openLabel\|deniedLabel" NotchBuddy/Sources/App/*.swift` prints nothing.
- [ ] `git diff --stat main -- NotchBuddy/Sources/App/IslandViewContent.swift` touches only the five music places above (about 30 lines removed in the generic card, the `MusicCardView` block replaced). `git diff main -- NotchBuddy/Sources/App/IslandViewContent.swift | grep '^[-+]' | grep -n 'QuestionView\|Reply in terminal'` prints nothing.
- [ ] From the worktree's root: `xcodebuild -project NotchBuddy/NotchBuddy.xcodeproj -scheme NotchBuddy -configuration Debug -derivedDataPath NotchBuddy/build-debug build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO` succeeds, and `bash scripts/check-app-binary.sh NotchBuddy/build-debug/Build/Products/Debug/NotchMeow.app debug` passes.
- [ ] Commit: `feat(music): option C, the music card for Apple Music and Spotify`.

## Task 5: The pictures (`nm-implementer-light`, Haiku 5.5, medium)

Today's `scripts/render-music.swift` calls `music.noteDenied(.spotify)` without the `generation:` argument the controller has required since 1.0.0, so it does not compile on `main`. This task replaces it: the card's faces are drawn from plain values, and only the pill's row goes through the controller.

**Replace `scripts/render-music.swift` with (complete):**
```swift
import AppKit
import SwiftUI

// Draws the music card's checkpoint rows (option C) and the music pill into one PNG without launching NotchMeow or any music app, on black, top to bottom:
//   1. Spotify playing "Lantern Light" by "Juniper Vale" on "Northbound", 1:12 of 3:43, shuffle on, repeat off, volume 62, with a cover (a gradient drawn here);
//   2. Apple Music paused "Blue Hour" by "Marisol Reyes" on "Tidewater", 0:41 of 4:05, shuffle off, repeat one, volume 40, no cover (the note);
//   3. Spotify playing before its first read: no duration and no volume yet, so the seek bar and the volume are off;
//   4. row 1 in the card shifted 34 pt for cat 2: the volume steps aside;
//   5. idle after Spotify: "Not playing", "Open Spotify";
//   6. idle with nothing seen yet: Apple Music;
//   7. Spotify's Automation refused;
//   8. the pill (134 pt) while Spotify plays, not hovered (unchanged by option C).
// Rows 1 to 7 are MusicCardContent drawn from plain values in a 322 × 98 card, with the cat's slot dashed and the ↗ button's spot; row 8 comes through MusicController.receive.
// Nothing is sent to Music or Spotify, and nothing is fetched.
//   bash scripts/render-music.sh --out music.png [--scale 2]
// Run it through the .sh: it compiles the whole app but NotchBuddyApp.swift.

@main
struct RenderMusic {
    @MainActor static func main() {
        var out = "music.png", scale = 2.0
        var it = CommandLine.arguments.dropFirst().makeIterator()
        while let k = it.next() {
            switch k {
            case "--out": out = it.next() ?? out
            case "--scale": scale = Double(it.next() ?? "") ?? scale
            default: FileHandle.standardError.write(Data("unknown argument \(k)\n".utf8)); exit(2)
            }
        }
        _ = NSApplication.shared
        let now = Date()
        let lantern = MusicCardModel(
            face: .track(.spotify), title: "Lantern Light", subtitle: MusicCardRules.subtitle(artist: "Juniper Vale", album: "Northbound", app: .spotify),
            playing: true, clock: MusicClock(anchor: 72, at: now, playing: true, duration: 223), shuffle: true, repeatMode: .off, volume: 62, cover: sampleCover())
        let blueHour = MusicCardModel(
            face: .track(.appleMusic), title: "Blue Hour", subtitle: MusicCardRules.subtitle(artist: "Marisol Reyes", album: "Tidewater", app: .appleMusic),
            playing: false, clock: MusicClock(anchor: 41, at: now, playing: false, duration: 245), shuffle: false, repeatMode: .one, volume: 40)
        let firstRead = MusicCardModel(
            face: .track(.spotify), title: "Lantern Light", subtitle: MusicCardRules.subtitle(artist: "Juniper Vale", album: nil, app: .spotify),
            playing: true, clock: MusicClock(anchor: 0, at: now, playing: true, duration: nil))

        var rows: [NSBitmapImageRep] = []
        rows.append(draw(card(lantern), scale: scale))
        rows.append(draw(card(blueHour), scale: scale))
        rows.append(draw(card(firstRead), scale: scale))
        rows.append(draw(card(lantern, shift: 34), scale: scale))
        rows.append(draw(card(MusicCardModel(face: .idle(.spotify))), scale: scale))
        rows.append(draw(card(MusicCardModel(face: .idle(.appleMusic))), scale: scale))
        rows.append(draw(card(MusicCardModel(face: .denied(.spotify))), scale: scale))

        // 8. The pill while Spotify plays: its state comes through the controller, as a notification's would
        let state = AppState.shared
        guard let def = PillCatalog.definition(for: "integration_music") else {
            FileHandle.standardError.write(Data("the music pill is not in the catalog\n".utf8)); exit(1)
        }
        state.tasks = [AgentTask(id: def.id, name: def.name, color: def.color, state: .idle, steps: [], source: def.source, isIntegration: true)]
        state.activeIntegrations.insert("integration_music")
        MusicController.shared.receive(.spotify, playerState: "Playing", name: "Lantern Light", artist: "Juniper Vale", album: "Northbound")
        let pillTask = AppState.shared.tasks.first { $0.id == "integration_music" } ?? state.tasks[0]
        rows.append(draw(MusicPill(task: pillTask, cat: "shrimpy", state: state, swapping: .constant(false)) {}.frame(width: 134), scale: scale))

        guard let picture = stack(rows, scale: scale),
              let png = picture.representation(using: .png, properties: [:]) else { exit(1) }
        do { try png.write(to: URL(fileURLWithPath: out)) } catch { FileHandle.standardError.write(Data("cannot write \(out)\n".utf8)); exit(1) }
        print("wrote \(out) (\(rows.count) rows, \(scale)x)")
        // The tool's own AppState and defaults live in the tool's domain: the .sh deletes them.
    }

    /// One card as the island draws it: 322 × 98, the cat's 76 pt slot dashed on the left, the ↗ button's spot top-right, the content shifted for cat 2 when asked.
    @MainActor static func card(_ model: MusicCardModel, shift: CGFloat = 0) -> some View {
        ZStack(alignment: .topLeading) {
            CardBackground(wash: nil)
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .frame(width: 76, height: 76)
                .padding(.leading, 18 + shift)
                .padding(.top, 11)
            MusicCardContent(model: model, actions: MusicCardActions())
                .padding(.leading, shift)
            Circle()
                .fill(Color.white.opacity(0.07))
                .frame(width: 16, height: 16)
                .padding(.top, 8)
                .padding(.trailing, 10)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(width: 322, height: 98)
    }

    /// A made-up cover: a green-to-blue gradient, 72 px.
    static func sampleCover() -> MusicCover? {
        let side = 72
        let space = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let gradient = CGGradient(colorsSpace: space, colors: [CGColor(red: 0.17, green: 0.37, blue: 0.29, alpha: 1),
                                                                     CGColor(red: 0.09, green: 0.23, blue: 0.36, alpha: 1)] as CFArray, locations: [0, 1]) else { return nil }
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: side, y: side), options: [])
        return context.makeImage().map { MusicCover(image: $0) }
    }

    /// One row: the view on black, drawn once its state is set (the run loop lets SwiftUI lay it out first).
    @MainActor static func draw<V: View>(_ view: V, scale: Double) -> NSBitmapImageRep {
        let root = view
            .padding(14)
            .background(Color.black)
            .foregroundColor(Color(hex: "#F5F6F8"))
            .fixedSize()
        let host = NSHostingView(rootView: root)
        let size = host.fittingSize
        host.frame = NSRect(origin: .zero, size: size)
        let win = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        win.appearance = NSAppearance(named: .darkAqua)
        win.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        host.layoutSubtreeIfNeeded()
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int((size.width * scale).rounded()), pixelsHigh: Int((size.height * scale).rounded()), bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep
    }

    /// The rows one under another, on black, the first at the top.
    @MainActor static func stack(_ rows: [NSBitmapImageRep], scale: Double) -> NSBitmapImageRep? {
        let width = rows.map(\.size.width).max() ?? 0
        let height = rows.map(\.size.height).reduce(0, +)
        guard let picture = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int((width * scale).rounded()), pixelsHigh: Int((height * scale).rounded()), bitsPerSample: 8,
                                             samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: picture) else { return nil }
        picture.size = NSSize(width: width, height: height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        // The context counts pixels; the rows and the fill below are in points.
        context.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        NSColor.black.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        var top = height
        for row in rows {
            top -= row.size.height
            row.draw(in: NSRect(x: 0, y: top, width: row.size.width, height: row.size.height))
        }
        NSGraphicsContext.restoreGraphicsState()
        return picture
    }
}
```

**Edit `scripts/render-music.sh`.** Find (exactly once):
```bash
# Draws the music pill's checkpoint rows (MusicCardView and MusicPill in IslandViewContent.swift) into a PNG, without launching NotchMeow or any music app (see scripts/render-music.swift).
```
Replace with:
```bash
# Draws the music card's checkpoint rows (option C: MusicCardContent in MusicCardViews.swift) and the music pill (MusicPill) into a PNG, without launching NotchMeow or any music app (see scripts/render-music.swift).
```

**Edit `scripts/render-music.sh`.** Find (exactly once):
```bash
# home folder of its own through scripts/render-home-guard.sh, which kills it if it ever opens the real ~/.claude, ~/.gemini or ~/.codex. The rows are fed through
# MusicController.receive and noteDenied directly; no script is sent to any app.
```
Replace with:
```bash
# home folder of its own through scripts/render-home-guard.sh, which kills it if it ever opens the real ~/.claude, ~/.gemini or ~/.codex. The cards are drawn from
# plain values and the pill through MusicController.receive: no script is sent to any app, and nothing is fetched.
```

- [ ] `bash scripts/render-music.sh --out /tmp/music-card-c.png` (about seven minutes) writes 8 rows. Look at the picture and check each of these:
  - row 1: the cover, a green dot, "Lantern Light", "Juniper Vale · Northbound · Spotify", "1:12" and "-2:31", shuffle green, repeat grey, the volume bar green, the round white pause button;
  - row 2: the pink note, "-3:24", the repeat.1 symbol in pink;
  - row 3: "0:00", no remaining time, a grey seek bar, the volume bar off;
  - row 4: no volume, the five buttons whole;
  - rows 5 and 6: "Open Spotify" in green, "Open Apple Music" in pink;
  - row 7: the refusal, with "Open Settings…" in green;
  - row 8: the pill as on `main`.

  Nothing may overlap the ↗ spot, and nothing may leave the 98 pt card.
- [ ] Commit: `test(music): render-music draws option C's faces (and compiles again)`. Do not commit the picture; give its path in the report.

## Task 6: The App Store proof and the docs (`nm-implementer-light`, Haiku 5.5, medium)

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
spotify=0; has com.spotify.client && spotify=1
```
Replace with:
```bash
spotify=0; has com.spotify.client && spotify=1
# The music card's cover fetch (option C, GitHub build only): its loader carries this marker (22 bytes, kept alive as the session's description); the App Store build has none of it.
musicart=0; has NM_MUSIC_ARTWORK_FETCH && musicart=1
```

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
        echo "✓ No cat panel and no Claude Code override in this build; the Claude Code engine is in it, Codex engine in" ;;
```
Replace with:
```bash
        [ "$musicart" = 1 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is missing from this build" >&2; exit 1; }
        echo "✓ No cat panel and no Claude Code override in this build; the Claude Code engine is in it, Codex engine in" ;;
```

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
        echo "✓ No cat panel and no Claude Code engine in this build, no Codex engine" ;;
```
Replace with:
```bash
        [ "$musicart" = 0 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is in the App Store build" >&2; exit 1; }
        echo "✓ No cat panel and no Claude Code engine in this build, no Codex engine" ;;
```

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
        echo "✓ The cat panel, the Claude Code engine and its override are in this Debug build, Codex engine in" ;;
```
Replace with:
```bash
        [ "$musicart" = 1 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is missing from this build" >&2; exit 1; }
        echo "✓ The cat panel, the Claude Code engine and its override are in this Debug build, Codex engine in" ;;
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("the App Store build requires neither", binary.contains("[ \"$music\" = 0 ] && [ \"$spotify\" = 0 ]"))
```
Replace with:
```swift
        CT.checkTrue("the App Store build requires neither", binary.contains("[ \"$music\" = 0 ] && [ \"$spotify\" = 0 ]"))
        CT.checkTrue("it looks for the cover fetch's marker", binary.contains("has NM_MUSIC_ARTWORK_FETCH && musicart=1"))
        CT.check("release and debug require it", count("[ \"$musicart\" = 1 ] ||", in: binary), 2)
        CT.checkTrue("the App Store build must not have it", binary.contains("[ \"$musicart\" = 0 ] ||"))
        CT.checkTrue("the marker is kept alive in the loader", source("MusicArtworkLoader.swift").contains("session.sessionDescription = Self.marker"))
```

**Edit `CLAUDE.md`** (the `MusicFollow.swift` bullet). Find (exactly once):
```text
Track names stay in memory only. Windows and Linux have no music source (`State.musicPlaying` is the seam).
```
Replace with:
```text
Track names and covers stay in memory only. The open island's card is option C (`docs/superpowers/plans/2026-11-05-music-card-c.md`): the cover, the time with a seek bar, shuffle, repeat and the app's volume for whichever app is shown, in that app's colour (Spotify #1DB954, Apple Music #FA2D48); its pure rules and scripts are `MusicCard.swift` (`scripts/test-music-card.sh`), its views `MusicCardViews.swift` (plain values; `render-music.sh` draws every face), and the controller reads the shown app only while the card is on screen (when it appears, on a new track, after a shuffle or repeat click), never on a timer. Music's one network exception (owner's rule, 2026-11-05): `MusicArtworkLoader.swift` fetches a Spotify cover over https from Spotify's image servers (`*.scdn.co`, `*.spotifycdn.com`), only from the address Spotify's own AppleScript gives, through an ephemeral session with no cookies, credentials or cache, no redirect, at most 2 MiB in 10 s, kept as a 108 px thumbnail in a 12-cover memory cache (`scripts/test-music-artwork.sh`; `check-app-binary.sh` proves the App Store build has none of it); Apple Music's cover comes from the app, with no network. Windows and Linux have no music source (`State.musicPlaying` is the seam).
```

**Edit `CLAUDE.md`** (Rules). Find (exactly once):
```text
- No telemetry. Network calls only to services the user configured.
```
Replace with:
```text
- No telemetry. Network calls only to services the user configured, with one exception: the music card's Spotify covers (the `MusicFollow.swift` bullet above).
```

**Edit `docs/superpowers/specs/2026-10-22-spotify-design.md`** (Privacy). Find (exactly once):
```text
no UserDefaults, no file, no network. The only stored values are the two grant flags (booleans). A distributed notification can be posted by any process, so a fake one can change what the pill shows, nothing more: it never triggers a script.
```
Replace with:
```text
no UserDefaults, no file, no network (option C, 2026-11-05: the open island's card fetches a Spotify cover from Spotify's image servers, by the address Spotify's own script gives, and keeps covers in memory only). The only stored values are the two grant flags (booleans). A distributed notification can be posted by any process, so a fake one can change what the pill shows, nothing more: it never triggers a control, and only while the open island's card is on screen can a new track in one cause one read of that app, if it runs and Automation is already granted (option C).
```

- [ ] `bash scripts/test-music-wiring.sh` passes.
- [ ] From the worktree's root, build as CI does: `xcodebuild -project NotchBuddy/NotchBuddy.xcodeproj -scheme NotchBuddy -configuration Release -derivedDataPath NotchBuddy/build build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO`, then `xcodebuild -project NotchBuddy/NotchBuddy.xcodeproj -scheme NotchMeowAppStore -configuration Debug -derivedDataPath NotchBuddy/build-store build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO`. Then, still from the root: `bash scripts/check-app-binary.sh NotchBuddy/build/Build/Products/Release/NotchMeow.app release` and `bash scripts/check-app-binary.sh NotchBuddy/build-store/Build/Products/Debug/NotchMeow.app appstore` pass, and the Debug app of Task 4 passes with `debug`. (Swift keeps string literals of 15 bytes or fewer out of `strings`' sight, so the check uses only the 22-byte marker.)
- [ ] `bash scripts/test-release-tools.sh` passes (it lists `check-app-binary.sh`).
- [ ] Commit: `docs(music): the Spotify cover exception, and the App Store proof`.

## Checkpoint: the owner's real-app check (before Task 7)

The worktree session pings the main session with every task's report and the render's path. The owner runs a Debug build from the worktree (`CODE_SIGNING_ALLOWED=NO`, or the usual signed Debug run) with the Music pill on, and checks each line. `swift scripts/fake-music-events.swift both` may help with the idle and switching cases.

1. **Spotify, playing:** the cover appears within a second or two of the island opening on the overview. The title, "artist · album · Spotify", green accents and the time all run.
2. **Spotify, paused:** the time stops; play/pause shows the play symbol; the cat stops dancing.
3. **Seek in the card** (click and drag): Spotify jumps there. **Seek in Spotify's own window**, then fold and reopen the island: the card shows the new position.
4. **Shuffle and repeat** on Spotify: each click turns the symbol green and Spotify follows. If Spotify ignores a click (a known quirk of some versions), the symbol goes back after the read-back: note the Spotify version.
5. **Volume:** dragging moves Spotify's own volume (not the Mac's); the release lands on the shown value.
6. **Apple Music**, with a library track: the pink accent, the cover from the app, the time, and shuffle and repeat (off, all, one, off) match Music's own buttons; volume moves Music's slider. With a streamed track that is not in the library, the note shows if it has no artwork.
7. **Duration:** on both apps the remaining time is right (a Spotify duration about 1000 times too long or short would mean the milliseconds assumption is wrong).
8. **Both playing:** the latest play shows. Switching apps switches the accent, cover, time, shuffle, repeat and volume to that app's.
9. **Idle:** stop both. The card shows the last app's name, "Not playing" and "Open <app>", which opens that app.
10. **Refused:** remove NotchMeow's Automation for Spotify in System Settings, then click play: the refusal face shows in Spotify's green, and "Open Settings…" opens Automation.
11. **Two cats mode:** the volume steps aside, and the transport fits.
12. **CPU:** with the island folded, Activity Monitor shows NotchMeow idle while music plays. With the island open on another view (chat), no time runs.
13. **Network:** while Spotify plays, Little Snitch or `nettop -p NotchMeow` shows connections only to `i.scdn.co` (or another `*.scdn.co` / `*.spotifycdn.com` host), and none while Apple Music plays.

## Task 7: Whole-branch review

- [ ] `nm-reviewer-deep` (Sonnet 5.5, high) on `git diff main...HEAD`, with `ponytail:ponytail-review`, `code-review-and-quality`, and `security-review` (the new network call, AppleScript built from values, decoding bytes from another app). Points to check:
  - the allowlist and its tests;
  - redirects refused;
  - the byte caps;
  - forged notifications (only numbers, cleaned, and only a read);
  - no script carries notification text;
  - no timer;
  - the App Store proof.
- [ ] `pr-review-toolkit:silent-failure-hunter` beside it: a cover or a read that fails is silent by design (the note or the last value stays); it must never hide a refusal.
- [ ] `antislop-code` on the diff.
- [ ] Report to the main session: commits, every test's pass/fail line as printed, the render's path, the Checkpoint's results, anything not run. The owner decides the merge; nothing is pushed.

## Done means

- The open island's music card is option C for Spotify and Apple Music: the cover, the title, "artist · album · app", the time and seek, shuffle, previous, play/pause, next, repeat, the volume, the idle face and the refusal face, in the shown app's colour. The pill and every other view look as on `main`.
- `test-music-card.sh`, `test-music-artwork.sh`, `test-music-follow.sh`, `test-music-wiring.sh` and `test-fake-music-events.sh` pass, locally and in CI.
- `check-app-binary.sh` proves the App Store build has no music controller, no Spotify bundle ID and no cover fetch.
- `render-music.sh` compiles again and draws the eight rows.
- The only new network traffic is a Spotify cover from `*.scdn.co` or `*.spotifycdn.com`, fetched while the card is on screen; nothing is logged or stored.
- `CLAUDE.md` and the Spotify spec say so.

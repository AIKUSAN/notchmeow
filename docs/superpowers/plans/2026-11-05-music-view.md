# Music view (option D): Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the owner's "option D" (2026-11-05, sample `MusicView.dc.html`) to the Mac's open island:
- a note icon in the island's top bar, right after the folder, shown while Spotify or Apple Music runs, with a dot in the playing app's colour (Spotify #1DB954, Apple Music #FA2D48) and the app's tint while selected;
- a new island view, **Music**, with one card of its own across the island. The cat stays in its slot on the left and dances while music plays. The card shows option C's faces at larger sizes: a 56 pt cover, a 14 pt title, "artist · album", the app on its own line, the seek bar, the five transport buttons with a 28 pt play button, an 84 pt volume and a faint glow. It also has a "Nothing playing" face with Open Spotify and Open Apple Music, and the refusal face;
- the music pill (`integration_music`, frozen) is no longer needed: the controller follows both apps whether or not the pill shows, and Settings → Services → Music's switch becomes "Also show music as a pill" (off by default, as the pill already was).

**Architecture:**
- **New, GitHub build only (`#if !APPSTORE`):**
  - `MusicViewRules.swift` (pure Foundation): the note's three looks, its colour, when the view goes back to the overview, where a card is on screen, the idle line and the peek on play.
  - `MusicViewCard.swift` (SwiftUI, plain values): the note icon and the view's card.
  - `MusicViewHost.swift` (the app's side): the note button, the `.music` view's host, and the card model and actions that card C's card and the Music view share.
- **Changed:**
  - `MusicCardViews.swift` gets a `MusicCardMetrics` value. `.card` is card C exactly as it ships; `.view` holds the view's sizes.
  - `MusicController.swift` follows without the pill, publishes `runningApps`, counts the places a card is on screen, and peeks on play only for the pill's users.
  - The island gets the `.music` case, its layout row, the dispatcher branch, the header icon, one condition on the tall-view line and the Music view's dance.
  - Settings relabels one switch.
- **Tech stack:** Swift 6 (SwiftUI, AppKit), `swiftc` test programs in the existing style (`tests/CatTestSupport.swift`), Bash.

**Base:** branch `music/card-c`, in its worktree `.claude/worktrees/nervous-hodgkin-a004aa`.
- HEAD is `653afcc7`, on `main` `1a31b925`.
- Card C's Tasks 1 to 6 and its app-name fix are committed there.
- Run this plan's tasks D1 to D7 **after card C's Task 6 and before card C's Task 7**. Card C's Task 7 (the whole-branch review) and its owner checkpoint then cover both plans. The checkpoint items are merged below.
- Every find text below was dry-run against `653afcc7`, with the tasks applied in order to a copy of the tree. In that copy, every listed test script passed except `test-cat-wiring.sh`, which already fails at `653afcc7` (see D4). Both schemes built with `xcodebuild`, both `check-app-binary.sh` modes passed, and `render-music.sh` drew 14 rows. If a find text no longer occurs exactly once, stop and report; do not guess.

**Rules for every task (card C's, unchanged):**
- **Builds.** Everything new is under `#if !APPSTORE`. The pill ID `integration_music` and every identity string stay as they are.
- **No polling and no new timer.** No `Timer`, `asyncAfter`, `DispatchSource` or `Task.sleep` in any music file.
  - Which app runs comes from the controller's existing NSWorkspace launch and terminate observers, plus one read at start.
  - The Music view's clock is card C's `TimelineView`, paused unless the island is open on the Music view and a track plays.
- **Apps.** Never launch an app to ask it something. Every script still goes through `MusicController.send`. Opening an app happens only on a click: Open Spotify, Open Apple Music, or the cover.
- **Network.** The only network call stays card C's Spotify cover fetch.
- **Privacy.** No log line, no new stored key, no telemetry. Track names, covers and URLs stay in memory.
- **Commits.** Before every commit, run `git rev-parse --show-toplevel` (the worktree's folder) and `git branch --show-current` (`music/card-c`). Commit with `git commit -F <file>`, the message ending with the model's `Co-Authored-By` trailer. Never push.
- **Tests** never run Music, Spotify or `osascript`, and never touch the network.
- **The never-restyle rule** is lifted for the note icon and the Music view only (owner, 2026-11-05). Nothing else in the top bar, the overview, the pill or card C's card changes its look.
  - `render-music.sh` rows 1 to 8 must look as they did at `653afcc7`.
  - `MusicCardMetrics.card` holds card C's numbers exactly.

**Models (CLAUDE.md, "Working with AI agents"):**

| Task | Agent | Model, effort | Why |
|---|---|---|---|
| D1, D5, D6, D7 | `nm-implementer-light` | Haiku 5.5, medium | code, tests and docs given in full, one to four files |
| D2, D3, D4 | `nm-implementer` | Haiku 5.5, high | multi-file app code and wiring pins, given in full; on a second failure, `nm-implementer-deep` (Sonnet 5.5, trigger 2) |
| every task | `nm-reviewer` | Haiku 5.5, high | task review |
| card C's Task 7 | `nm-reviewer-deep` plus `security-review` | Sonnet 5.5, high | trigger 4: it now also covers D1 to D7 (see "Card C's Task 7: what it must also cover") |

No task here meets a Sonnet trigger: no platform API or concurrency is designed (the observers, the guarded runner and the `TimelineView` are card C's), and the code is given.

Coding agents load:
- `ponytail:ponytail`;
- `superpowers:test-driven-development`;
- `superpowers:verification-before-completion`;
- `karpathy-guidelines`;
- `incremental-implementation`;
- `doubt-driven-development`.

Reviewers load `ponytail:ponytail-review` and `code-review-and-quality`.

## Owner decisions (2026-11-05, final)

1. A note icon in the top bar, right after the folder. It shows only while Spotify or Apple Music runs, carries the app's dot while a track plays, takes the accent tint when selected, and opens the Music view. The house goes back to the overview.
2. A Music view with one card across the island. It reuses card C's controller, rules, loader and sub-views; the larger sizes are parameters.
3. The music pill is no longer shown by default; "Also show music as a pill" is one Settings switch, default off.
4. The never-restyle rule is lifted for this icon and the Music view only.

## Decisions this plan makes (owner, 2026-11-05: all accepted as recommended)

Added by the main session at the owner's yes: card C's Task 7 also fixes the `scripts/test-cat-wiring.sh` pin that card C broke (32 of 38 cat-slot paddings at 653afcc7), and `test-cat-wiring.sh` joins every gate of D1 to D7 and Task 7.


- **The controller follows both apps in every GitHub build, pill or not.** Today `isPillActive` gates the whole controller, so with the pill off the Music view would be blank.
  - The gate becomes `private let follows = true`. `MusicFollow`'s `pillOn:` arguments receive it, and its signatures and tests do not change.
  - The `$activeIntegrations` sink and `clearState()` go: turning the pill off no longer forgets anything, and turning it on no longer triggers a read, because one already ran at start.
  - The generation counter stays as card C wrote it. Nothing bumps it now (nothing turns following off), so its checks always pass.

  Removing it would rewrite card C's controller. That is a later clean-up and is named as such for Task 7.
- **Cost: nothing new runs.**
  - The distributed-notification observers were always installed; the pill's guard only dropped what they received.
  - At start the controller reads `runningApplications` once. It then sends one read script to each running app whose Automation the user has already granted, as the pill did when it was on.
  - Card reads still happen only while a card is on screen.
- **Which app runs:** `runningApps`, seeded by one `NSWorkspace.shared.runningApplications` read in `init`, then kept by the controller's existing `didLaunchApplicationNotification` and `didTerminateApplicationNotification` observers, which already filter by the two bundle IDs.
  - This fits CLAUDE.md's 0 % rule: no new observer, no timer and no poll.
  - The block runs only when some app launches or quits, and does one dictionary lookup.
- **What stays the pill's** (users without the pill see nothing new outside the open island):
  - the island peeking when music starts (`MusicViewRules.reveals`);
  - the compact notch's dance and the desktop cat's dance;
  - the cat staying awake while music plays (`CatSleep+App.swift`, pinned by `CatSleepTests`).

  Only the Music view's cat dances without the pill.
- **The Settings switch is the music card's existing pill switch, relabelled.**
  - Its stored key is `activeIntegrations`. Control `pills.switches` already homes it on Services → Music in `SettingsMap.swift` and `tests/fixtures/settings/controls.json`.
  - No key is added, so neither file changes and `test-settings-map.sh` passes untouched.
  - `ServiceCardModel` gains `switchLabel` (default "Show on the island"); only Music passes "Also show music as a pill". Its help line stays.
- **The pill default and the existing user** (recommended: keep):
  - A new install has no music pill: `AppState`'s default `activeIntegrations` never had it, and a wiring pin holds that.
  - An existing user who turned the pill on keeps it, so nothing they had disappears. They keep the overview's card, the peek, the compact dance and the keep-awake, and they gain the note.
  - So there is no migration code, and the pins say so.
  - The alternative, "turn it off once", costs a one-time defaults flag. That flag must be allowlisted in `tests/SettingsMapTests.swift`. It also takes the peek and the compact dance away from those users.
- **Card C's card with the pill on** (recommended): it shows card C exactly as built.
  - Two places can then show a card: the overview's (the pill focused) and the Music view's.
  - The controller holds a set of places (`MusicViewRules.places`), not one flag, so one place leaving never takes the other off screen.
  - `cardShown(_:place:)` defaults to `.overview`, so card C's call sites do not change.
- **The App Store build.** Swift has no `#if` inside a dictionary literal, so `case music` and its `viewLayouts` row exist in every build. `botPosition` and `islandSize` force-unwrap that dictionary.
  - The dispatcher's `.music` branch draws `EmptyView()` in the App Store build.
  - The header's note button is under `#if !APPSTORE`, so the App Store build has no way into the view.
  - `MusicViewHost` carries `NM_MUSIC_VIEW_IN_TOP_BAR` (24 bytes). `check-app-binary.sh` requires it in Release and Debug and forbids it in the App Store build.
- **Layout.** `.music` is 192 pt tall. The header ends at 42 and the island's padding takes 10 at the bottom, so the card is 620 × 140.
  - The cat keeps the overview's place and size (x 68, 58 pt) and is centred on the card (`botY: 112`).
  - The card's rows start 108 pt in, as card C's do.
  - In Two cats mode, cat 2 is drawn only beside the overview's cat (`CatIslandLayout.secondBesideBig(…, overview:)`). The Music view therefore has its full width, and the volume always fits.
- **The view's own words.** The idle face says "Nothing playing", then "Last played in <app>" while a last app is known (memory only; no line after a fresh launch), then both Open buttons in the sample's order (Spotify, Apple Music). The refusal face is card C's at the view's sizes.
- **Both apps quit while the Music view is open:** the view goes back to the overview, as the sample does (`MusicViewRules.leavesMusicView`).

## File map

| File | Task | What |
|---|---|---|
| `NotchBuddy/Sources/App/MusicViewRules.swift` (new) | D1 | the pure rules |
| `tests/MusicViewTests.swift`, `scripts/test-music-view.sh` (new) | D1 | their tests |
| `.github/workflows/build.yml` | D1 | one test step |
| `NotchBuddy/Sources/App/MusicController.swift` | D2 | follows without the pill, `runningApps`, the card's places, the peek's gate, `open(_:)` |
| `NotchBuddy/Sources/App/MusicCardViews.swift` | D3 | `MusicCardMetrics`, `idleLine`, `openApp` (whole file given) |
| `NotchBuddy/Sources/App/MusicViewCard.swift` (new) | D3 | `MusicNoteIcon`, `MusicViewContent`, `MusicViewIdle`, `MusicOpenButtonStyle` |
| `NotchBuddy/Sources/App/MusicViewHost.swift` (new) | D4 | the shared card model and actions, `MusicNoteButton`, `MusicViewHost` |
| `NotchBuddy/Sources/App/IslandTypes.swift` | D4 | `case music` and its layout row |
| `NotchBuddy/Sources/App/IslandViewContent.swift` | D4 | the `.music` branch; `MusicCardView` uses the shared model |
| `NotchBuddy/Sources/App/IslandRootView.swift` | D4 | the note after the folder; `.music` is tall while active |
| `NotchBuddy/Sources/App/BotCanvasView.swift` | D4 | the Music view's cat dances |
| `NotchBuddy/Sources/App/SettingsServicesPage.swift`, `SettingsSections.swift`, `scripts/render-settings.swift` | D5 | the switch's words |
| `scripts/render-music.swift`, `scripts/render-music.sh` | D6 | rows 9 to 14 |
| `scripts/check-app-binary.sh`, `CLAUDE.md`, `docs/superpowers/specs/2026-10-22-spotify-design.md` | D7 | the App Store proof and the docs |
| `tests/MusicWiringTests.swift` | D2 to D7 | the pins |

Run `xcodegen` in `NotchBuddy/` in each task that adds a file under `Sources/` (D1, D3, D4), and commit the regenerated `NotchBuddy/NotchBuddy.xcodeproj/project.pbxproj` with that task, as card C did. Change nothing in `project.yml`. (`scripts/test-release-tools.sh` regenerates the project in a copy and fails if the committed one is stale.)

---

## Task D1: The Music view's rules (`nm-implementer-light`, Haiku 5.5, medium)

**Files:**
- create `NotchBuddy/Sources/App/MusicViewRules.swift`, `tests/MusicViewTests.swift`, `scripts/test-music-view.sh`;
- modify `.github/workflows/build.yml`.

- [ ] Write the test and the script first; `bash scripts/test-music-view.sh` fails (no `MusicViewRules.swift`).

**Create `tests/MusicViewTests.swift`:**
```swift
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

        CT.finish()
    }
}
```

**Create `scripts/test-music-view.sh`:**
```bash
#!/usr/bin/env bash
# The Music view's rules (MusicViewRules.swift, option D): the note's looks, its colour, leaving the view, the card's places, the idle line and the peek on play.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-music-view.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/MusicFollow.swift NotchBuddy/Sources/App/MusicViewRules.swift \
    tests/CatTestSupport.swift tests/MusicViewTests.swift \
    -o "$TEST_DIR/music-view-tests"
"$TEST_DIR/music-view-tests"
```
Then `chmod +x scripts/test-music-view.sh`.

**Create `NotchBuddy/Sources/App/MusicViewRules.swift`:**
```swift
#if !APPSTORE
import Foundation

// The Music view's rules (option D, the owner's choice of 2026-11-05, sample MusicView.dc.html): the note in the island's top bar, when the view goes back to the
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
    /// The note shows while Spotify or Apple Music runs; an app that announces a play counts as running even before its launch is seen.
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
}
#endif
```

**Edit `.github/workflows/build.yml`.** Find (exactly once):
```yaml
        run: bash scripts/test-music-artwork.sh

```
Replace with:
```yaml
        run: bash scripts/test-music-artwork.sh

      - name: Music view rules (MusicViewRules, option D)
        run: bash scripts/test-music-view.sh

```

- [ ] `bash scripts/test-music-view.sh` passes. `bash scripts/test-music-follow.sh` and `bash scripts/test-music-card.sh` still pass.
- [ ] `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds.
- [ ] Commit: `feat(music): the Music view's rules (option D)`, with the regenerated `project.pbxproj`.

---

## Task D2: The controller follows without the pill (`nm-implementer`, Haiku 5.5, high)

**Files:** modify `NotchBuddy/Sources/App/MusicController.swift`, `tests/MusicWiringTests.swift`.

- [ ] Make the `tests/MusicWiringTests.swift` edits first: `bash scripts/test-music-wiring.sh` fails on the new needles.

**Edit `tests/MusicWiringTests.swift`.** Replace every occurrence (exactly 4) of:
```swift
pillOn: isPillActive
```
with:
```swift
pillOn: follows
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("a refusal is recorded only if its generation is current and the pill is on", c.contains(
```
Replace with:
```swift
        CT.checkTrue("a refusal is recorded only if its generation is current (option D: followed with or without the pill)", c.contains(
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("the pill going off keeps both refusals (macOS's answer survives the toggle) and forgets the cards and covers", c.contains("private func clearState() {\n        follow.clear()\n        cards = [:]\n        covers.clear()\n        publish()"))
```
Replace with:
```swift
        CT.checkTrue("the pill going off forgets nothing (option D): no sink on the integrations, no clearState", !c.contains("$activeIntegrations") && !c.contains("func clearState("))
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.section("in-flight reads: a generation, bumped on every integrations emission, checked before a result is applied; a quit drops only its own app's late read")
        CT.checkTrue("the generation is a counter on the controller", c.contains("private var generation = 0"))
        CT.check("the generation is bumped by the integrations sink only", count("self.generation += 1", in: c), 1)
```
Replace with:
```swift
        CT.section("in-flight reads: a generation (no longer bumped since option D: nothing turns following off), checked before a result is applied; a quit drops only its own app's late read")
        CT.checkTrue("the generation is a counter on the controller", c.contains("private var generation = 0"))
        CT.check("nothing bumps the generation now", count("generation += 1", in: c), 0)
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("an allowed recheck re-reads the app when the pill is on", c.contains("noteGranted(app)\n        if isPillActive { fetch(app) }"))
```
Replace with:
```swift
        CT.checkTrue("an allowed recheck re-reads the app", c.contains("noteGranted(app)\n        fetch(app)"))
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
            "guard cardOnScreen, isPillActive, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }",
```
Replace with:
```swift
            "guard cardOnScreen, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }",
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
            "if onScreen, !was, let app = follow.shown { readCard(app) }",
```
Replace with:
```swift
            "if cardOnScreen, !was, let app = follow.shown { readCard(app) }",
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.check("the generation is still bumped by the integrations sink only", count("generation += 1", in: c), 1)
```
Replace with:
```swift
        CT.check("and no sink reads or forgets on the pill's toggle", count("$activeIntegrations", in: c), 0)
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.section("the cover's fetch (option C): Spotify's image servers only, nothing kept, nothing followed")
```
Replace with:
```swift
        CT.section("option D: the controller follows both apps with or without the pill, knows which runs, counts the card's places and peeks only for the pill")
        let followNeedles = [
            "private let follows = true",
            "runningApps = Set(MusicApp.allCases.filter { isRunning($0) })",
            "self.runningApps.insert(app)", "self.runningApps.remove(app)",
            "if MusicViewRules.reveals(pillShown: isPillShown, wasPlaying: wasPlaying, playing: playing) {",
            "func cardShown(_ onScreen: Bool, place: MusicCardPlace = .overview) {",
            "cardPlaces = MusicViewRules.places(cardPlaces, place, onScreen: onScreen)",
            "open(MusicFollow.openApp(shown: shownApp, lastShown: lastShown))",
            "func open(_ app: MusicApp) {",
        ]
        CT.check("the controller has every option D needle", followNeedles.filter { !c.contains($0) }, [])
        CT.check("isPillActive is gone", count("isPillActive", in: c), 0)
        CT.check("the pill is read in one place, isPillShown (syncTaskName finds its task by id)", count("activeIntegrations.contains(", in: c), 1)

        CT.section("the cover's fetch (option C): Spotify's image servers only, nothing kept, nothing followed")
```

Now the controller.

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    @Published private(set) var cover: MusicCover?

    private var follow = MusicFollow()
```
Replace with:
```swift
    @Published private(set) var cover: MusicCover?
    /// Which of the two apps runs (option D: the note in the island's top bar shows while one does). One read at start, then the launch and terminate observers.
    @Published private(set) var runningApps: Set<MusicApp> = []

    private var follow = MusicFollow()
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    private var cardOnScreen = false
```
Replace with:
```swift
    private var cardOnScreen = false
    /// The places a music card is on screen (MusicViewRules.places): card C's on the overview, the Music view's.
    private var cardPlaces: Set<MusicCardPlace> = []
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    private var isPillActive: Bool {
        AppState.shared.activeIntegrations.contains("integration_music")
    }
```
Replace with:
```swift
    /// Option D: the GitHub build follows both apps whether or not the pill shows, so nothing turns following off. The rules' `pillOn` (MusicFollow) is this,
    /// always true; the generation stays as card C wrote it and nothing bumps it.
    private let follows = true

    /// The music pill is shown (Settings → Services → Music, "Also show music as a pill"). It decides only the pill, its card on the overview and the peek on play.
    private var isPillShown: Bool {
        AppState.shared.activeIntegrations.contains("integration_music")
    }
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
        // An app launches: read its state only if the pill is on and macOS has granted Automation for it
```
Replace with:
```swift
        // An app launches: the note shows; its state is read only if macOS has already granted Automation for it
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
                guard self.isPillActive, UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
                self.fetch(app)
```
Replace with:
```swift
                self.runningApps.insert(app)
                guard UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
                self.fetch(app)
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
                self.follow.remove(app)
                self.cards[app] = nil
```
Replace with:
```swift
                self.follow.remove(app)
                self.cards[app] = nil
                self.runningApps.remove(app)
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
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
```
Replace with:
```swift
        // One read at start (option D: followed whether or not the pill shows): which app runs, and the state of each running app already granted.
        // From here the launch and terminate observers above keep runningApps; nothing polls.
        runningApps = Set(MusicApp.allCases.filter { isRunning($0) })
        for app in MusicApp.allCases where runningApps.contains(app) && UserDefaults.standard.bool(forKey: app.grantedKey) {
            fetch(app)
        }
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    /// What an app's notification says. Ignored while the pill is off, and for an unknown player state.
    func receive(_ app: MusicApp, playerState: String?, name: String?, artist: String?, album: String?, position: Double? = nil, durationMs: Double? = nil) {
        guard isPillActive, let playback = MusicPlayback.fromNotification(playerState) else { return }
```
Replace with:
```swift
    /// What an app's notification says. Ignored for an unknown player state.
    func receive(_ app: MusicApp, playerState: String?, name: String?, artist: String?, album: String?, position: Double? = nil, durationMs: Double? = nil) {
        guard let playback = MusicPlayback.fromNotification(playerState) else { return }
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    /// macOS refused a script to this app (-1743). A refusal from an older generation, or while the pill is off, changes nothing.
```
Replace with:
```swift
    /// macOS refused a script to this app (-1743). A refusal from an older generation changes nothing.
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Replace every occurrence (exactly 6) of:
```swift
pillOn: isPillActive
```
with:
```swift
pillOn: follows
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
        noteGranted(app)
        if isPillActive { fetch(app) }
```
Replace with:
```swift
        noteGranted(app)
        fetch(app)
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
        guard cardOnScreen, isPillActive, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
```
Replace with:
```swift
        guard cardOnScreen, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    private func clearState() {
        follow.clear()
        cards = [:]
        covers.clear()
        publish()
    }

```
Replace with nothing (delete these lines; nothing calls `clearState` once the sink is gone).

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
        // Reveal only on the change from nothing playing to something playing, not when playback moves between the apps
        if playing && !wasPlaying {
```
Replace with:
```swift
        // Reveal only on the change from nothing playing to something playing, not when playback moves between the apps, and only for the pill's users
        // (option D: without the pill, music never makes the island peek)
        if MusicViewRules.reveals(pillShown: isPillShown, wasPlaying: wasPlaying, playing: playing) {
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    /// The card is on screen (the island open on the overview with the music pill's card) or not. Coming on screen it reads the shown app once:
    /// Spotify does not announce a seek made in its own window, and neither app announces shuffle, repeat or volume. Its clock runs from that read.
    func cardShown(_ onScreen: Bool) {
        let was = cardOnScreen
        cardOnScreen = onScreen
        if onScreen, !was, let app = follow.shown { readCard(app) }
    }
```
Replace with:
```swift
    /// A music card is on screen at this place (card C's on the overview with the music pill's card, or the Music view's) or not. The first place to come on
    /// screen reads the shown app once: Spotify does not announce a seek made in its own window, and neither app announces shuffle, repeat or volume. Its clock runs from that read.
    func cardShown(_ onScreen: Bool, place: MusicCardPlace = .overview) {
        let was = cardOnScreen
        cardPlaces = MusicViewRules.places(cardPlaces, place, onScreen: onScreen)
        cardOnScreen = !cardPlaces.isEmpty
        if cardOnScreen, !was, let app = follow.shown { readCard(app) }
    }
```

**Edit `NotchBuddy/Sources/App/MusicController.swift`.** Find (exactly once):
```swift
    func openMusic() {
        let app = MusicFollow.openApp(shown: shownApp, lastShown: lastShown)
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == app.bundleId }) {
```
Replace with:
```swift
    func openMusic() {
        open(MusicFollow.openApp(shown: shownApp, lastShown: lastShown))
    }

    /// Opens this app on the user's click (Open Music, the cover, the Music view's Open Spotify and Open Apple Music): activates it if it runs, else opens it by its bundle ID.
    func open(_ app: MusicApp) {
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == app.bundleId }) {
```

- [ ] `grep -c "isPillActive" NotchBuddy/Sources/App/MusicController.swift` prints `0`. `grep -n "clearState\|\$activeIntegrations" NotchBuddy/Sources/App/MusicController.swift` prints nothing. `grep -c "NSWorkspace.shared.open(" NotchBuddy/Sources/App/MusicController.swift` prints `2`.
- [ ] These pass:
  - `bash scripts/test-music-wiring.sh`;
  - `bash scripts/test-music-follow.sh`;
  - `bash scripts/test-music-card.sh`;
  - `bash scripts/test-music-view.sh`;
  - `bash scripts/test-fake-music-events.sh`;
  - `bash scripts/test-cat-sleep.sh` (it pins `CatSleep+App.swift`, which this task does not touch).
- [ ] `cd NotchBuddy && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds.
- [ ] Commit: `feat(music): the controller follows Spotify and Apple Music without the pill (option D)`.

---

## Task D3: The views (`nm-implementer`, Haiku 5.5, high)

**Files:**
- replace `NotchBuddy/Sources/App/MusicCardViews.swift` (whole file given);
- create `NotchBuddy/Sources/App/MusicViewCard.swift`;
- modify `tests/MusicWiringTests.swift`.

`MusicCardMetrics.card` holds card C's numbers exactly, so card C's card draws as before (render rows 1 to 7, Task D6).

- [ ] Wiring edits first: `bash scripts/test-music-wiring.sh` fails.

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
            "Button(\"Open \\(app.label)\", action: actions.open)", "MusicArtworkView(cover: model.cover, accent: accent)", "Color(hex: app.accentHex)",
```
Replace with:
```swift
            "Button(\"Open \\(app.label)\", action: actions.open)", "MusicArtworkView(cover: model.cover, accent: accent, corner: metrics.coverCorner, glyph: metrics.coverGlyph)", "Color(hex: app.accentHex)",
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.section("the catalog: the idle name is Music, the pill is still githubOnly and still the same red")
```
Replace with:
```swift
        CT.section("option D's views: sizes are parameters (card C's are the defaults), the Music view's card and the note take plain values")
        let viewCard = source("MusicViewCard.swift")
        CT.checkTrue("MusicViewCard.swift is GitHub-only", viewCard.hasPrefix("#if !APPSTORE") && viewCard.hasSuffix("#endif\n"))
        let metricNeedles = [
            "var metrics = MusicCardMetrics.card", "static let card = MusicCardMetrics()",
            "static let view = MusicCardMetrics(rowTop: 10, buttonRoom: 0, trailing: 18, cover: 56,",
            "MusicVolumeControl(volume: model.volume, accent: accent, onChange: actions.volume, width: metrics.volumeWidth, iconSize: metrics.volumeIcon)",
            ".frame(width: metrics.play, height: metrics.play)", "if metrics.appLine {",
        ]
        CT.check("card C's card takes its sizes from MusicCardMetrics", metricNeedles.filter { !views.contains($0) }, [])
        let viewCardNeedles = [
            "struct MusicNoteIcon: View", "if look != .hidden {", "Image(systemName: \"music.note\")", ".frame(width: 30, height: 22)", "tint.opacity(0.18)",
            "if case .playing(let app) = look {", "MusicCardContent(model: model, actions: actions, metrics: .view)", "CardBackground(wash: nil)",
            "Text(\"Nothing playing\")", "ForEach([MusicApp.spotify, .appleMusic], id: \\.self)", "Button(\"Open \\(app.label)\") { openApp(app) }",
        ]
        CT.check("the Music view's card and the note", viewCardNeedles.filter { !viewCard.contains($0) }, [])
        CT.check("the Music view's card logs, stores and fetches nothing, and keeps no time of its own", viewBanned.filter { viewCard.contains($0) }, [])

        CT.section("the catalog: the idle name is Music, the pill is still githubOnly and still the same red")
```

**Create `NotchBuddy/Sources/App/MusicCardViews.swift`** (replaces the whole file):
```swift
#if !APPSTORE
import SwiftUI
import AppKit

// The open island's music card, option C (the owner's choice of 2026-11-05): upstream's Spotify card layout, ported by hand, on NotchMeow's one card for Apple Music
// and Spotify, accented in the shown app's colour. The views take plain values (MusicCardModel) and closures (MusicCardActions), so scripts/render-music.swift draws every
// face without the app; MusicCardView (IslandViewContent.swift) feeds them from MusicController.
// The left card is 322 × 98 pt and the cat keeps its 108 pt slot, so the rows have 202 pt (168 pt when the card is shifted for cat 2); the ↗ button sits top-right.
// The Music view (option D, MusicViewCard.swift) draws the same faces at its own sizes (MusicCardMetrics.view): sizes are parameters, never a second card.

struct MusicCardModel {
    var face: MusicCardRules.Face
    var title = ""
    var subtitle = ""
    var playing = false
    /// The island is open on the card's view: the clock runs only then.
    var onScreen = true
    var clock: MusicClock?
    var shuffle: Bool?
    var repeatMode: MusicRepeat?
    var volume: Int?
    var cover: MusicCover?
    /// The Music view's idle line ("Last played in …", MusicViewRules.idleLine); card C's idle face does not show it.
    var idleLine: String?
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
    /// The Music view's Open Spotify and Open Apple Music: that app, on the user's click.
    var openApp: @MainActor (MusicApp) -> Void = { _ in }
}

/// The card's sizes. `.card` is card C's on the overview, exactly as it ships; `.view` is the Music view's (option D, the sample MusicView.dc.html).
struct MusicCardMetrics {
    var rowTop: CGFloat = 4
    /// Room for the overview's ↗ button at the top right of the artwork row.
    var buttonRoom: CGFloat = 24
    var trailing: CGFloat = 12
    var cover: CGFloat = 36
    var coverCorner: CGFloat = 6
    var coverGlyph: CGFloat = 16
    var coverGap: CGFloat = 9
    var lineGap: CGFloat = 2
    var dotGap: CGFloat = 5
    var titleSize: CGFloat = 12
    var subtitleSize: CGFloat = 11
    /// The app's name on its own small line under "artist · album" (the Music view's).
    var appLine = false
    var timeTop: CGFloat = 7
    var timeSize: CGFloat = 9.5
    var barHeight: CGFloat = 10
    var controlsTop: CGFloat = 4
    var buttonGap: CGFloat = 10
    var toggleIcon: CGFloat = 10
    var skipIcon: CGFloat = 11
    var iconBox = CGSize(width: 16, height: 18)
    var play: CGFloat = 20
    var playGlyph: CGFloat = 8.5
    var volumeWidth: CGFloat = 44
    var volumeIcon: CGFloat = 9
    /// The refusal face's top and the size of its lines.
    var faceTop: CGFloat = 6
    var textSize: CGFloat = 11

    /// Card C's card on the overview: 322 × 98.
    static let card = MusicCardMetrics()
    /// The Music view's card: 620 × 140, a 56 pt cover, a 14 pt title, the app on its own line, a 28 pt play button and an 84 pt volume.
    static let view = MusicCardMetrics(rowTop: 10, buttonRoom: 0, trailing: 18, cover: 56, coverCorner: 8, coverGlyph: 20, coverGap: 12, lineGap: 3, dotGap: 6,
                                       titleSize: 14, subtitleSize: 12, appLine: true, timeTop: 12, timeSize: 10, barHeight: 12, controlsTop: 8, buttonGap: 14,
                                       toggleIcon: 12, skipIcon: 13, iconBox: CGSize(width: 20, height: 22), play: 28, playGlyph: 11, volumeWidth: 84, volumeIcon: 11,
                                       faceTop: 30, textSize: 12)
}

struct MusicCardContent: View {
    let model: MusicCardModel
    let actions: MusicCardActions
    var metrics = MusicCardMetrics.card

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

    // MARK: The track: artwork row, time row, controls row (on the overview: 4 + 36 + 7 + 10 + 4 + 18 pt, under the card's 98)

    private func track(_ app: MusicApp) -> some View {
        let accent = Color(hex: app.accentHex)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: metrics.coverGap) {
                Button(action: actions.open) {
                    MusicArtworkView(cover: model.cover, accent: accent, corner: metrics.coverCorner, glyph: metrics.coverGlyph)
                        .frame(width: metrics.cover, height: metrics.cover)
                }
                .buttonStyle(MusicPressStyle())
                .help("Open \(app.label)")
                .accessibilityLabel("Open \(app.label)")

                VStack(alignment: .leading, spacing: metrics.lineGap) {
                    HStack(spacing: metrics.dotGap) {
                        Circle().fill(accent).frame(width: 7, height: 7)
                        Text(model.title)
                            .font(.system(size: metrics.titleSize, weight: .semibold))
                            .foregroundColor(Color(hex: "#F5F6F8"))
                            .lineLimit(1).truncationMode(.tail)
                    }
                    Text(model.subtitle)
                        .font(.system(size: metrics.subtitleSize))
                        .foregroundColor(Color(hex: "#8E939C"))
                        .lineLimit(1).truncationMode(.tail)
                    if metrics.appLine {
                        Text(app.label)
                            .font(.system(size: 10.5))
                            .foregroundColor(Color(hex: "#858A93"))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.trailing, metrics.buttonRoom)   // the overview's ↗ button sits top-right
            .padding(.top, metrics.rowTop)

            // The position runs on its own only while the card is on screen and playing
            TimelineView(.animation(minimumInterval: 0.5, paused: !model.playing || !model.onScreen || model.clock == nil)) { context in
                MusicProgressRow(position: model.clock?.position(at: context.date) ?? 0, duration: model.clock?.duration, accent: accent, onSeek: actions.seek,
                                 fontSize: metrics.timeSize, barHeight: metrics.barHeight)
            }
            .padding(.top, metrics.timeTop)

            controls(app, accent: accent)
                .padding(.top, metrics.controlsTop)
        }
        .padding(.leading, 108)
        .padding(.trailing, metrics.trailing)
    }

    private func controls(_ app: MusicApp, accent: Color) -> some View {
        let mode = model.repeatMode ?? .off
        let shuffleOn = model.shuffle == true
        let buttons = HStack(spacing: metrics.buttonGap) {
            MusicIconButton(icon: "shuffle", size: metrics.toggleIcon, tint: shuffleOn ? accent : Color(hex: "#8E939C"),
                            label: shuffleOn ? "Shuffle on" : "Shuffle off", action: actions.shuffle, box: metrics.iconBox)
            MusicIconButton(icon: "backward.fill", size: metrics.skipIcon, tint: Color(hex: "#C5C8CD"), label: "Previous", action: actions.previous, box: metrics.iconBox)
            Button(action: actions.playPause) {
                ZStack {
                    Circle().fill(Color(hex: "#F5F6F8"))
                    Image(systemName: model.playing ? "pause.fill" : "play.fill")
                        .font(.system(size: metrics.playGlyph, weight: .bold))
                        .foregroundColor(Color(hex: "#0E0F11"))
                        .offset(x: model.playing ? 0 : 1)
                }
                .frame(width: metrics.play, height: metrics.play)
            }
            .buttonStyle(MusicPressStyle())
            .help(model.playing ? "Pause" : "Play")
            .accessibilityLabel(model.playing ? "Pause" : "Play")
            MusicIconButton(icon: "forward.fill", size: metrics.skipIcon, tint: Color(hex: "#C5C8CD"), label: "Next", action: actions.next, box: metrics.iconBox)
            MusicIconButton(icon: mode.symbol, size: metrics.toggleIcon, tint: mode.isOn ? accent : Color(hex: "#8E939C"), label: mode.label, action: actions.cycleRepeat,
                            box: metrics.iconBox)
        }
        // In the card shifted for cat 2 (168 pt) the volume steps aside; the transport keeps its place. The Music view always has room for it.
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                buttons
                Spacer(minLength: 8)
                MusicVolumeControl(volume: model.volume, accent: accent, onChange: actions.volume, width: metrics.volumeWidth, iconSize: metrics.volumeIcon)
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
                    .font(.system(size: metrics.titleSize, weight: .semibold))
                    .foregroundColor(Color(hex: "#F5F6F8"))
                Spacer(minLength: 2)
            }
            .padding(.top, metrics.faceTop)
            Text("Allow NotchMeow to control \(app.label)")
                .font(.system(size: metrics.textSize))
                .foregroundColor(Color(hex: "#8E939C"))
            Button("Open Settings…", action: actions.openSettings)
                .font(.system(size: metrics.textSize, weight: .medium))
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
    var corner: CGFloat = 6
    var glyph: CGFloat = 16

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(Color.white.opacity(0.06))
            if let cover {
                Image(decorative: cover.image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: glyph, weight: .medium))
                    .foregroundColor(accent.opacity(0.7))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: corner))
        .overlay(RoundedRectangle(cornerRadius: corner).stroke(Color.white.opacity(0.08), lineWidth: 1))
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
    var fontSize: CGFloat = 9.5
    var barHeight: CGFloat = 10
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
                .frame(height: barHeight)
                .accessibilityLabel("Seek")
                .accessibilityValue(MusicCardRules.time(shown))
            Text(MusicCardRules.remaining(position: shown, duration: duration))
                .frame(minWidth: 28, alignment: .leading)
        }
        .font(.system(size: fontSize).monospacedDigit())
        .foregroundColor(Color(hex: "#8E939C"))
    }
}

/// The app's own volume (not the Mac's), 44 pt on the overview's card; off until a read has said what it is.
struct MusicVolumeControl: View {
    let volume: Int?
    let accent: Color
    let onChange: @MainActor (Int, Bool) -> Void
    var width: CGFloat = 44
    var iconSize: CGFloat = 9

    var body: some View {
        let v = volume ?? 0
        HStack(spacing: 5) {
            Image(systemName: MusicCardRules.volumeSymbol(v))
                .font(.system(size: iconSize))
                .foregroundColor(Color(hex: "#8E939C"))
                .frame(width: 13, alignment: .trailing)
            MusicSlider(fraction: Double(v) / 100, accent: accent, enabled: volume != nil,
                        onChange: { onChange(MusicCardRules.volume(fraction: $0), false) },
                        onCommit: { onChange(MusicCardRules.volume(fraction: $0), true) })
                .frame(width: width, height: 10)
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
    var box = CGSize(width: 16, height: 18)
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(hovered ? tint.lighter(by: 0.2) : tint)
                .frame(width: box.width, height: box.height)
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

**Create `NotchBuddy/Sources/App/MusicViewCard.swift`:**
```swift
#if !APPSTORE
import SwiftUI

// The Music view (option D, the owner's choice of 2026-11-05, sample MusicView.dc.html): the note in the island's top bar, and the view's one card across the island.
// Plain values only (MusicNoteLook, MusicCardModel, MusicCardActions), so scripts/render-music.swift draws every look without the app; MusicViewHost.swift feeds them.
// The card shows card C's faces at the view's sizes (MusicCardMetrics.view); only the idle face is the view's own (the sample's "Nothing playing" and two Open buttons).

/// The note after the folder: the tabs' 30 × 22 capsule, a 6 pt dot in the playing app's colour, and the app's tint while the Music view is shown. Nothing while neither app runs.
struct MusicNoteIcon: View {
    let look: MusicNoteLook
    let selected: Bool
    let accent: MusicApp
    let action: @MainActor () -> Void
    @State private var hovered = false

    var body: some View {
        if look != .hidden {
            let tint = Color(hex: accent.accentHex)
            Button(action: action) {
                Image(systemName: "music.note")
                    .font(.system(size: 13))
                    .foregroundColor(selected ? tint : (hovered ? Color(hex: "#B0B5BE") : Color(hex: "#8E939C")))
                    .frame(width: 30, height: 22)
                    .background(selected ? tint.opacity(0.18) : (hovered ? Color.white.opacity(0.07) : Color.clear))
                    .clipShape(Capsule())
                    .overlay(alignment: .topTrailing) {
                        if case .playing(let app) = look {
                            Circle()
                                .fill(Color(hex: app.accentHex))
                                .frame(width: 6, height: 6)
                                .offset(x: -5, y: 2)
                        }
                    }
            }
            .buttonStyle(.plain)
            .onHover { hovered = $0 }
            .help("Music")
            .accessibilityLabel("Music")
            .accessibilityValue(playingWords)
        }
    }

    private var playingWords: String {
        if case .playing(let app) = look { return "Playing in \(app.label)" }
        return ""
    }
}

/// The Music view's card: one card across the island (the cat keeps its slot on the left), a faint glow in the app's colour from the top, and the music card's
/// faces at the view's sizes.
struct MusicViewContent: View {
    let model: MusicCardModel
    let actions: MusicCardActions

    var body: some View {
        ZStack(alignment: .topLeading) {
            CardBackground(wash: nil)
            RadialGradient(colors: [Color(hex: accent.accentHex).opacity(0.10), .clear], center: UnitPoint(x: 0.7, y: 0), startRadius: 0, endRadius: 320)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .allowsHitTesting(false)
            if case .idle = model.face {
                MusicViewIdle(line: model.idleLine, openApp: actions.openApp)
            } else {
                MusicCardContent(model: model, actions: actions, metrics: .view)
            }
        }
    }

    private var accent: MusicApp {
        switch model.face {
        case .denied(let app), .track(let app), .idle(let app): return app
        }
    }
}

/// The Music view with nothing playing: "Nothing playing", the last app that played (memory only), and both apps' Open buttons in their colours.
struct MusicViewIdle: View {
    let line: String?
    let openApp: @MainActor (MusicApp) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Nothing playing")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Color(hex: "#F5F6F8"))
            if let line {
                Text(line)
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: "#9399A2"))
            }
            HStack(spacing: 8) {
                ForEach([MusicApp.spotify, .appleMusic], id: \.self) { app in
                    Button("Open \(app.label)") { openApp(app) }
                        .buttonStyle(MusicOpenButtonStyle(tint: Color(hex: app.accentHex)))
                }
            }
            .padding(.top, 4)
        }
        .padding(.leading, 108)
        .padding(.trailing, 18)
        .padding(.top, 30)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The idle face's Open buttons: the app's colour on a thin capsule of it, as the sample draws them.
struct MusicOpenButtonStyle: ButtonStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(tint)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .overlay(Capsule().stroke(tint.opacity(0.33), lineWidth: 1))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}
#endif
```

- [ ] `git diff 653afcc7 -- NotchBuddy/Sources/App/MusicCardViews.swift` shows only:
  - the new header line;
  - `idleLine`, `openApp` and `MusicCardMetrics`;
  - `metrics.…` in place of each literal size;
  - the `appLine` text;
  - the defaulted size parameters of `MusicArtworkView`, `MusicProgressRow`, `MusicVolumeControl` and `MusicIconButton`;
  - two comments.

  Every replaced literal equals its `.card` default.
- [ ] `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds.
- [ ] These pass:
  - `bash scripts/test-music-wiring.sh`;
  - `bash scripts/test-music-card.sh`;
  - `bash scripts/test-music-view.sh`.
- [ ] Commit: `feat(music): the Music view's card and note, card C's sizes as parameters (option D)`, with the regenerated `project.pbxproj`.

---

## Task D4: The island (`nm-implementer`, Haiku 5.5, high)

**Files:**
- create `NotchBuddy/Sources/App/MusicViewHost.swift`;
- modify `IslandTypes.swift`, `IslandViewContent.swift`, `IslandRootView.swift` and `BotCanvasView.swift` (all under `NotchBuddy/Sources/App/`), and `tests/MusicWiringTests.swift`.

The top bar and view switching ship today. Only these lines change:
- the note after the folder;
- one added condition on the tall-view line;
- the new case and its row;
- the Music view's dance, which comes before the pill's guard.

- [ ] Wiring edits first: `bash scripts/test-music-wiring.sh` fails.

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
            "MusicCardContent(model: model(onScreen: onScreen), actions: actions)",
```
Replace with:
```swift
            "MusicCardContent(model: controller.cardModel(playing: appState.musicPlaying, onScreen: onScreen), actions: controller.cardActions)",
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
            "MusicCardRules.face(denied: controller.deniedApp, shown: controller.shownApp, lastShown: controller.lastShown)",
```
Replace with:
```swift
            "case .music:\n            // Option D (GitHub build only): built only while it is the active view, as the shelf's is. The App Store build has no way into it.\n            #if !APPSTORE\n            if state.view == .music { MusicViewHost(state: state) }\n            #else\n            EmptyView()\n            #endif",
```

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.section("the catalog: the idle name is Music, the pill is still githubOnly and still the same red")
```
Replace with:
```swift
        CT.section("option D in the island: the case and its row, the note after the folder, the tall view, the dance, the host, and no migration")
        let host = source("MusicViewHost.swift"), types = source("IslandTypes.swift"), root = source("IslandRootView.swift"), canvas = source("BotCanvasView.swift"), appState = source("AppState.swift")
        CT.checkTrue("MusicViewHost.swift is GitHub-only", host.hasPrefix("#if !APPSTORE") && host.hasSuffix("#endif\n"))
        CT.checkTrue("the case and its layout row (every build: a dictionary literal cannot hold an #if)", types.contains("    case music\n") && types.contains(".music:     ViewLayout(height: 192, botX: 68,  botY: 112, botDiameter: 58, agentMode: .none),"))
        CT.checkTrue("the note comes right after the folder, GitHub build only", root.contains("TabButton(icon: \"folder.fill\", view: .projects, state: state)\n                #if !APPSTORE\n                MusicNoteButton(state: state)\n                #endif\n"))
        CT.checkTrue("the Music view is tall only while active", root.contains("|| tallOverview || (v == .music && active)"))
        let danceStart = canvas.range(of: "guard AppState.shared.musicPlaying else { return false }")?.lowerBound
        let musicDance = canvas.range(of: "if state.mode == .expanded && state.view == .music { return true }")?.lowerBound
        let pillGuard = canvas.range(of: "guard AppState.shared.activeIntegrations.contains(\"integration_music\") else { return false }")?.lowerBound
        CT.checkTrue("the Music view's cat dances before the pill's guard; the compact dance stays the pill's", danceStart != nil && musicDance != nil && pillGuard != nil && danceStart! < musicDance! && musicDance! < pillGuard!)
        let hostNeedles = [
            "static let marker = \"NM_MUSIC_VIEW_IN_TOP_BAR\"", ".accessibilityIdentifier(Self.marker)",
            "let face = MusicCardRules.face(denied: deniedApp, shown: shownApp, lastShown: lastShown)",
            "MusicCardModel(face: face, idleLine: MusicViewRules.idleLine(lastShown: lastShown))",
            "let onScreen = state.mode == .expanded",
            "if MusicViewRules.leavesMusicView(onMusicView: state.view == .music, look: look) { state.view = .overview; return }\n                music.cardShown(onScreen, place: .view)",
            ".onChange(of: onScreen) { _, now in music.cardShown(now, place: .view) }",
            ".onDisappear { music.cardShown(false, place: .view) }",
            "guard MusicViewRules.leavesMusicView(onMusicView: state.view == .music, look: now) else { return }",
            "MusicViewRules.noteLook(running: music.runningApps, shown: music.shownApp, playing: state.musicPlaying)",
            "selected: state.view == .music", "withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { state.view = .music }",
            "openApp: { self.open($0) }",
        ]
        CT.check("the host has every needle", hostNeedles.filter { !host.contains($0) }, [])
        CT.check("the host logs, stores and fetches nothing, and keeps no time of its own", viewBanned.filter { host.contains($0) }, [])
        CT.checkTrue("the pill is still off by default: AppState's default integrations do not hold it", appState.contains("@Published var activeIntegrations: Set<String> = [\"integration_resend\", \"integration_n8n\", \"integration_vercel\", \"integration_github\"] {"))
        CT.checkTrue("and no migration touches it: an existing user's choice is kept", !appState.contains("\"integration_music\""))

        CT.section("the catalog: the idle name is Music, the pill is still githubOnly and still the same red")
```

**Create `NotchBuddy/Sources/App/MusicViewHost.swift`:**
```swift
#if !APPSTORE
import SwiftUI

// The app's side of the Music view (option D): the note in the island's top bar (MusicNoteButton, in IslandHeader) and the `.music` view (MusicViewHost, in
// IslandViewContent), both fed from MusicController and AppState. What they draw takes plain values (MusicViewCard.swift).

extension MusicController {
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
        MusicNoteIcon(look: MusicViewRules.noteLook(running: music.runningApps, shown: music.shownApp, playing: state.musicPlaying),
                      selected: state.view == .music,
                      accent: MusicViewRules.accentApp(shown: music.shownApp, lastShown: music.lastShown)) {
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
        let look = MusicViewRules.noteLook(running: music.runningApps, shown: music.shownApp, playing: state.musicPlaying)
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
```

**Edit `NotchBuddy/Sources/App/IslandTypes.swift`.** Find (exactly once):
```swift
    case projects
}
```
Replace with:
```swift
    case projects
    /// The Music view (option D, GitHub build only): the note in the top bar opens it (`MusicViewHost`). The App Store build declares the case but has no way into it.
    case music
}
```

**Edit `NotchBuddy/Sources/App/IslandTypes.swift`.** Find (exactly once):
```swift
        .projects:  ViewLayout(height: 240, botX: 54,  botY: nil, botDiameter: 46, agentMode: .none),
```
Replace with:
```swift
        .projects:  ViewLayout(height: 240, botX: 54,  botY: nil, botDiameter: 46, agentMode: .none),
        // The Music view (option D): one card across the island, 620 × 140 (192 − 8 − 34 − 10); the cat keeps the overview's place and size, centred on the card
        .music:     ViewLayout(height: 192, botX: 68,  botY: 112, botDiameter: 58, agentMode: .none),
```

**Edit `NotchBuddy/Sources/App/IslandViewContent.swift`.** Find (exactly once):
```swift
            if state.view == .projects { ProjectsScreenHost() }
```
Replace with:
```swift
            if state.view == .projects { ProjectsScreenHost() }
        case .music:
            // Option D (GitHub build only): built only while it is the active view, as the shelf's is. The App Store build has no way into it.
            #if !APPSTORE
            if state.view == .music { MusicViewHost(state: state) }
            #else
            EmptyView()
            #endif
```

**Edit `NotchBuddy/Sources/App/IslandViewContent.swift`.** Find (exactly once):
```swift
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
            subtitle: MusicCardRules.subtitle(artist: controller.artist, album: controller.album),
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
```
Replace with:
```swift
/// The open island's music card (option C): MusicCardContent (MusicCardViews.swift) fed from MusicController (cardModel and cardActions, shared with the Music view,
/// MusicViewHost.swift). It tells the controller when it is on screen (the island open on the overview), which then reads the shown app once; its clock runs only then.
struct MusicCardView: View {
    @ObservedObject private var controller = MusicController.shared
    @ObservedObject private var appState = AppState.shared

    var body: some View {
        let onScreen = appState.view == .overview
        MusicCardContent(model: controller.cardModel(playing: appState.musicPlaying, onScreen: onScreen), actions: controller.cardActions)
            .onAppear { MusicController.shared.cardShown(onScreen) }
            .onChange(of: onScreen) { _, now in MusicController.shared.cardShown(now) }
            .onDisappear { MusicController.shared.cardShown(false) }
    }
}
```

**Edit `NotchBuddy/Sources/App/IslandRootView.swift`.** Find (exactly once):
```swift
                TabButton(icon: "folder.fill", view: .projects, state: state)
```
Replace with:
```swift
                TabButton(icon: "folder.fill", view: .projects, state: state)
                #if !APPSTORE
                MusicNoteButton(state: state)
                #endif
```

**Edit `NotchBuddy/Sources/App/IslandRootView.swift`.** Find (exactly once):
```swift
|| (v == .projects && active) || tallOverview
```
Replace with:
```swift
|| (v == .projects && active) || tallOverview || (v == .music && active)
```
`ProjectsWiringTests` pins the line's text up to `|| tallOverview`; the added condition comes after it, so that pin still holds.

**Edit `NotchBuddy/Sources/App/BotCanvasView.swift`.** Find (exactly once):
```swift
                    guard AppState.shared.musicPlaying else { return false }
                    guard AppState.shared.activeIntegrations.contains("integration_music") else { return false }
                    let allowed: Set<BotState> = [.idle, .working, .thinking, .searching, .finished]
                    guard allowed.contains(shownState) else { return false }
                    if state.mode == .compact { return true }
```
Replace with:
```swift
                    guard AppState.shared.musicPlaying else { return false }
                    let allowed: Set<BotState> = [.idle, .working, .thinking, .searching, .finished]
                    guard allowed.contains(shownState) else { return false }
                    // The Music view (option D): its cat dances with or without the pill. Everywhere else the dance stays the pill's.
                    if state.mode == .expanded && state.view == .music { return true }
                    guard AppState.shared.activeIntegrations.contains("integration_music") else { return false }
                    if state.mode == .compact { return true }
```

- [ ] `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds.
- [ ] These pass:
  - `bash scripts/test-music-wiring.sh`;
  - `bash scripts/test-projects-wiring.sh` (it pins the tall-view line and the folder tab);
  - `bash scripts/test-sidekick-wiring.sh`;
  - `bash scripts/test-shelf-wiring.sh`;
  - `bash scripts/test-u1-wiring.sh`.
- [ ] `bash scripts/test-cat-wiring.sh` fails at `653afcc7` already, for card C's reason: "the shipping 108 is untouched" counts 32 `.padding(.leading, 108)` in `IslandViewContent.swift` where it expects 38, because card C's Task 4 moved the music card's paddings into `MusicCardViews.swift`. That is card C's Task 7 to fix (see below). This task must leave the count at 32 (`grep -c "padding(.leading, 108)" NotchBuddy/Sources/App/IslandViewContent.swift`), and that check must be the script's only failure.
- [ ] `git diff 653afcc7 -- NotchBuddy/Sources/App/IslandRootView.swift NotchBuddy/Sources/App/IslandTypes.swift NotchBuddy/Sources/App/BotCanvasView.swift` shows only the lines named above.
- [ ] Commit: `feat(music): the Music view in the island, opened by the note in the top bar (option D)`, with the regenerated `project.pbxproj`.

---

## Task D5: The Settings switch (`nm-implementer-light`, Haiku 5.5, medium)

**Files:** modify `NotchBuddy/Sources/App/SettingsServicesPage.swift`, `NotchBuddy/Sources/App/SettingsSections.swift`, `scripts/render-settings.swift`, `tests/MusicWiringTests.swift`.

The switch is the Music card's existing pill switch. Its stored key, `activeIntegrations`, already belongs to control `pills.switches`, whose Services home names the Music card. So `SettingsMap.swift` and `tests/fixtures/settings/controls.json` do not change. The literal goes in `SettingsSections.swift`, which the App Store build compiles too; `MusicViewRules` is not used there.

- [ ] Wiring edit first: `bash scripts/test-music-wiring.sh` fails.

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("and the Settings sample says the same", renderSettings.contains(help))
```
Replace with:
```swift
        CT.checkTrue("and the Settings sample says the same", renderSettings.contains(help))
        let switchWords = "switchLabel: \"Also show music as a pill\""
        CT.checkTrue("option D: the Music card's switch is \"Also show music as a pill\", in the app and the sample", settings.contains(switchWords) && renderSettings.contains(switchWords))
        CT.checkTrue("the Services page draws each card's own words; every other card keeps \"Show on the island\"", source("SettingsServicesPage.swift").contains("PillSwitchRow(pill: card.pill, label: card.switchLabel, dot: false, toggle: toggle)")
                     && source("SettingsServicesPage.swift").contains("var switchLabel = \"Show on the island\""))
```

**Edit `NotchBuddy/Sources/App/SettingsServicesPage.swift`.** Find (exactly once):
```swift
    var filter: ServiceFilterModel?
}
```
Replace with:
```swift
    var filter: ServiceFilterModel?
    /// The switch's words: "Show on the island" for every service but Music, whose switch is "Also show music as a pill" (option D: the Music view needs no pill).
    var switchLabel = "Show on the island"
}
```

**Edit `NotchBuddy/Sources/App/SettingsServicesPage.swift`.** Find (exactly once):
```swift
            PillSwitchRow(pill: card.pill, label: "Show on the island", dot: false, toggle: toggle)
```
Replace with:
```swift
            PillSwitchRow(pill: card.pill, label: card.switchLabel, dot: false, toggle: toggle)
```

**Edit `NotchBuddy/Sources/App/SettingsSections.swift`.** Find (exactly once):
```swift
                  help: String? = nil, filter: ServiceFilterModel? = nil) -> ServiceCardModel? {
```
Replace with:
```swift
                  help: String? = nil, filter: ServiceFilterModel? = nil, switchLabel: String = "Show on the island") -> ServiceCardModel? {
```

**Edit `NotchBuddy/Sources/App/SettingsSections.swift`.** Find (exactly once):
```swift
            return ServiceCardModel(id: id, name: name, color: color, chip: chip, pill: pill, fields: fields, help: help, filter: filter)
```
Replace with:
```swift
            return ServiceCardModel(id: id, name: name, color: color, chip: chip, pill: pill, fields: fields, help: help, filter: filter, switchLabel: switchLabel)
```

**Edit `NotchBuddy/Sources/App/SettingsSections.swift`.** Find (exactly once):
```swift
                 help: "Shows what Apple Music or Spotify is playing. Nothing to enter."),
```
Replace with:
```swift
                 help: "Shows what Apple Music or Spotify is playing. Nothing to enter.", switchLabel: "Also show music as a pill"),
```

**Edit `scripts/render-settings.swift`.** Find (exactly once):
```swift
        func card(_ id: String, _ name: String, _ color: String, fields: [ServiceFieldModel], help: String? = nil, filter: ServiceFilterModel? = nil) -> ServiceCardModel {
            ServiceCardModel(id: id, name: name, color: color, chip: chip(fields.map(\.id)), pill: pill(id, name, color),
                             fields: fields, help: help, filter: filter)
        }
```
Replace with:
```swift
        func card(_ id: String, _ name: String, _ color: String, fields: [ServiceFieldModel], help: String? = nil, filter: ServiceFilterModel? = nil,
                  switchLabel: String = "Show on the island") -> ServiceCardModel {
            ServiceCardModel(id: id, name: name, color: color, chip: chip(fields.map(\.id)), pill: pill(id, name, color),
                             fields: fields, help: help, filter: filter, switchLabel: switchLabel)
        }
```

**Edit `scripts/render-settings.swift`.** Find (exactly once):
```swift
        cards.append(card("integration_music", "Music", "#FA2D48", fields: [], help: "Shows what Apple Music or Spotify is playing. Nothing to enter."))
```
Replace with:
```swift
        cards.append(card("integration_music", "Music", "#FA2D48", fields: [], help: "Shows what Apple Music or Spotify is playing. Nothing to enter.", switchLabel: "Also show music as a pill"))
```

- [ ] These pass:
  - `bash scripts/test-music-wiring.sh`;
  - `bash scripts/test-settings-map.sh` (unchanged: no new key);
  - `bash scripts/test-settings-wiring.sh`;
  - `bash scripts/test-settings-rules.sh`;
  - `bash scripts/test-settings-contrast.sh`;
  - `bash scripts/check-settings-render-private.sh`.
- [ ] `bash scripts/render-settings.sh --out /tmp/nm-settings --page services --width 720` draws the Music card with "Also show music as a pill" under the other cards' "Show on the island". `bash scripts/render-settings.sh --out /tmp/nm-settings-store --page services --width 720 --appstore` still compiles and draws no Music card.
- [ ] `cd NotchBuddy && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds.
- [ ] Commit: `feat(settings): the Music card's switch is "Also show music as a pill" (option D)`.

---

## Task D6: The pictures (`nm-implementer-light`, Haiku 5.5, medium)

**Files:** modify `scripts/render-music.swift`, `scripts/render-music.sh`.

**Edit `scripts/render-music.swift`.** Find (exactly once):
```swift
//   8. the pill (134 pt) while Spotify plays, not hovered (unchanged by option C).
```
Replace with:
```swift
//   8. the pill (134 pt) while Spotify plays, not hovered (unchanged by option C);
//   9 to 13. the Music view's card (option D, 620 × 140, MusicViewContent): row 1's track, row 2's track, idle after Spotify ("Last played in Spotify"),
//      idle after a fresh launch (no line), Spotify's Automation refused; the cat's place dashed where the island puts it;
//   14. the note in the top bar beside a folder tab: hidden (dashed place), plain, playing in Spotify, playing in Apple Music, selected while Spotify plays.
```

**Edit `scripts/render-music.swift`.** Find (exactly once):
```swift
        rows.append(draw(MusicPill(task: pillTask, cat: "shrimpy", state: state, swapping: .constant(false)) {}.frame(width: 134), scale: scale))
```
Replace with:
```swift
        rows.append(draw(MusicPill(task: pillTask, cat: "shrimpy", state: state, swapping: .constant(false)) {}.frame(width: 134), scale: scale))

        // 9 to 13. The Music view's card (option D), from plain values; 14. the note's looks.
        rows.append(draw(musicView(lantern), scale: scale))
        rows.append(draw(musicView(blueHour), scale: scale))
        rows.append(draw(musicView(MusicCardModel(face: .idle(.spotify), idleLine: MusicViewRules.idleLine(lastShown: .spotify))), scale: scale))
        rows.append(draw(musicView(MusicCardModel(face: .idle(.appleMusic), idleLine: MusicViewRules.idleLine(lastShown: nil))), scale: scale))
        rows.append(draw(musicView(MusicCardModel(face: .denied(.spotify))), scale: scale))
        rows.append(draw(noteLooks(), scale: scale))
```

**Edit `scripts/render-music.swift`.** Find (exactly once):
```swift
    /// A made-up cover: a green-to-blue gradient, 72 px.
```
Replace with:
```swift
    /// The Music view's card as the island draws it: 620 × 140, the cat's 58 pt place dashed where the island puts it (x 68 of the island, centred on the card).
    @MainActor static func musicView(_ model: MusicCardModel) -> some View {
        ZStack(alignment: .topLeading) {
            MusicViewContent(model: model, actions: MusicCardActions())
            Circle()
                .stroke(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .frame(width: 58, height: 58)
                .padding(.leading, 29)
                .padding(.top, 41)
        }
        .frame(width: 620, height: 140)
    }

    /// The note in the top bar, each beside a folder tab: hidden (both apps closed; its place dashed), plain (an app open), playing in Spotify, playing in Apple Music,
    /// and selected while Spotify plays.
    @MainActor static func noteLooks() -> some View {
        let looks: [(look: MusicNoteLook, selected: Bool, accent: MusicApp)] = [
            (.hidden, false, .appleMusic), (.plain, false, .appleMusic), (.playing(.spotify), false, .spotify),
            (.playing(.appleMusic), false, .appleMusic), (.playing(.spotify), true, .spotify),
        ]
        return HStack(spacing: 28) {
            ForEach(looks.indices, id: \.self) { i in
                HStack(spacing: 5) {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: "#8E939C"))
                        .frame(width: 30, height: 22)
                    ZStack {
                        if looks[i].look == .hidden {
                            Capsule()
                                .stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                                .frame(width: 30, height: 22)
                        }
                        MusicNoteIcon(look: looks[i].look, selected: looks[i].selected, accent: looks[i].accent) {}
                    }
                }
            }
        }
    }

    /// A made-up cover: a green-to-blue gradient, 72 px.
```

**Edit `scripts/render-music.sh`.** Find (exactly once):
```bash
# Draws the music card's checkpoint rows (option C: MusicCardContent in MusicCardViews.swift) and the music pill (MusicPill) into a PNG, without launching NotchMeow or any music app (see scripts/render-music.swift).
```
Replace with:
```bash
# Draws the music card's checkpoint rows (option C: MusicCardContent in MusicCardViews.swift), the music pill (MusicPill), the Music view's card and the note's looks (option D:
# MusicViewCard.swift) into a PNG, without launching NotchMeow or any music app (see scripts/render-music.swift).
```

- [ ] `bash scripts/render-music.sh --out /tmp/nm-music.png` prints `wrote /tmp/nm-music.png (14 rows, 2.0x)`.
- [ ] Rows 1 to 8 match the same rows drawn at `653afcc7`. Only the running clock's few pixels at the edge of row 1's bar and the pill's animated cat may differ: the dry run found 1,467 differing pixels at 2x, all in those two places. Check: `git stash` is not allowed in a shared worktree, so compare against the PNG card C's Task 5 or 6 reported. If that PNG is missing, run `git worktree add /tmp/nm-653 653afcc7` and `bash scripts/render-music.sh --out /tmp/nm-music-c.png` there, then `git worktree remove /tmp/nm-653`.
- [ ] Rows 9 to 14 match the sample (`MusicView.dc.html`):
  - the cover, title, two lines, time row and the 28 pt play button fit inside the card with no clipping;
  - the volume is about 84 pt;
  - the glow is faint, top right;
  - the note's dot sits at the capsule's top right.
- [ ] Commit: `test(music): render-music draws the Music view and the note (option D)`.

---

## Task D7: The App Store proof and the docs (`nm-implementer-light`, Haiku 5.5, medium)

**Files:** modify `scripts/check-app-binary.sh`, `tests/MusicWiringTests.swift`, `CLAUDE.md`, `docs/superpowers/specs/2026-10-22-spotify-design.md`.

- [ ] Wiring edit first: `bash scripts/test-music-wiring.sh` fails.

**Edit `tests/MusicWiringTests.swift`.** Find (exactly once):
```swift
        CT.checkTrue("the marker is kept alive in the loader", source("MusicArtworkLoader.swift").contains("session.sessionDescription = Self.marker"))
```
Replace with:
```swift
        CT.checkTrue("the marker is kept alive in the loader", source("MusicArtworkLoader.swift").contains("session.sessionDescription = Self.marker"))
        CT.checkTrue("it looks for the Music view's marker (option D)", binary.contains("has NM_MUSIC_VIEW_IN_TOP_BAR && musicview=1"))
        CT.check("release and debug require it", count("[ \"$musicview\" = 1 ] ||", in: binary), 2)
        CT.checkTrue("the App Store build must not have it", binary.contains("[ \"$musicview\" = 0 ] ||"))
```

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
musicart=0; has NM_MUSIC_ARTWORK_FETCH && musicart=1
```
Replace with:
```bash
musicart=0; has NM_MUSIC_ARTWORK_FETCH && musicart=1
# The Music view (option D, GitHub build only): its host carries this marker (24 bytes); the App Store build declares the view's case but has none of its code.
musicview=0; has NM_MUSIC_VIEW_IN_TOP_BAR && musicview=1
```

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
        [ "$musicart" = 1 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is missing from this build" >&2; exit 1; }
        echo "✓ No cat panel and no Claude Code override in this build; the Claude Code engine is in it, Codex engine in" ;;
```
Replace with:
```bash
        [ "$musicart" = 1 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is missing from this build" >&2; exit 1; }
        [ "$musicview" = 1 ] || { echo "✗ the Music view (NM_MUSIC_VIEW_IN_TOP_BAR) is missing from this build" >&2; exit 1; }
        echo "✓ No cat panel and no Claude Code override in this build; the Claude Code engine is in it, Codex engine in" ;;
```

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
        [ "$musicart" = 0 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is in the App Store build" >&2; exit 1; }
```
Replace with:
```bash
        [ "$musicart" = 0 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is in the App Store build" >&2; exit 1; }
        [ "$musicview" = 0 ] || { echo "✗ the Music view (NM_MUSIC_VIEW_IN_TOP_BAR) is in the App Store build" >&2; exit 1; }
```

**Edit `scripts/check-app-binary.sh`.** Find (exactly once):
```bash
        [ "$musicart" = 1 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is missing from this build" >&2; exit 1; }
        echo "✓ The cat panel, the Claude Code engine and its override are in this Debug build, Codex engine in" ;;
```
Replace with:
```bash
        [ "$musicart" = 1 ] || { echo "✗ the music card's cover fetch (NM_MUSIC_ARTWORK_FETCH) is missing from this build" >&2; exit 1; }
        [ "$musicview" = 1 ] || { echo "✗ the Music view (NM_MUSIC_VIEW_IN_TOP_BAR) is missing from this build" >&2; exit 1; }
        echo "✓ The cat panel, the Claude Code engine and its override are in this Debug build, Codex engine in" ;;
```

**Edit `CLAUDE.md`.** Find (exactly once):
```markdown
Apple Music's cover comes from the app, with no network. Windows and Linux have no music source (`State.musicPlaying` is the seam).
```
Replace with:
```markdown
Apple Music's cover comes from the app, with no network. The open island also has a Music view (option D, `docs/superpowers/plans/2026-11-05-music-view.md`):
- **The note.** It comes after the folder in the top bar and shows while Spotify or Apple Music runs (`MusicController.runningApps`: the launch and terminate observers and one read at start, never polled). It has a dot in the playing app's colour and opens `.music`.
- **The view.** One card across the island with option C's faces at larger sizes (`MusicCardMetrics.view`, `MusicViewCard.swift`, fed by `MusicViewHost.swift`). Its rules are `MusicViewRules.swift` (`scripts/test-music-view.sh`), and `check-app-binary.sh` proves the App Store build has none of it (`NM_MUSIC_VIEW_IN_TOP_BAR`).
- **The pill.** The controller follows both apps whether or not the pill shows. The pill (`integration_music`, frozen) is off by default; it is Settings → Services → Music's "Also show music as a pill". Only with it does music make the island peek, the compact and desktop cat dance and the cat stay awake.

Windows and Linux have no music source (`State.musicPlaying` is the seam).
```

**Edit `docs/superpowers/specs/2026-10-22-spotify-design.md`.** Find (exactly once):
```markdown
## Windows and Linux
```
Replace with:
```markdown
## Option D: the Music view (2026-11-05)

The owner's choice after option C (`docs/superpowers/plans/2026-11-05-music-view.md`, sample `MusicView.dc.html`):
- **The note.** It sits after the folder in the open island's top bar and shows while Spotify or Apple Music runs. It carries a dot in the playing app's colour and, selected, the app's tint.
- **The view.** The note opens the Music view: one card across the island with option C's faces at larger sizes, and the cat dancing on its left while music plays. The house goes back to the overview, and so does quitting both apps.
- **Following.** The controller follows both apps whether or not the pill shows. It knows which app runs from the launch and terminate notifications it already observes, plus one read at start: no polling. It still reads an app only while a card is on screen (the overview's or the Music view's), and still sends nothing but the user's clicks.
- **The pill.** It is `integration_music`, frozen, and off by default as before. Settings → Services → Music calls its switch "Also show music as a pill", and a user who had it keeps it. Only with the pill does music make the island peek, the compact and desktop cat dance and the cat stay awake; the Music view's cat dances either way.
- **Forged notifications.** One can now also light the note's dot and change the Music view, nothing more.

## Windows and Linux
```

- [ ] `bash scripts/test-music-wiring.sh` passes; `bash -n scripts/check-app-binary.sh` passes; `bash scripts/test-release-tools.sh` passes.
- [ ] From the worktree's root, build as CI does, then check each binary:
  - `xcodebuild -project NotchBuddy/NotchBuddy.xcodeproj -scheme NotchBuddy -configuration Release -derivedDataPath NotchBuddy/build build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO`;
  - `xcodebuild -project NotchBuddy/NotchBuddy.xcodeproj -scheme NotchMeowAppStore -configuration Debug -derivedDataPath NotchBuddy/build-store build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO`;
  - `xcodebuild -project NotchBuddy/NotchBuddy.xcodeproj -scheme NotchBuddy -configuration Debug -derivedDataPath NotchBuddy/build-debug build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO`;
  - `bash scripts/check-app-binary.sh NotchBuddy/build/Build/Products/Release/NotchMeow.app release`, `… build-store/Build/Products/Debug/NotchMeow.app appstore` and `… build-debug/Build/Products/Debug/NotchMeow.app debug` all pass.
- [ ] Every music test passes:
  - `bash scripts/test-music-follow.sh`, `test-music-card.sh`, `test-music-artwork.sh`, `test-music-view.sh`, `test-music-wiring.sh`, `test-fake-music-events.sh`;
  - `bash scripts/test-settings-map.sh`, `test-settings-wiring.sh`, `test-projects-wiring.sh`, `test-cat-sleep.sh`.
- [ ] Commit: `docs(music): the Music view (option D), and its App Store proof`.

---

## Checkpoint: the owner's real-app check (merged with card C's, before card C's Task 7)

The worktree session pings the main session with D1 to D7's reports and the render's path. The owner runs one Debug build from the worktree and checks card C's 13 items, then these. Card C's items 1 to 11 are now checked in the Music view **and**, with the pill on, on the overview. `swift scripts/fake-music-events.swift both` may help.

14. **The note, without the pill.** Settings → Services → Music: "Also show music as a pill" is off. Quit both apps: no note after the folder. Open Spotify (no restart of NotchMeow): the note appears. Quit Spotify: it goes. The same with Apple Music.
15. **The dot.** Play in Spotify: a green dot on the note. Pause: no dot. Play in Apple Music: a pink dot.
16. **Selected and back.** Click the note: the Music view opens and the note takes the app's tint. The house goes back to the overview, and the house's capsule lights again.
17. **The Music view, Spotify playing.**
    - The 56 pt cover appears, and a tap opens Spotify.
    - The 14 pt title, "artist · album" and "Spotify" show, each on its own line.
    - The time runs and seeking works.
    - Shuffle, previous, the round play/pause, next and repeat all work.
    - The volume is about twice card C's.
    - A faint green glow shows at the top right.
    - The cat sits centred on the card's left and dances.
18. **Apple Music** in the Music view: the same in pink. The volume moves Music's own slider.
19. **Nothing playing** (an app open, stopped): "Nothing playing", then "Last played in <app>". After a fresh launch there is no line. Open Spotify and Open Apple Music each open their app.
20. **Refused** in the Music view: remove Automation for Spotify, then click play. The refusal face shows at the view's size, and "Open Settings…" opens Automation.
21. **Both apps quit while the Music view is open:** the island goes back to the overview and the note goes. Then fold the island on the Music view, quit both apps and reopen it: the island opens on the overview.
22. **Two cats mode:** the Music view shows one cat and the volume.
23. **No peek and no compact dance without the pill.** With the pill off, start playing: the island does not peek and the compact cat does not dance (as before for users without the pill). With the pill on, both happen as before.
24. **The pill on:**
    - the overview's music pill and card C's card behave as card C's items say;
    - going between the overview's card and the Music view keeps the right time (one read each time a card comes on screen);
    - turning the pill off no longer blanks anything.
25. **CPU:** folded with music playing, NotchMeow is idle. Open on the Music view with music paused, no time runs. Open on the chat, no time runs.
26. **Settings:** on a fresh install, Services → Music shows "Also show music as a pill", off. An existing user who had the pill keeps it on.
27. **Folding on the Music view:** fold the island while it shows the Music view, then reopen it. Note where it lands, and that auto-close behaves as it does on the overview.
28. **The App Store build** (`NotchMeowAppStore`): no note in the top bar.

## Card C's Task 7: what it must also cover

Card C's Task 7 (`nm-reviewer-deep` with `security-review`, `silent-failure-hunter` and `antislop-code`) reviews `git diff main...HEAD`, which now includes D1 to D7. Its point list gains these items:
- **Following without the pill** (D2):
  - `follows` replaces the pill's gate;
  - reads still run only while a card is on screen, or at start and on a launch for an already-granted app;
  - no script is sent at start to an app whose Automation was never granted;
  - the generation is no longer bumped. That is accepted as a later clean-up; it is not a bug.
- **The peek's gate** (`MusicViewRules.reveals`, D2), and the dance and keep-awake staying the pill's except in the Music view (D4).
- **`runningApps`** comes only from the existing NSWorkspace observers and one read at start (D2): no new observer, no poll.
- **The card's places** (D1, D2):
  - the overview's card and the Music view's can never take each other off screen;
  - `cardShown(false, place: .view)` runs on folding (mode) and on leaving the view.
- **The clock:** the Music view's `TimelineView` is paused unless the island is open on it and a track plays (D3, D4).
- **The App Store build** (D4, D7):
  - `case music` and its row are inert;
  - no way into the view;
  - the marker is absent;
  - `bash scripts/check-app-binary.sh … appstore` passed.
- **Card C's card is unchanged:** `MusicCardMetrics.card` equals card C's literals, and render rows 1 to 8 are unchanged (D3, D6).
- **The Settings switch** has no new stored key (D5); `test-settings-map.sh` is unchanged.
- **A pin card C left behind:** `scripts/test-cat-wiring.sh` fails at `653afcc7` ("the shipping 108 is untouched": 32 paddings in `IslandViewContent.swift`, 38 expected), because card C's Task 4 removed six from the generic card's music branches. Task 7 updates that pin (`tests/CatWiringTests.swift`) to card C's count, with the reason, before the branch is reported done; D1 to D7 change neither count.

## Done means

- The open island's top bar has a note after the folder, shown while Spotify or Apple Music runs, with the playing app's dot and the app's tint when selected.
- The Music view shows option C's faces at the sample's sizes, its own idle face and the refusal face, and goes back to the overview when both apps quit.
- The controller follows without the pill. The pill is off by default, behind "Also show music as a pill", and an existing user keeps theirs. Without the pill, nothing outside the open island changes.
- These pass, locally and in CI:
  - `test-music-view.sh`, `test-music-follow.sh`, `test-music-card.sh`, `test-music-artwork.sh`, `test-music-wiring.sh`, `test-fake-music-events.sh`;
  - `test-settings-map.sh`, `test-settings-wiring.sh`, `test-projects-wiring.sh`.
- `check-app-binary.sh` proves the App Store build has no Music view, no music controller, no Spotify bundle ID and no cover fetch.
- `render-music.sh` draws 14 rows, the first 8 as at `653afcc7`.
- `CLAUDE.md` and the Spotify spec say all of this.

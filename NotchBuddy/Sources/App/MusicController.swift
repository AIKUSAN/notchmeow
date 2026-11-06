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
    /// Which of the two apps runs (option D: the note in the island's top bar shows while one does). One read at start, then the launch and terminate observers.
    @Published private(set) var runningApps: Set<MusicApp> = []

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
    /// The places a music card is on screen (MusicViewRules.places): card C's on the overview, the Music view's.
    private var cardPlaces: Set<MusicCardPlace> = []
    private var cardOnScreen: Bool { !cardPlaces.isEmpty }
    private var readsInFlight: Set<MusicApp> = []
    private var readsAgain: Set<MusicApp> = []
    private var coverLoading: String?
    private var volumeSentAt: Date?
    /// Apps whose shuffle or repeat click is waiting for its read-back, and each app's newest click number (MusicCardRules.readsBack).
    private var togglesPending: Set<MusicApp> = []
    private var toggleClicks: [MusicApp: Int] = [:]

    /// Option D: the GitHub build follows both apps whether or not the pill shows, so nothing turns following off. The rules' `pillOn` (MusicFollow) is this,
    /// always true; the generation stays as card C wrote it and nothing bumps it.
    private let follows = true

    /// The music pill is shown (Settings → Services → Music, "Also show music as a pill"). It decides only the pill, its card on the overview and the peek on play.
    private var isPillShown: Bool {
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

        // An app launches: the note shows; its state is read only if macOS has already granted Automation for it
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
                self.runningApps.insert(app)
                guard UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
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
                self.runningApps.remove(app)
                self.publish()
            }
        }
        notifTokens.append(terminate)

        // One read at start (option D: followed whether or not the pill shows): which app runs, and the state of each running app already granted.
        // From here the launch and terminate observers above keep runningApps; nothing polls.
        runningApps = Set(MusicApp.allCases.filter { isRunning($0) })
        for app in MusicApp.allCases where runningApps.contains(app) && UserDefaults.standard.bool(forKey: app.grantedKey) {
            fetch(app)
        }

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

    /// What an app's notification says. Ignored for an unknown player state.
    func receive(_ app: MusicApp, playerState: String?, name: String?, artist: String?, album: String?, position: Double? = nil, durationMs: Double? = nil) {
        guard let playback = MusicPlayback.fromNotification(playerState) else { return }
        let track = MusicTrack(name: name, artist: artist, album: album)
        follow.apply(app, playback, track)
        let newTrack = noteCard(app, playback, track, position: position, duration: durationMs.map { $0 / 1000 })
        publish()
        // A new track of the shown app while the card is on screen: one read of what the notification does not carry. Never a control.
        if newTrack, follow.shown == app { readCard(app) }
    }

    /// macOS refused a script to this app (-1743). A refusal from an older generation changes nothing.
    func noteDenied(_ app: MusicApp, generation gen: Int) {
        guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: follows) else { return }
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
            guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: follows),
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
        for app in MusicFollow.shouldRecheck(denied: denied, running: running, pillOn: follows) {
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
        guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: follows), allowed == true else { return }
        noteGranted(app)
        fetch(app)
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
        if AppState.shared.musicAutomationDenied != (deniedApp != nil) { AppState.shared.musicAutomationDenied = deniedApp != nil }

        let card = follow.shown.flatMap { cards[$0] }
        clock      = card?.clock
        shuffle    = card?.shuffle
        repeatMode = card?.repeatMode
        volume     = card?.volume
        cover      = coverKey().flatMap { covers.get($0) }

        let wasPlaying = AppState.shared.musicPlaying
        let playing = follow.isPlaying
        if AppState.shared.musicPlaying != playing { AppState.shared.musicPlaying = playing }
        syncTaskName()

        // Reveal only on the change from nothing playing to something playing, not when playback moves between the apps, and only for the pill's users
        // (option D: without the pill, music never makes the island peek)
        if MusicViewRules.reveals(pillShown: isPillShown, wasPlaying: wasPlaying, playing: playing) {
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

    /// A music card is on screen at this place (card C's on the overview with the music pill's card, or the Music view's) or not. The first place to come on
    /// screen reads the shown app once: Spotify does not announce a seek made in its own window, and neither app announces shuffle, repeat or volume. Its clock runs from that read.
    func cardShown(_ onScreen: Bool, place: MusicCardPlace = .overview) {
        let was = cardOnScreen
        cardPlaces = MusicViewRules.places(cardPlaces, place, onScreen: onScreen)
        if cardOnScreen, !was, let app = follow.shown { readCard(app) }
    }

    /// One read of the app's position, shuffle, repeat, volume and cover address: only while the card is on screen, only for a running app whose Automation
    /// is already granted (the prompt comes only after a click), one at a time per app (a request during a read runs once after it). Then its cover.
    private func readCard(_ app: MusicApp) {
        guard cardOnScreen, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }
        guard !readsInFlight.contains(app) else { readsAgain.insert(app); return }
        readsInFlight.insert(app)
        let gen = generation
        // A read answers for the track it started on: a read from the previous track must not write its numbers onto the new one.
        let keyAtStart = cards[app]?.trackKey
        let clicksAtStart = toggleClicks[app] ?? 0
        Task {
            let result = await send(app, MusicCardScripts.detail(for: app), generation: gen)
            readsInFlight.remove(app)
            if readsAgain.remove(app) != nil { readCard(app) }
            guard cards[app]?.trackKey == keyAtStart else { return }
            guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: follows),
                  case .success(let values) = result,
                  let detail = MusicCardScripts.parseDetail(values, app: app), detail.playback != .stopped,
                  var card = cards[app] else { return }
            let keep = MusicCardRules.keepsToggles(pending: togglesPending.contains(app), clicksAtStart: clicksAtStart, clicksNow: toggleClicks[app] ?? 0)
            card.apply(detail, now: Date(), keepToggles: keep)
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
        if covers.get(key) != nil { return }   // publish() has set `cover` from the same cache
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
            guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: follows), let found else { return }
            // Apple Music's bytes come from the app's current track: a cover that landed after the track changed is not kept under the old key.
            guard coverKey() == key else { return }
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
        toggleCommand(.shuffle(on), to: app)
    }

    func cycleRepeat() {
        guard let app = follow.shown else { return }
        let mode = (cards[app]?.repeatMode ?? .off).next(for: app)
        cards[app]?.repeatMode = mode
        publish()
        toggleCommand(.repeatMode(mode), to: app)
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

    /// A seek or volume set: when the app refused it (or it failed), the card reads the app's real state again. A denial changes nothing here (readCard reads only a granted app).
    private func cardCommand(_ command: MusicCardCommand, to app: MusicApp) {
        let gen = generation
        Task {
            if case .error = await send(app, MusicCardScripts.script(command, for: app), generation: gen) { readCard(app) }
        }
    }

    /// Shuffle and repeat are read back after they are sent: an app that ignored the change shows its real state again. Both apps answer a read taken
    /// straight after the set with the value from before it, which put repeat one click behind, so the read waits MusicCardRules.readBackDelay (one wait per
    /// click, not a timer), only the newest click's read-back reads, and a read that lands in between leaves the click's value on screen (keepToggles).
    private func toggleCommand(_ command: MusicCardCommand, to app: MusicApp) {
        let click = (toggleClicks[app] ?? 0) + 1
        toggleClicks[app] = click
        togglesPending.insert(app)
        let gen = generation
        Task {
            await send(app, MusicCardScripts.script(command, for: app), generation: gen)
            try? await Task.sleep(nanoseconds: UInt64(MusicCardRules.readBackDelay * 1_000_000_000))
            guard MusicCardRules.readsBack(command: click, latest: toggleClicks[app] ?? 0) else { return }
            togglesPending.remove(app)
            readCard(app)
        }
    }

    /// Opens the shown app by its bundle ID (or, with nothing shown, the last one shown): activates it if it runs, else opens it (Spotify is never replaced by Music).
    func openMusic() {
        open(MusicFollow.openApp(shown: shownApp, lastShown: lastShown))
    }

    /// Opens this app on the user's click (Open Music, the cover, the Music view's Open Spotify and Open Apple Music): activates it if it runs, else opens it by its bundle ID.
    func open(_ app: MusicApp) {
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

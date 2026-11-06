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

    /// A read: what it knows replaces what was known; what it could not read stays. With `keepToggles`, a click on shuffle or repeat is waiting for its
    /// read-back (MusicCardRules.readBackDelay): a read that lands before it may still carry the old value, so shuffle and repeat stay as the click set them.
    mutating func apply(_ detail: MusicDetail, now: Date, keepToggles: Bool = false) {
        clock = MusicClock(anchor: detail.position ?? clock.position(at: now), at: now,
                           playing: detail.playback == .playing, duration: detail.duration ?? clock.duration)
        if !keepToggles {
            shuffle = detail.shuffle ?? shuffle
            repeatMode = detail.repeatMode ?? repeatMode
        }
        volume = detail.volume ?? volume
        artworkURL = detail.artworkURL ?? artworkURL
    }
}

enum MusicCardRules {
    /// The longest time the card writes (99:59:59). A number from another app beyond it is unknown.
    static let longest: Double = 359_999
    /// One step of the volume's VoiceOver adjustment, in percent (MusicCardRules.adjusted; no Slider step).
    static let volumeStep = 10
    /// One step of the time bar's VoiceOver adjustment, in seconds (MusicCardRules.adjusted; no Slider step).
    static let seekStep = 5.0
    /// A volume drag sends at most one change in this time; the release always sends. No clock: the next drag step carries the latest value.
    static let volumeSendGap: TimeInterval = 0.12
    /// Shuffle and repeat are read back this long after the click: both apps answer a read taken straight after the set with the value from before it
    /// (repeat showed one click behind), so the read waits for the app to apply the change. One wait per click, never repeating.
    static let readBackDelay: TimeInterval = 0.5

    /// Whether the read-back of click number `command` reads: only the newest click's does, so a second click does not show the first one's state in between.
    static func readsBack(command: Int, latest: Int) -> Bool { command == latest }

    /// Whether a read keeps shuffle and repeat as the clicks set them: a click still waiting for its read-back, or a click since the read began (its
    /// answer may be the value from before the click, even after the read-back cleared the wait). Otherwise the read's own values stand.
    static func keepsToggles(pending: Bool, clicksAtStart: Int, clicksNow: Int) -> Bool {
        pending || clicksAtStart != clicksNow
    }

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

    /// The second line: artist · album, each part only when known.
    static func subtitle(artist: String?, album: String?) -> String {
        [artist, album].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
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

    /// The time bar's VoiceOver value: "1:17 of 3:24", or the position alone while the duration is unknown (the bar cannot seek then either).
    static func positionValue(position: Double, duration: Double?) -> String {
        guard let duration = cleanDuration(duration), duration >= 1 else { return time(position) }
        return "\(time(min(max(0, position), duration))) of \(time(duration))"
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

    /// The value a VoiceOver adjustment sets: the shown value moved one `step` in the direction the request moved, clamped to `range`. No grid, no rounding
    /// (89 down is 79). nil when the request equals the shown value, or either number is not finite.
    static func adjusted(_ current: Double, requested: Double, step: Double, in range: ClosedRange<Double>) -> Double? {
        guard current.isFinite, requested.isFinite, requested != current else { return nil }
        let moved = requested > current ? current + step : current - step
        return min(max(moved, range.lowerBound), range.upperBound)
    }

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

    private mutating func touch(_ key: String) {
        keys.removeAll { $0 == key }
        keys.append(key)
    }
}
#endif

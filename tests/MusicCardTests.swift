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

        CT.section("a click on shuffle or repeat: the read taken before the app applied it must not undo the click (repeat showed one click behind)")
        var tg = MusicCardState()
        tg.apply(MusicDetail(playback: .playing, shuffle: false, repeatMode: .off), now: t0)
        tg.repeatMode = .all   // the click's own value, shown at once
        tg.shuffle = true
        let staleRead = MusicDetail(playback: .playing, position: 42, shuffle: false, repeatMode: .off, volume: 33)
        tg.apply(staleRead, now: t0.addingTimeInterval(0.1), keepToggles: true)
        CT.check("a read that lands while the click waits for its read-back keeps the click's shuffle and repeat", [tg.shuffle == true, tg.repeatMode == .all], [true, true])
        CT.check("but still moves the clock and the volume", [tg.clock.position(at: t0.addingTimeInterval(0.1)), Double(tg.volume ?? -1)], [42, 33])
        tg.apply(MusicDetail(playback: .playing, shuffle: true, repeatMode: .all), now: t0.addingTimeInterval(0.6))
        CT.check("the read-back after the wait shows what the app says", [tg.shuffle == true, tg.repeatMode == .all], [true, true])
        tg.apply(staleRead, now: t0.addingTimeInterval(0.7))
        CT.check("and an app that ignored the click shows its real state again", [tg.shuffle == false, tg.repeatMode == .off], [true, true])
        CT.checkTrue("the read-back waits for the app, not for nothing", MusicCardRules.readBackDelay >= 0.3 && MusicCardRules.readBackDelay <= 1)
        CT.check("only the newest click's read-back reads", [MusicCardRules.readsBack(command: 3, latest: 3), MusicCardRules.readsBack(command: 2, latest: 3)], [true, false])
        CT.section("a read that began before the newest click does not overwrite the click (T7fix: keepsToggles)")
        CT.check("a click still waiting for its read-back keeps the toggles", MusicCardRules.keepsToggles(pending: true, clicksAtStart: 2, clicksNow: 2), true)
        CT.check("a click since the read began keeps the toggles, even after the read-back cleared", MusicCardRules.keepsToggles(pending: false, clicksAtStart: 2, clicksNow: 3), true)
        CT.check("neither: the read's own shuffle and repeat stand", MusicCardRules.keepsToggles(pending: false, clicksAtStart: 2, clicksNow: 2), false)

        CT.section("numbers from another app are cleaned")
        CT.check("durations", [223, 0, -3, Double.infinity, Double.nan, 1e12, nil].map(MusicCardRules.cleanDuration), [223, nil, nil, nil, nil, nil, nil])
        CT.check("positions", [0, 72.5, -1, Double.infinity, 1e12, nil].map(MusicCardRules.cleanPosition), [0, 72.5, nil, nil, nil, nil])

        CT.section("the words")
        CT.check("times", [0, 9.99, 72, 223, 3_599, 3_600, 3_725, -4, Double.infinity, Double.nan, 1e12].map(MusicCardRules.time),
                 ["0:00", "0:09", "1:12", "3:43", "59:59", "1:00:00", "1:02:05", "0:00", "0:00", "0:00", "99:59:59"])
        CT.check("remaining", [MusicCardRules.remaining(position: 72, duration: 223), MusicCardRules.remaining(position: 300, duration: 223),
                               MusicCardRules.remaining(position: 5, duration: nil), MusicCardRules.remaining(position: 5, duration: 0)], ["-2:31", "-0:00", "", ""])
        CT.check("the title: the track's, else the app's name", [MusicCardRules.title("Song", app: .spotify), MusicCardRules.title(nil, app: .spotify), MusicCardRules.title("", app: .appleMusic)], ["Song", "Spotify", "Apple Music"])
        CT.check("the second line: artist · album", [
            MusicCardRules.subtitle(artist: "Juniper Vale", album: "Northbound"),
            MusicCardRules.subtitle(artist: "Juniper Vale", album: nil),
            MusicCardRules.subtitle(artist: nil, album: "Northbound"),
            MusicCardRules.subtitle(artist: "", album: ""),
        ], ["Juniper Vale · Northbound", "Juniper Vale", "Northbound", ""])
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
        CT.check("VoiceOver steps: seek 5 s, volume 10", [MusicCardRules.seekStep, Double(MusicCardRules.volumeStep)], [5, 10])
        CT.section("VoiceOver adjustments: the shown value ± one step in the requested direction, clamped, never a grid (owner's ruling, 2026-11-06)")
        CT.check("volume 89 down one step is 79, not a grid value", MusicCardRules.adjusted(89, requested: 88, step: 10, in: 0...100), 79)
        CT.check("volume 36 up one step is 46", MusicCardRules.adjusted(36, requested: 37, step: 10, in: 0...100), 46)
        CT.check("time 77 s up one step is 82 s", MusicCardRules.adjusted(77, requested: 78, step: 5, in: 0...223), 82)
        CT.check("3 down one step clamps at 0", MusicCardRules.adjusted(3, requested: 2, step: 5, in: 0...100), 0)
        CT.check("98 up one step clamps at 100", MusicCardRules.adjusted(98, requested: 99, step: 10, in: 0...100), 100)
        CT.check("at the top, one more step stays at the bound", MusicCardRules.adjusted(100, requested: 101, step: 10, in: 0...100), 100)
        CT.check("an equal request moves nothing", MusicCardRules.adjusted(50, requested: 50, step: 10, in: 0...100), nil)
        CT.check("a request that is not finite moves nothing", [MusicCardRules.adjusted(50, requested: .nan, step: 10, in: 0...100), MusicCardRules.adjusted(50, requested: .infinity, step: 10, in: 0...100),
                                                              MusicCardRules.adjusted(50, requested: -.infinity, step: 10, in: 0...100), MusicCardRules.adjusted(.nan, requested: 10, step: 10, in: 0...100)], [nil, nil, nil, nil])
        CT.check("a huge jump still moves exactly one step", MusicCardRules.adjusted(40, requested: 1e9, step: 10, in: 0...100), 50)
        CT.check("the time bar's value: position of duration, the position alone when the duration is unknown",
                 [MusicCardRules.positionValue(position: 77, duration: 204), MusicCardRules.positionValue(position: 0, duration: 204),
                  MusicCardRules.positionValue(position: 77, duration: nil), MusicCardRules.positionValue(position: 77, duration: 0),
                  MusicCardRules.positionValue(position: 300, duration: 204)],
                 ["1:17 of 3:24", "0:00 of 3:24", "1:17", "1:17", "3:24 of 3:24"])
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
        CT.check("the limits", [MusicArtworkRule.maxBytes, MusicArtworkRule.maxLocalBytes, MusicArtworkRule.cacheSize, MusicArtworkRule.thumbnailPixels, MusicArtworkRule.maxAddressLength],
                 [2_097_152, 16_777_216, 12, 108, 512])
        CT.check("the timeout", MusicArtworkRule.timeout, 10)
        CT.finish()
    }
}

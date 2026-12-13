import Foundation

// Source pins for the music pill (GitHub build only): the controller listens to both apps and sends every script through one guarded path; the view, the catalog, the purpose line, the Settings help and the binary check say what the spec says.
// No test program can compile the app's files (the controller and the views need the whole app), so each pin says where a call or a word must be. Run from the repository root through scripts/test-music-wiring.sh.

@main
enum MusicWiringTests {
    static func file(_ path: String) -> String { (try? String(contentsOfFile: path, encoding: .utf8)) ?? "" }
    static func source(_ name: String) -> String { file("NotchBuddy/Sources/App/\(name)") }
    static func count(_ needle: String, in text: String) -> Int { text.components(separatedBy: needle).count - 1 }

    static func main() {
        let c = source("MusicController.swift"), r = source("MusicFollow.swift"), v = source("IslandViewContent.swift")
        let catalog = source("PillCatalog.swift"), settings = source("SettingsSections.swift")
        let renderSettings = file("scripts/render-settings.swift")
        let yml = file("NotchBuddy/project.yml"), plist = file("NotchBuddy/Resources/Info.plist"), binary = file("scripts/check-app-binary.sh")

        CT.section("the files were read")
        CT.checkTrue("the controller, the rules, the view and the catalog are there", c.contains("final class MusicController") && r.contains("struct MusicFollow") && v.contains("struct MusicCardView") && catalog.contains("integration_music"))

        CT.section("both files are GitHub-only, and neither logs, polls or keeps time of its own")
        CT.checkTrue("MusicFollow.swift starts with #if !APPSTORE and ends with #endif", r.hasPrefix("#if !APPSTORE") && r.hasSuffix("#endif\n"))
        CT.checkTrue("MusicController.swift starts with #if !APPSTORE and ends with #endif", c.hasPrefix("#if !APPSTORE") && c.hasSuffix("#endif\n"))
        let banned = ["appendAppLog", "print(", "NSLog", "Logger(", "os_log", "Timer", "asyncAfter", "DispatchSource"]
        CT.check("no log call, timer or dispatch source in either file", banned.filter { c.contains($0) || r.contains($0) }, [])

        CT.section("the rules are pure: Foundation only")
        CT.checkTrue("MusicFollow.swift imports Foundation and no UI framework", r.contains("import Foundation") && !r.contains("import AppKit") && !r.contains("import SwiftUI"))

        CT.section("the controller: both apps, one holder of the rules, one guarded path to AppleScript")
        let needles = [
            "MusicApp.allCases", "app.notificationName", "static let marker = \"NM_MUSIC_FOLLOWS_SPOTIFY\"",
            "guard isRunning(app) else { return .error }", "follow.remove(app)", "MusicPlayback.fromNotification(",
        ]
        CT.check("the controller has every wiring needle", needles.filter { !c.contains($0) }, [])
        CT.check("runAppleScript( is the definition and the one call inside send", count("runAppleScript(", in: c), 2)
        CT.check("NSAppleScript( is built only in runAppleScript", count("NSAppleScript(", in: c), 1)
        CT.check("NSWorkspace.shared.open( is Open Music's and the Automation settings' only", count("NSWorkspace.shared.open(", in: c), 2)
        let forbidden = ["tell application", "com.apple.Music.playerInfo", "com.spotify.client", "openApplication", "launchApplication", "func shortTitle"]
        CT.check("no script text, no hard-coded notification name, no launch call, no track clean-up left in the controller", forbidden.filter { c.contains($0) }, [])

        CT.section("Open: the shown app by its bundle ID, never Music for Spotify, no launch call")
        CT.checkTrue("openMusic asks MusicFollow.openApp for the app (the shown one, else the last shown)", c.contains("MusicFollow.openApp(shown: shownApp, lastShown: lastShown)"))
        CT.checkTrue("it finds a running app by bundle ID and otherwise opens it by its URL", c.contains("urlForApplication(withBundleIdentifier: app.bundleId)") && c.contains("if let url = NSWorkspace.shared.urlForApplication"))
        CT.checkTrue("the hard-coded Music path is gone", !c.contains("/System/Applications/Music.app"))

        CT.section("the grant: recorded only when the app was running before and after the script")
        CT.checkTrue("the success path asks grantRecorded with both facts", c.contains("if MusicFollow.grantRecorded(runningBefore: runningBefore, runningAfter: runningAfter) {"))
        CT.checkTrue("runningAfter is read on the app's queue by bundle ID", c.contains("let runningAfter = !NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleId).isEmpty"))
        CT.checkTrue("send passes runningBefore from its guard", c.contains("return await runAppleScript(source, app: app, runningBefore: true, generation: gen)"))
        CT.check("noteDenied is called from the runner only, and is generation-guarded", count("noteDenied(", in: c), 2)
        CT.checkTrue("a refusal is recorded only if its generation is current (option D: followed with or without the pill)", c.contains("func noteDenied(_ app: MusicApp, generation gen: Int) {\n        guard MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: follows) else { return }"))
        CT.checkTrue("the control captures the generation before it sends", c.contains("let gen = generation\n        Task { await send(app, MusicFollow.script(command, for: app), generation: gen) }"))
        CT.checkTrue("the pill going off forgets nothing (option D): no sink on the integrations, no clearState", !c.contains("$activeIntegrations") && !c.contains("func clearState("))
        CT.check("no refusal is cleared on the pill's off (count of the reset lines)", count("denied = []", in: c) + count("lastDenied = nil", in: c), 0)

        CT.section("the refusal check: once per expansion, never a prompt, no timer")
        CT.check("the C check is called once, in the controller", count("AEDeterminePermissionToAutomateTarget(", in: c), 1)
        CT.checkTrue("it is called with askUserIfNeeded false (never prompts)", c.contains("AEDeterminePermissionToAutomateTarget(desc.aeDesc, typeWildCard, typeWildCard, false)"))
        CT.check("askUserIfNeeded true appears in no music file", count("askUserIfNeeded: true", in: c) + count("askUserIfNeeded: true", in: r) + count("typeWildCard, typeWildCard, true)", in: c), 0)
        CT.checkTrue("the target is the app's bundle ID, kept alive around the call", c.contains("NSAppleEventDescriptor(bundleIdentifier: app.bundleId)") && c.contains("withExtendedLifetime(desc)"))
        CT.checkTrue("the check runs on the app's queue and hops back to the main actor", c.contains("(app == .spotify ? spotifyQueue : appleMusicQueue).async") && c.contains("MusicController.shared.applyRecheck(app, allowed: allowed, generation: gen)"))
        CT.checkTrue("the rules decide: the status and the set to check", c.contains("MusicFollow.permissionAfterCheck(status: status)") && c.contains("MusicFollow.shouldRecheck(denied: denied, running: running, pillOn: follows)"))
        CT.checkTrue("the trigger is the island's expansion, from AppState's mode", c.contains("AppState.shared.$mode") && c.contains("recheckRefusals()"))

        CT.section("paused apps: a quit removes the app (the terminate observer)")
        CT.checkTrue("the terminate observer is there", c.contains("NSWorkspace.didTerminateApplicationNotification") && c.contains("self.follow.remove(app)"))

        CT.section("in-flight reads: a generation (no longer bumped since option D: nothing turns following off), checked before a result is applied; a quit drops only its own app's late read")
        CT.checkTrue("the generation is a counter on the controller", c.contains("private var generation = 0"))
        CT.check("nothing bumps the generation now", count("generation += 1", in: c), 0)
        CT.checkTrue("fetch drops a result from an app that is no longer running", c.contains("pillOn: follows),\n                  isRunning(app),"))
        CT.checkTrue("an allowed recheck re-reads the app", c.contains("noteGranted(app)\n        fetch(app)"))
        CT.checkTrue("fetch captures it before its send", c.contains("let gen = generation"))
        CT.checkTrue("and applies the result only through the rule", c.contains("MusicFollow.acceptsResult(resultGeneration: gen, currentGeneration: generation, pillOn: follows)"))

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

        CT.section("repeat and shuffle (checkpoint fix): the read-back waits for the app, only the newest click reads, and a read in between keeps the click's value")
        let toggleNeedles = [
            "toggleCommand(.shuffle(on), to: app)", "toggleCommand(.repeatMode(mode), to: app)",
            "try? await Task.sleep(nanoseconds: UInt64(MusicCardRules.readBackDelay * 1_000_000_000))",
            "guard MusicCardRules.readsBack(command: click, latest: toggleClicks[app] ?? 0) else { return }",
            "card.apply(detail, now: Date(), keepToggles: keep)",
            "let keep = MusicCardRules.keepsToggles(pending: togglesPending.contains(app), clicksAtStart: clicksAtStart, clicksNow: toggleClicks[app] ?? 0)",
        ]
        CT.check("the controller has every toggle needle", toggleNeedles.filter { !c.contains($0) }, [])
        CT.section("T7fix: a stale read does not overwrite a click or another track; a failed set resyncs; the cover lands under its own key; publish writes only on change")
        let fixNeedles = [
            "let keyAtStart = cards[app]?.trackKey", "guard cards[app]?.trackKey == keyAtStart else { return }",
            "let clicksAtStart = toggleClicks[app] ?? 0",
            "guard coverKey() == key else { return }",
            "if case .error = await send(app, MusicCardScripts.script(command, for: app), generation: gen) { readCard(app) }",
            "if AppState.shared.musicPlaying != playing { AppState.shared.musicPlaying = playing }",
            "if AppState.shared.musicAutomationDenied != (deniedApp != nil) { AppState.shared.musicAutomationDenied = deniedApp != nil }",
            "if covers.get(key) != nil { return }",
            "private var cardOnScreen: Bool { !cardPlaces.isEmpty }",
        ]
        CT.check("the controller has every T7fix needle", fixNeedles.filter { !c.contains($0) }, [])
        CT.check("cardOnScreen is derived, not a stored flag", count("private var cardOnScreen = false", in: c), 0)
        CT.check("the one wait in the controller is the toggle's read-back (no other sleep, no timer)", count("Task.sleep", in: c), 1)
        CT.check("the read-back is never taken straight after the send any more", count("readBack: true", in: c) + count("if readBack {", in: c), 0)
        CT.check("pending is cleared before the read-back reads, in one place", count("togglesPending.remove(app)", in: c), 1)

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

        CT.section("the card's reads and controls (option C): only while the card is on screen, through the one guarded path, never on a timer")
        let cardNeedles = [
            "guard cardOnScreen, isRunning(app), UserDefaults.standard.bool(forKey: app.grantedKey) else { return }",
            "guard !readsInFlight.contains(app) else { readsAgain.insert(app); return }",
            "await send(app, MusicCardScripts.detail(for: app), generation: gen)",
            "await send(app, MusicCardScripts.script(command, for: app), generation: gen)",
            "await send(app, MusicCardScripts.appleMusicArtwork, generation: gen)",
            "if cardOnScreen, !was, let app = follow.shown { readCard(app) }",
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

        CT.section("the view: the card's three faces, fed from the controller, and the marker")
        let views = source("MusicCardViews.swift")
        CT.checkTrue("MusicCardViews.swift is GitHub-only", views.hasPrefix("#if !APPSTORE") && views.hasSuffix("#endif\n"))
        let viewNeedles = [
            "MusicCardView()\n                .accessibilityIdentifier(MusicController.marker)",
            "MusicCardContent(model: controller.cardModel(playing: appState.musicPlaying, onScreen: onScreen), actions: controller.cardActions)",
            ".onChange(of: onScreen) { _, now in MusicController.shared.cardShown(now) }",
            ".onDisappear { MusicController.shared.cardShown(false) }",
            "case .music:\n            // Option D (GitHub build only): built only while it is the active view, as the shelf's is. The App Store build has no way into it.\n            #if !APPSTORE\n            if state.view == .music { MusicViewHost(state: state) }\n            #else\n            EmptyView()\n            #endif",
            "return task.id == \"integration_music\"",
        ]
        CT.check("the island feeds the card from the controller", viewNeedles.filter { !v.contains($0) }, [])
        let faceNeedles = [
            "Text(\"Allow NotchMeow to control \\(app.label)\")", "Button(\"Open Settings…\", action: actions.openSettings)", "Text(\"Not playing\")",
            "Button(\"Open \\(app.label)\", action: actions.open)", "MusicArtworkView(cover: model.cover, accent: accent, corner: metrics.coverCorner, glyph: metrics.coverGlyph)", "Color(hex: app.accentHex)",
            "TimelineView(.animation(minimumInterval: 0.5, paused: !model.playing || !model.onScreen || model.clock == nil))",
            "ViewThatFits(in: .horizontal)",
        ]
        CT.check("the card's faces, its clock and its narrow row", faceNeedles.filter { !views.contains($0) }, [])
        CT.checkTrue("the old words are gone", !v.contains("MusicFollow.statusLine(") && !v.contains("MusicFollow.secondLine(") && !v.contains("openLabel") && !v.contains("deniedLabel")
                     && !c.contains("openLabel") && !c.contains("deniedLabel") && !r.contains("func statusLine(") && !r.contains("func secondLine(")
                     && !v.contains("Text(\"Apple Music\")") && !v.contains("\"Automation not allowed\""))
        CT.checkTrue("the pill is as it was", v.contains("MusicControlButton(icon: isPlaying ? \"pause.fill\" : \"play.fill\", color: task.color) {")
                     && v.contains("private var showControls: Bool { isHovered && MusicController.shared.trackTitle != nil }"))
        let viewBanned = ["appendAppLog", "print(", "NSLog", "Logger(", "os_log", "Timer", "asyncAfter", "DispatchSource", "Task.sleep", "UserDefaults", "URLSession",
                          "@AppStorage", "NSWorkspace", "Process(", "Keychain", "NSAppleScript"]
        CT.check("the card's views log, store and fetch nothing, and keep no time of their own", viewBanned.filter { views.contains($0) }, [])
        CT.section("VoiceOver (owner's ruling, 2026-11-06): both bars present as sliders, with a label, a value and an adjustable action; the old words are gone")
        CT.check("both bars are represented, once each (time bar and volume bar)", count("accessibilityRepresentation", in: views), 2)
        CT.checkTrue("the time bar says Playback position, the volume bar Volume", views.contains("\"Playback position\"") && views.contains("\"Volume\""))
        CT.checkTrue("the time bar's value is MusicCardRules.positionValue(", views.contains("MusicCardRules.positionValue("))
        CT.checkTrue("the old Seek label and the adjustable action are gone", !views.contains("\"Seek\"") && !views.contains("accessibilityAdjustableAction"))
        CT.check("the step goes to MusicCardRules.adjusted, twice (time bar and volume bar)", count("MusicCardRules.adjusted(", in: views), 2)
        CT.checkTrue("the seek step and the volume step are passed to adjusted, not to a Slider", views.contains("step: MusicCardRules.seekStep, in: 0...(duration ?? 1)")
                     && views.contains("step: Double(MusicCardRules.volumeStep), in: 0...100)"))
        CT.checkTrue("no Slider takes a step (no grid): the old step arguments are gone", !views.contains("step: MusicCardRules.seekStep)") && !views.contains("step: Double(MusicCardRules.volumeStep))"))
        CT.check("the volume's nil guard stays in the setter", count("if volume != nil, let t = MusicCardRules.adjusted(", in: views), 1)
        CT.checkTrue("the elapsed and remaining Texts and the volume icon are hidden from VoiceOver: three or more accessibilityHidden(true)", count("accessibilityHidden(true)", in: views) >= 3)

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
            "let look = music.noteLook(playing: state.musicPlaying)",
            "selected: state.view == .music", "withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { state.view = .music }",
            "accent: MusicFollow.openApp(shown: music.shownApp, lastShown: music.lastShown)",
            "openApp: { self.open($0) }",
        ]
        CT.check("the host has every needle", hostNeedles.filter { !host.contains($0) }, [])
        CT.check("the host logs, stores and fetches nothing, and keeps no time of its own", viewBanned.filter { host.contains($0) }, [])
        CT.checkTrue("the pill is still off by default: AppState's default integrations do not hold it", appState.contains("@Published var activeIntegrations: Set<String> = [\"integration_resend\", \"integration_n8n\", \"integration_vercel\", \"integration_github\"] {"))
        CT.checkTrue("and no migration touches it: an existing user's choice is kept", !appState.contains("\"integration_music\""))

        CT.section("the catalog: the idle name is Music, the pill is still githubOnly and still the same red")
        let lines = catalog.components(separatedBy: "\n")
        let musicAt = lines.firstIndex { $0.contains(".init(id: \"integration_music\",   name: \"Music\", color: \"#FA2D48\",") } ?? -1
        CT.checkTrue("the entry is named Music", musicAt >= 0)
        CT.checkTrue("and its next line ends githubOnly: true),", musicAt >= 0 && musicAt + 1 < lines.count && lines[musicAt + 1].hasSuffix("githubOnly: true),"))

        CT.section("the Settings words")
        let help = "help: \"Shows what Apple Music or Spotify is playing. Nothing to enter.\""
        CT.checkTrue("Settings → Services → Music says Apple Music or Spotify", settings.contains(help))
        CT.checkTrue("and the Settings sample says the same", renderSettings.contains(help))
        let switchWords = "switchLabel: \"Also show music as a pill\""
        CT.checkTrue("option D: the Music card's switch is \"Also show music as a pill\", in the app and the sample", settings.contains(switchWords) && renderSettings.contains(switchWords))
        CT.checkTrue("the Services page draws each card's own words; every other card keeps \"Show on the island\"", source("SettingsServicesPage.swift").contains("PillSwitchRow(pill: card.pill, label: card.switchLabel, dot: false, toggle: toggle)")
                     && source("SettingsServicesPage.swift").contains("var switchLabel = \"Show on the island\""))

        CT.section("the Automation purpose line, in the project and the plist")
        CT.checkTrue("project.yml names Music or Spotify", yml.contains("send mail and control Music or Spotify."))
        CT.checkTrue("Info.plist names Music or Spotify", plist.contains("send mail and control Music or Spotify.</string>"))

        CT.section("the binary check: the marker and Spotify's name are in the GitHub build and not in the App Store build")
        CT.checkTrue("it looks for the marker and for Spotify's bundle ID", binary.contains("has NM_MUSIC_FOLLOWS_SPOTIFY && music=1") && binary.contains("has com.spotify.client && spotify=1"))
        CT.checkTrue("release and debug require both", binary.contains("[ \"$music\" = 1 ] && [ \"$spotify\" = 1 ]") && count("[ \"$music\" = 1 ] && [ \"$spotify\" = 1 ]", in: binary) == 2)
        CT.checkTrue("the App Store build requires neither", binary.contains("[ \"$music\" = 0 ] && [ \"$spotify\" = 0 ]"))
        CT.checkTrue("it looks for the cover fetch's marker", binary.contains("has NM_MUSIC_ARTWORK_FETCH && musicart=1"))
        CT.check("release and debug require it", count("[ \"$musicart\" = 1 ] ||", in: binary), 2)
        CT.checkTrue("the App Store build must not have it", binary.contains("[ \"$musicart\" = 0 ] ||"))
        CT.checkTrue("the marker is kept alive in the loader", source("MusicArtworkLoader.swift").contains("session.sessionDescription = Self.marker"))
        CT.checkTrue("it looks for the Music view's marker (option D)", binary.contains("has NM_MUSIC_VIEW_IN_TOP_BAR && musicview=1"))
        CT.check("release and debug require it", count("[ \"$musicview\" = 1 ] ||", in: binary), 2)
        CT.checkTrue("the App Store build must not have it", binary.contains("[ \"$musicview\" = 0 ] ||"))

        CT.section("reopening after a fold (owner's ruling, 2026-11-06): the reopen rule is called once, inside the GitHub build, from defaultView()")
        let w = source("IslandWindowController.swift")
        let reopenNeedle = "MusicViewRules.reopensOnMusicView("
        CT.check("the reopen rule is called exactly once in the controller", count(reopenNeedle, in: w), 1)
        if let call = w.range(of: reopenNeedle) {
            let before = w[..<call.lowerBound]
            let open = before.range(of: "#if !APPSTORE", options: .backwards)
            let close = before.range(of: "#endif", options: .backwards)
            CT.checkTrue("the call sits inside an #if !APPSTORE region (no #endif between the region's start and the call)", open != nil && (close == nil || close!.lowerBound < open!.lowerBound))
        } else {
            CT.checkTrue("the reopen rule call is found", false)
        }
        CT.checkTrue("defaultView() body: the queue's front first, then the GitHub-only Music branch, then the original return verbatim (App Store text unchanged)", w.contains("func defaultView() -> IslandView {\n        if let front = state.requests.front { return front.kind == .question ? .question : .approval }\n        #if !APPSTORE\n        // Folded on the Music view while an app still runs: reopen on it (owner's ruling, 2026-11-06). An open island is never moved (mode != .expanded).\n        if state.view == .music && state.mode != .expanded, MusicViewRules.reopensOnMusicView(look: MusicController.shared.noteLook(playing: state.musicPlaying)) { return .music }\n        #endif\n        return state.tasks.isEmpty ? .empty : .overview\n    }\n\n    func baseMode() -> IslandMode {"))
        let approvalAt = w.range(of: "if let front = state.requests.front { return front.kind == .question ? .question : .approval }")?.lowerBound
        let reopenAt = w.range(of: reopenNeedle)?.lowerBound
        CT.checkTrue("the reopen rule's call is after the queue's front early return", approvalAt != nil && reopenAt != nil && approvalAt! < reopenAt!)
        CT.checkTrue("the reopen rule reads the controller's note look (noteLook), never a timer", w.contains("MusicController.shared.noteLook(playing: state.musicPlaying)"))
        CT.check("the three note-look call sites use noteLook: the reopen rule's, the top bar's and the host's", count("noteLook(playing: state.musicPlaying)", in: w) + count("noteLook(playing: state.musicPlaying)", in: host), 3)
        CT.check("the long noteLook expression is gone from the reopen rule and the views: only the controller's helper calls it", count("MusicViewRules.noteLook(running:", in: w) + count("MusicViewRules.noteLook(running:", in: host), 1)

        CT.finish()
    }
}

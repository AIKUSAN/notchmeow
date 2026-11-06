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
//   8. the pill (134 pt) while Spotify plays, not hovered (unchanged by option C);
//   9 to 13. the Music view's card (option D, 620 × 140, MusicViewContent): row 1's track, row 2's track, idle after Spotify ("Last played in Spotify"),
//      idle after a fresh launch (no line), Spotify's Automation refused; the cat's place dashed where the island puts it;
//   14. the note in the top bar beside a folder tab: hidden (dashed place), plain, playing in Spotify, playing in Apple Music, selected while Spotify plays.
// Rows 1 to 7 are MusicCardContent drawn from plain values in a 322 × 98 card, with the cat's slot dashed and the ↗ button's spot; row 8 comes through MusicController.receive.
// Nothing is sent to Music or Spotify, and nothing is fetched.
// Row 8's animated pill cat and the clock-driven digits and bar fills of rows with a running clock vary from run to run.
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
            face: .track(.spotify), title: "Lantern Light", subtitle: MusicCardRules.subtitle(artist: "Juniper Vale", album: "Northbound"),
            playing: true, clock: MusicClock(anchor: 72, at: now, playing: true, duration: 223), shuffle: true, repeatMode: .off, volume: 62, cover: sampleCover())
        let blueHour = MusicCardModel(
            face: .track(.appleMusic), title: "Blue Hour", subtitle: MusicCardRules.subtitle(artist: "Marisol Reyes", album: "Tidewater"),
            playing: false, clock: MusicClock(anchor: 41, at: now, playing: false, duration: 245), shuffle: false, repeatMode: .one, volume: 40)
        let firstRead = MusicCardModel(
            face: .track(.spotify), title: "Lantern Light", subtitle: MusicCardRules.subtitle(artist: "Juniper Vale", album: nil),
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

        // 9 to 13. The Music view's card (option D), from plain values; 14. the note's looks.
        rows.append(draw(musicView(lantern), scale: scale))
        rows.append(draw(musicView(blueHour), scale: scale))
        rows.append(draw(musicView(MusicCardModel(face: .idle(.spotify), idleLine: MusicViewRules.idleLine(lastShown: .spotify))), scale: scale))
        rows.append(draw(musicView(MusicCardModel(face: .idle(.appleMusic), idleLine: MusicViewRules.idleLine(lastShown: nil))), scale: scale))
        rows.append(draw(musicView(MusicCardModel(face: .denied(.spotify))), scale: scale))
        rows.append(draw(noteLooks(), scale: scale))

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

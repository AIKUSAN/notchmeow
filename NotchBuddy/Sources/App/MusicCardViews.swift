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
                .accessibilityHidden(true)   // the slider's value says "1:17 of 3:24": VoiceOver reads the time once
            MusicSlider(fraction: dragFraction ?? MusicCardRules.fraction(position: position, duration: duration), accent: accent, enabled: canSeek,
                        onChange: { dragFraction = $0 },
                        onCommit: { fraction in
                            onSeek(fraction)
                            dragFraction = nil
                        })
                .frame(height: barHeight)
                .accessibilityRepresentation {
                    // VoiceOver sees a slider: ±5 s from the shown value through the fraction path (only the direction of the request counts); a bar that cannot seek reads its value and offers no change.
                    if canSeek {
                        Slider(value: Binding(get: { shown }, set: { new in
                            if let t = MusicCardRules.adjusted(shown, requested: new, step: MusicCardRules.seekStep, in: 0...(duration ?? 1)) { onSeek(t / (duration ?? 1)) }
                        }), in: 0...(duration ?? 1))
                            .accessibilityLabel("Playback position")
                            .accessibilityValue(Text(MusicCardRules.positionValue(position: shown, duration: duration)))
                    } else {
                        Slider(value: .constant(0), in: 0...1)
                            .disabled(true)
                            .accessibilityLabel("Playback position")
                            .accessibilityValue(Text(MusicCardRules.positionValue(position: shown, duration: duration)))
                    }
                }
            Text(MusicCardRules.remaining(position: shown, duration: duration))
                .frame(minWidth: 28, alignment: .leading)
                .accessibilityHidden(true)   // read once, in the slider's value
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
                .accessibilityHidden(true)
            MusicSlider(fraction: Double(v) / 100, accent: accent, enabled: volume != nil,
                        onChange: { onChange(MusicCardRules.volume(fraction: $0), false) },
                        onCommit: { onChange(MusicCardRules.volume(fraction: $0), true) })
                .frame(width: width, height: 10)
                .accessibilityRepresentation {
                    // VoiceOver sees a slider: ±10 from the shown value through onChange's final path (only the direction of the request counts); off until a read has said what the volume is.
                    Slider(value: Binding(get: { Double(v) }, set: { new in
                        if volume != nil, let t = MusicCardRules.adjusted(Double(v), requested: new, step: Double(MusicCardRules.volumeStep), in: 0...100) {
                            onChange(Int(t.rounded()), true)
                        }
                    }), in: 0...100)
                        .disabled(volume == nil)
                        .accessibilityLabel("Volume")
                        .accessibilityValue(Text(verbatim: "\(v)%"))
                }
        }
        .help(Text(verbatim: "Volume \(v)%"))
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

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

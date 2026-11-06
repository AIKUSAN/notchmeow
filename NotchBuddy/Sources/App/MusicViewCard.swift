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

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

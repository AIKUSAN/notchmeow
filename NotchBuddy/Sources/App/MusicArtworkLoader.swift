#if !APPSTORE
import Foundation
import CoreGraphics
import ImageIO

/// A decoded cover, at most MusicArtworkRule.thumbnailPixels a side. A CGImage never changes once made, so it may cross from the loader to the main actor.
struct MusicCover: @unchecked Sendable {
    let image: CGImage
}

/// The music card's covers (option C). A Spotify cover is the one network call music makes (owner's rule, 2026-11-05): https on Spotify's image servers only
/// (MusicArtworkRule.allowedURL, checked before the request and again on the response), through an ephemeral session with no cookies, no credentials and no cache,
/// no redirect followed, at most MusicArtworkRule.maxBytes within MusicArtworkRule.timeout. Apple Music's cover arrives as bytes from the app's own script.
/// Both are decoded here, off the main actor, into a small thumbnail. Nothing is logged, stored on disk or sent anywhere else.
actor MusicArtworkLoader {
    static let shared = MusicArtworkLoader()
    /// scripts/check-app-binary.sh looks for this marker: the GitHub build has it, the App Store build does not.
    static let marker = "NM_MUSIC_ARTWORK_FETCH"

    private static let noRedirect = MusicArtworkNoRedirect()
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = MusicArtworkRule.timeout
        config.timeoutIntervalForResource = MusicArtworkRule.timeout
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 2
        session = URLSession(configuration: config, delegate: Self.noRedirect, delegateQueue: nil)
        session.sessionDescription = Self.marker
    }

    /// The cover at the address Spotify's script gave, or nil: a refused address is never requested.
    func spotifyCover(_ address: String) async -> MusicCover? {
        guard let url = MusicArtworkRule.allowedURL(address) else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: MusicArtworkRule.timeout)
        request.httpShouldHandleCookies = false
        guard let (stream, response) = try? await session.bytes(for: request, delegate: Self.noRedirect),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              MusicArtworkRule.allowedURL(http.url?.absoluteString ?? "") != nil,
              http.expectedContentLength <= Int64(MusicArtworkRule.maxBytes) else { return nil }
        var bytes = Data()
        do {
            for try await byte in stream {
                bytes.append(byte)
                if bytes.count > MusicArtworkRule.maxBytes {
                    stream.task.cancel()
                    return nil
                }
            }
        } catch {
            return nil
        }
        return Self.thumbnail(bytes)
    }

    /// Apple Music's artwork bytes, decoded off the main actor.
    func decode(_ bytes: Data) -> MusicCover? { Self.thumbnail(bytes) }

    /// A small thumbnail through ImageIO, or nil for empty, oversized or unreadable bytes.
    nonisolated static func thumbnail(_ bytes: Data) -> MusicCover? {
        guard !bytes.isEmpty, bytes.count <= MusicArtworkRule.maxLocalBytes,
              let source = CGImageSourceCreateWithData(bytes as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: MusicArtworkRule.thumbnailPixels,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return MusicCover(image: image)
    }
}

/// Refuses every redirect: a cover is read from the exact address Spotify's script gave.
final class MusicArtworkNoRedirect: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        nil
    }
}
#endif

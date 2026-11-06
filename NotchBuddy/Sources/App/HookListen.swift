import Foundation

/// What the relay socket's accept loop does after `accept` fails (upstream 16ebb5a, #853). The loop used to end at the first failure, and every hook after it went
/// unanswered until the app was relaunched. Pure: the errno in, the step out.
enum HookListen {
    enum AfterFailedAccept: Equatable, Sendable { case retry, pauseThenRetry, stop }

    /// The pause after a failure that is not transient (a full descriptor table, no buffers), so a lasting one cannot spin the listener's thread.
    static let pauseMicroseconds: UInt32 = 100_000

    /// One streak of paused failures: its first failure is logged, the rest of the streak stays quiet, and a successful accept starts a new streak.
    struct FailureStreak: Sendable {
        private var logged = false

        /// True once per streak, on its first failure.
        mutating func shouldLog() -> Bool {
            guard !logged else { return false }
            logged = true
            return true
        }

        mutating func reset() { logged = false }
    }

    /// An interrupted call or a connection dropped before it was accepted: try again at once. A socket that is gone (closed, not a socket, not listening): stop,
    /// as before. Anything else: pause, then try again.
    static func afterFailedAccept(errno code: Int32) -> AfterFailedAccept {
        switch code {
        case EINTR, ECONNABORTED: return .retry
        case EBADF, EINVAL, ENOTSOCK: return .stop
        default: return .pauseThenRetry
        }
    }
}

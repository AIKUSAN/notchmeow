import Foundation

// The relay listener's rule after a failed accept (HookListen.swift). Run through scripts/test-hook-listen.sh.

@main
enum HookListenTests {
    @MainActor static func main() {
        let after = HookListen.afterFailedAccept
        CT.section("a failed accept never ends the listener unless the socket is gone (upstream #853)")
        CT.check("an interrupted call tries again at once", after(EINTR), .retry)
        CT.check("a connection dropped before accept tries again at once", after(ECONNABORTED), .retry)
        CT.check("a full descriptor table pauses, then tries again", after(EMFILE), .pauseThenRetry)
        CT.check("the system's table too", after(ENFILE), .pauseThenRetry)
        CT.check("no buffers", after(ENOBUFS), .pauseThenRetry)
        CT.check("an error not named pauses, then tries again", after(9999), .pauseThenRetry)
        CT.check("a closed socket stops", after(EBADF), .stop)
        CT.check("a socket not listening stops", after(EINVAL), .stop)
        CT.check("not a socket stops", after(ENOTSOCK), .stop)
        CT.check("the pause is 100 ms", HookListen.pauseMicroseconds, 100_000)
        CT.section("the first failed accept of a streak is logged once; a successful accept starts a new streak")
        var streak = HookListen.FailureStreak()
        CT.check("the first failure of a streak logs", streak.shouldLog(), true)
        CT.check("a second failure in the same streak does not", streak.shouldLog(), false)
        streak.reset()
        CT.check("after a successful accept the next failure logs again", streak.shouldLog(), true)
        CT.finish()
    }
}

import Foundation

// A request card (permission or question) ignores clicks and keys for the first 600 ms it is on screen. It comes to the front under a pointer that was busy with something else, and a click meant
// for that must not land on Allow, Always, Deny or an answer. Foundation only. `ApprovalView` and `QuestionView` each hold a `ClickArm` and wait `window` once per showing of a request
// (one `Task.sleep`: no timer) before their buttons and keys do anything.

enum ApprovalClickGuard {
    /// How long a card's buttons stay shut each time it comes to the front (s).
    static let window: TimeInterval = 0.6

    /// The same, as a duration for `Task.sleep`.
    static var duration: Duration { .milliseconds(Int((window * 1000).rounded())) }

    /// The request a question card guards: one question of one card, so each next question waits the guard out again.
    static func question(card: String, index: Int) -> String { "\(card)#\(index)" }
}

/// Which showing of which request has waited the guard out. The island keeps every view built and only fades the inactive ones, so the wait counts from the moment a card is on screen, not from the moment it is made.
struct ClickArm<Request: Hashable> {
    /// One showing of one request: the card's guard task is keyed on it.
    struct Key: Hashable {
        let request: Request
        let showing: Int
    }

    private var showing = 0
    private var armed: Key?

    /// The showing on screen now; nil while the card is hidden or has no request.
    func key(_ request: Request?, onScreen: Bool) -> Key? { onScreen ? request.map { Key(request: $0, showing: showing) } : nil }
    /// True only once the guard has run out for exactly this showing.
    func takes(_ request: Request?, onScreen: Bool) -> Bool { armed != nil && armed == key(request, onScreen: onScreen) }
    /// The guard ran out for `key`. A key from an earlier showing or another request opens nothing.
    mutating func arm(_ key: Key) { armed = key }
    /// The card left the screen: nothing armed so far counts any more.
    mutating func leave() { showing += 1 }
}

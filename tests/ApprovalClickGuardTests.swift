import Foundation

@main
enum ApprovalClickGuardTests {
    static func main() {
        var passed = 0
        func ok(_ cond: Bool, _ name: String) { precondition(cond, name); passed += 1; print("✓ \(name)") }
        ok(ApprovalClickGuard.window == 0.6, "the guard is 600 ms")
        ok(ApprovalClickGuard.duration == .milliseconds(600), "the sleep is 600 ms")
        ok(ApprovalClickGuard.window > 0.2 && ApprovalClickGuard.window < 1, "long enough to catch a stray click, short enough not to be felt")

        // Every view of the island stays built, so a card's arm counts per showing of a request.
        var arm = ClickArm<String>()
        ok(arm.key("A", onScreen: false) == nil, "a card off screen has nothing to arm")
        ok(arm.key(nil, onScreen: true) == nil, "a card without a request has nothing to arm")
        ok(!arm.takes(nil, onScreen: true), "nothing armed, no request: shut")
        ok(!arm.takes("A", onScreen: true), "a card is shut in its first frame")
        let first = arm.key("A", onScreen: true)!
        arm.arm(first)
        ok(arm.takes("A", onScreen: true), "it takes once the guard has run")
        ok(!arm.takes("A", onScreen: false), "not while it is off screen")
        ok(!arm.takes("B", onScreen: true), "another request is not armed")
        arm.leave()
        ok(!arm.takes("A", onScreen: true), "an arm from an earlier showing does not count")
        ok(arm.key("A", onScreen: true) != first, "the next showing restarts the guard")
        arm.arm(first)
        ok(!arm.takes("A", onScreen: true), "a sleep that ends after the card left arms nothing")
        arm.arm(arm.key("A", onScreen: true)!)
        ok(arm.takes("A", onScreen: true), "the new showing arms in its turn")
        var questions = ClickArm<String>()
        let question0 = ApprovalClickGuard.question(card: "card", index: 0)
        questions.arm(questions.key(question0, onScreen: true)!)
        ok(questions.takes(question0, onScreen: true), "question 0 of a card takes once its guard has run")
        ok(!questions.takes(ApprovalClickGuard.question(card: "card", index: 1), onScreen: true), "question 1 of the same card is not armed")
        print("Approval click guard: \(passed) checks passed")
    }
}

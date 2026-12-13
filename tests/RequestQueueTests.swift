import Foundation

// The request queue on the Mac (B1 + F11, docs/REQUESTS-CONTRACT.md): every case in tests/fixtures/requests/queue-cases.json replayed against RequestQueue,
// and the constants the cases cannot write. Run it through scripts/test-request-queue.sh.

@main
enum RequestQueueTests {
    // MARK: - Reading the JSON (strict: a shape that is not the fixture's shape stops the run)

    static func dict(_ v: Any?) -> [String: Any] {
        guard let d = v as? [String: Any] else { fatalError("not an object: \(String(describing: v))") }
        return d
    }
    static func list(_ v: Any?) -> [Any] {
        guard let a = v as? [Any] else { fatalError("not a list: \(String(describing: v))") }
        return a
    }
    static func text(_ v: Any?) -> String {
        guard let s = v as? String else { fatalError("not text: \(String(describing: v))") }
        return s
    }
    static func number(_ v: Any?) -> Double {
        guard let n = v as? NSNumber else { fatalError("not a number: \(String(describing: v))") }
        return n.doubleValue
    }
    static func flag(_ v: Any?) -> Bool {
        guard let b = v as? Bool else { fatalError("not a boolean: \(String(describing: v))") }
        return b
    }
    /// The text, or nil for JSON null.
    static func optionalText(_ v: Any?) -> String? {
        if v is NSNull { return nil }
        return text(v)
    }
    static func kind(_ v: Any?) -> RequestKind? {
        optionalText(v).map { RequestKind(rawValue: $0)! }
    }

    static func entry(_ d: [String: Any]) -> RequestEntry {
        RequestEntry(id: text(d["id"]), seq: UInt64(number(d["seq"])), kind: RequestKind(rawValue: text(d["kind"]))!,
                     sessionId: text(d["session"]), pillId: text(d["pill"]), tool: text(d["tool"]),
                     inputKey: text(d["inputKey"]), at: number(d["at"]))
    }

    /// An effect as the fixture writes it.
    static func effect(_ d: [String: Any]) -> RequestEffect {
        switch text(d["do"]) {
        case "show": return .show(id: text(d["id"]))
        case "badge": return .badge(pill: text(d["pill"]))
        case "handBack": return .handBack(id: text(d["id"]))
        case "releasePill": return .releasePill(text(d["pill"]))
        case "ledgerAnswered": return .ledgerAnswered(session: text(d["session"]))
        case "overview": return .overview
        case "noteHandled": return .noteHandled(pill: text(d["pill"]))
        case "noteStillWaiting": return .noteStillWaiting(pill: text(d["pill"]))
        default: fatalError("unknown effect: \(d)")
        }
    }

    // MARK: - Replaying a case

    /// What a step produced. `front` and `order` are read after every step; the rest only for the ops that make them.
    struct Got {
        var front: String?
        var order: [String] = []
        var admitted: Bool?
        var effects: [RequestEffect]?
        var resolved: [String]?
        var hold: Bool?
        var pillHeld: Bool?
        var removed: [String]?
        var counts: Bool?
        var onScreen: Bool?
    }

    /// Replays one case and returns its differences, one line each (empty when every expect key matches).
    static func replay(_ c: [String: Any]) -> [String] {
        let cfg = dict(c["config"])
        let life = dict(cfg["lifetimeMs"])
        let config = RequestConfig(maxPerKind: Int(number(cfg["maxPerKind"])), approvalLifetimeMs: number(life["approval"]),
                                   questionLifetimeMs: number(life["question"]), questionsFirst: flag(cfg["questionsFirst"]))
        var q = RequestQueue(config: config)
        var diffs: [String] = []
        for (i, raw) in list(c["steps"]).enumerated() {
            let step = dict(raw)
            let want = dict(step["expect"])
            let at = "step \(i) (\(text(step["op"])))"
            var got = Got()
            switch text(step["op"]) {
            case "admit":
                let r = q.admit(entry(dict(step["entry"])))
                got.admitted = r.admitted
                got.effects = r.effects
            case "leave":
                got.effects = q.leave(list(step["ids"]).map { text($0) }, reason: RequestLeave(rawValue: text(step["reason"]))!)
            case "event":
                let v = q.event(name: text(step["name"]), sessionId: text(step["session"]), pillId: text(step["pill"]),
                                tool: text(step["tool"]), inputKey: text(step["inputKey"]))
                got.resolved = v.resolved
                got.hold = v.hold
                got.pillHeld = v.pillHeld
                got.effects = v.effects
            case "prune":
                let p = q.prune(now: number(step["now"]))
                got.removed = p.removed
                got.effects = p.effects
            case "countsAsWait":
                got.counts = q.countsAsWait(kind(step["kind"])!)
            case "cardOnScreen":
                got.onScreen = RequestQueue.cardOnScreen(front: kind(step["front"]), expanded: flag(step["expanded"]), view: text(step["view"]))
            default:
                diffs.append("\(at): unknown op")
                continue
            }
            got.front = q.front?.id
            got.order = q.entries.map(\.id)
            diffs += compare(at, got, want)
        }
        return diffs
    }

    /// Each key the step's expect names, against what the step produced. A key the step never produces is a difference.
    static func compare(_ at: String, _ got: Got, _ want: [String: Any]) -> [String] {
        var diffs: [String] = []
        func check<V: Equatable>(_ key: String, _ have: V?, _ expected: V) {
            guard let have else {
                diffs.append("\(at) \(key): not produced by this op")
                return
            }
            if have != expected { diffs.append("\(at) \(key): got \(have), want \(expected)") }
        }
        for (key, value) in want {
            switch key {
            case "front":
                let expected = optionalText(value)
                if got.front != expected {
                    diffs.append("\(at) front: got \(String(describing: got.front)), want \(String(describing: expected))")
                }
            case "order": check(key, got.order, list(value).map { text($0) })
            case "admitted": check(key, got.admitted, flag(value))
            case "effects": check(key, got.effects, list(value).map { effect(dict($0)) })
            case "resolved": check(key, got.resolved, list(value).map { text($0) })
            case "hold": check(key, got.hold, flag(value))
            case "pillHeld": check(key, got.pillHeld, flag(value))
            case "removed": check(key, got.removed, list(value).map { text($0) })
            case "counts": check(key, got.counts, flag(value))
            case "onScreen": check(key, got.onScreen, flag(value))
            default: diffs.append("\(at): unknown expect key \(key)")
            }
        }
        return diffs
    }

    // MARK: - A pill's held state across two requests

    /// The real queue and the real holds, played as `HookServer` and `AppState` play them: a request's arrival and its .show or .badge write the card's state on the
    /// pill, another session's event goes through `PillHolds`, and .releasePill shows what was held.
    @MainActor static func heldAcrossTwoRequests() {
        CT.section("a second request on a pill keeps what another session asked while the first card was up (B1 + F11)")
        var queue = RequestQueue()
        var holds = PillHolds<String>()
        var shown = "working", line: String? = nil
        func play(_ effects: [RequestEffect]) {
            for effect in effects {
                switch effect {
                case .show, .badge: shown = "approval"
                case .releasePill(let pill):
                    let held = holds.release(pill)
                    shown = HookOrigin.shownAfterCard(held: held?.state, fallback: "working")
                    if let held { line = held.finalLine }
                default: break
                }
            }
        }
        func request(_ id: String, _ seq: UInt64) {
            shown = "approval"   // at arrival, before the queue
            play(queue.admit(RequestEntry(id: id, seq: seq, kind: .approval, sessionId: "a", pillId: "P", tool: "Bash", inputKey: id, at: 0)).effects)
        }
        request("a1", 1)
        CT.check("another session's Stop passes the gate", queue.event(name: "Stop", sessionId: "b", pillId: "P", tool: "", inputKey: "").resolved, [])
        shown = holds.ask("P", cardWaiting: queue.waiting(onPill: "P"), requested: "finished", current: shown, currentLine: line)
        if !holds.holdLine("P", cardWaiting: queue.waiting(onPill: "P"), "done") { line = "done" }
        CT.check("while the card waits, the pill keeps its look and the line is held", [shown, line ?? "no line"], ["approval", "no line"])
        request("a2", 2)
        play(queue.leave(["a1"], reason: .answered))
        CT.check("the second request takes the screen", [queue.front?.id ?? "", shown], ["a2", "approval"])
        play(queue.leave(["a2"], reason: .answered))
        CT.check("the last card leaves and the pill shows what was held", [shown, line ?? "no line"], ["finished", "done"])
    }

    // MARK: - The run

    @MainActor static func main() {
        CT.section("queue-cases.json: every case replayed against RequestQueue")
        let fixture = CT.fixture("queue-cases.json", dir: "requests")
        let cases = list(fixture["cases"]).map { dict($0) }
        CT.check("the fixture is version 1", number(fixture["version"]), 1)
        CT.check("31 cases", cases.count, 31)
        for c in cases {
            CT.checkRows(text(c["name"]), replay(c))
        }

        heldAcrossTwoRequests()

        CT.section("the Mac's constants")
        let mac = RequestConfig.mac
        CT.check("the Mac's lifetimes", [mac.approvalLifetimeMs, mac.questionLifetimeMs], [115_000, 120_000])
        CT.check("the cap", mac.maxPerKind, 16)
        CT.checkTrue("questions go first by default (owner decision 1)", mac.questionsFirst)
        let constants = dict(fixture["constants"])
        let macLife = dict(dict(constants["lifetimeMs"])["mac"])
        CT.check("the constants match queue-cases.json",
                 [mac.approvalLifetimeMs, mac.questionLifetimeMs, Double(mac.maxPerKind)],
                 [number(macLife["approval"]), number(macLife["question"]), number(constants["maxPerKind"])])
        CT.finish()
    }
}

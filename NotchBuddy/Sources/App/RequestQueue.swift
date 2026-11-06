import Foundation

// The request queue on the Mac (B1 + F11, docs/REQUESTS-CONTRACT.md): a permission or question request that arrives while a card is already on screen waits in line
// instead of replacing it. Pure Foundation: the caller feeds the clock (`prune(now:)`), and a hook event's verdict comes from HookOrigin.pendingVerdict.
// Tested by scripts/test-request-queue.sh against tests/fixtures/requests/queue-cases.json; tests/fixtures/requests/reference.py decides when they disagree.

enum RequestKind: String, Sendable, Equatable { case approval, question }

enum RequestLeave: String, Sendable { case answered, handedOff, timedOut }

struct RequestEntry: Sendable, Equatable {
    let id: String
    let seq: UInt64          // receipt number: the queue keeps this order, ties broken by id
    let kind: RequestKind
    let sessionId: String
    let pillId: String
    let tool: String         // "AskUserQuestion" for a question
    let inputKey: String     // "" for a question
    let at: Double           // ms, wall clock at receipt
}

enum RequestEffect: Sendable, Equatable {
    case show(id: String)
    case badge(pill: String)
    case handBack(id: String)
    case releasePill(String)
    case ledgerAnswered(session: String)
    case overview
    case noteHandled(pill: String)        // the removed front's pill: the card note says it was handled in the terminal
    case noteStillWaiting(pill: String)   // the removed front's pill: the card note says it is still waiting
}

struct RequestConfig: Sendable, Equatable {
    var maxPerKind = 16
    var approvalLifetimeMs: Double
    var questionLifetimeMs: Double
    var questionsFirst = true   // owner decision 1

    static let mac = RequestConfig(approvalLifetimeMs: 115_000, questionLifetimeMs: 120_000)
}

struct RequestEventVerdict: Sendable, Equatable {
    let resolved: [String]
    let hold: Bool
    let pillHeld: Bool
    let effects: [RequestEffect]
}

struct RequestQueue: Sendable, Equatable {
    let config: RequestConfig
    private(set) var entries: [RequestEntry]

    init(config: RequestConfig = .mac) {
        self.config = config
        self.entries = []
    }

    // MARK: - Queries

    /// The card that shows: the lowest-seq question when questions go first, else the lowest-seq entry.
    var front: RequestEntry? {
        if config.questionsFirst, let question = entries.first(where: { $0.kind == .question }) { return question }
        return entries.first
    }

    var isEmpty: Bool { entries.isEmpty }

    func first(_ kind: RequestKind) -> RequestEntry? { entries.first { $0.kind == kind } }

    func contains(_ id: String) -> Bool { entries.contains { $0.id == id } }

    func admits(_ kind: RequestKind) -> Bool { entries.filter { $0.kind == kind }.count < config.maxPerKind }

    /// A request handed back past the cap is never fed to Projects as a wait, so this is the same rule as `admits`.
    func countsAsWait(_ kind: RequestKind) -> Bool { admits(kind) }

    func waiting(onPill pill: String, kind: RequestKind? = nil) -> Bool {
        entries.contains { $0.pillId == pill && (kind == nil || $0.kind == kind) }
    }

    /// A card is on screen when the island is open on the view that shows the front request.
    static func cardOnScreen(front: RequestKind?, expanded: Bool, view: String) -> Bool {
        guard expanded, let front else { return false }
        return view == front.rawValue
    }

    // MARK: - Changes

    mutating func admit(_ entry: RequestEntry) -> (admitted: Bool, effects: [RequestEffect]) {
        guard admits(entry.kind) else { return (false, [.handBack(id: entry.id)]) }
        let before = front
        entries.append(entry)
        entries.sort { ($0.seq, $0.id) < ($1.seq, $1.id) }
        guard let shown = front, shown.id != before?.id else { return (true, [.badge(pill: entry.pillId)]) }
        return (true, [.show(id: shown.id)])
    }

    mutating func leave(_ ids: [String], reason: RequestLeave) -> [RequestEffect] {
        remove(ids, reason: reason).effects
    }

    /// A hook event on this pill and session: the entries it resolves leave as handed off. An approval that stays on hold is kept (questions never hold).
    mutating func event(name: String, sessionId: String, pillId: String, tool: String, inputKey: String) -> RequestEventVerdict {
        let resolving = entries.filter { entry in
            entry.pillId == pillId && entry.sessionId == sessionId
                && HookOrigin.pendingVerdict(eventName: name, sameSession: true, sameTool: entry.tool == tool,
                                             sameInput: entry.kind == .question || entry.inputKey == inputKey) == .resolves
        }.map(\.id)
        let (removed, effects) = remove(resolving, reason: .handedOff)
        let hold = removed.isEmpty && entries.contains {
            $0.kind == .approval && $0.pillId == pillId && $0.sessionId == sessionId
        }
        return RequestEventVerdict(resolved: removed.map(\.id), hold: hold, pillHeld: waiting(onPill: pillId), effects: effects)
    }

    /// Entries whose lifetime has run out leave as timed out. A request that is `lifetime` old exactly is expired.
    mutating func prune(now: Double) -> (removed: [String], effects: [RequestEffect]) {
        let expired = entries.filter { now - $0.at >= lifetime(of: $0.kind) }.map(\.id)
        let (removed, effects) = remove(expired, reason: .timedOut)
        return (removed.map(\.id), effects)
    }

    private func lifetime(of kind: RequestKind) -> Double {
        kind == .approval ? config.approvalLifetimeMs : config.questionLifetimeMs
    }

    /// Removes the entries with these ids and returns them with the effects, in the contract's order: releasePill, ledgerAnswered, then the front's effect.
    private mutating func remove(_ ids: [String], reason: RequestLeave) -> (removed: [RequestEntry], effects: [RequestEffect]) {
        let old = front
        let wanted = Set(ids)
        let removed = entries.filter { wanted.contains($0.id) }
        guard !removed.isEmpty else { return ([], []) }
        let gone = Set(removed.map(\.id))
        entries.removeAll { gone.contains($0.id) }

        var effects: [RequestEffect] = []
        var released: Set<String> = []
        for entry in removed where !released.contains(entry.pillId) && !waiting(onPill: entry.pillId) {
            released.insert(entry.pillId)
            effects.append(.releasePill(entry.pillId))
        }
        if reason == .answered, removed.count == 1, removed[0].kind == .approval,
           !entries.contains(where: { $0.kind == .approval && $0.sessionId == removed[0].sessionId }) {
            effects.append(.ledgerAnswered(session: removed[0].sessionId))
        }
        if let old, gone.contains(old.id) {
            if let next = front {
                effects.append(.show(id: next.id))
            } else if old.kind == .question || reason == .answered {
                effects.append(.overview)
            } else if reason == .handedOff {
                effects.append(.noteHandled(pill: old.pillId))
            } else {
                effects.append(.noteStillWaiting(pill: old.pillId))
            }
        }
        return (removed, effects)
    }
}

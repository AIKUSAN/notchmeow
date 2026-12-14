# B1 + F11: One permission-and-question queue: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Permission requests and questions from agent hooks wait in one first-in-first-out queue, on both apps. A new request never displaces or loses an older card (B1). A waiting question stays queued while the user switches island views. An approval card pushed aside by a question comes back after the question, and questions stay where they are (F11).

**Source.** `.claude/archive/coucou-update-2026-11-04.md`, row F11 (line 43), row B1 (line 61) and Recommendation 4 (line 86). The design is NotchMeow's own and is built from our code. No upstream code was read.

**Architecture.**
- **The rule.** One pure reducer, `RequestQueue`, written in Foundation-only Swift (`NotchBuddy/Sources/App/RequestQueue.swift`) and in plain TypeScript (`windows/src/core/requestqueue.ts`).
  - It holds value data only: id, receipt sequence, kind, session, pill, tool, input key and arrival time.
  - Each operation returns the new queue plus a list of **effects** (`show`, `badge`, `handBack`, `releasePill`, `ledgerAnswered`, `overview`, `noteHandled`, `noteStillWaiting`). The app carries those effects out.
  - Both ports replay one set of shared cases, `tests/fixtures/requests/`. The cases are written by `build_cases.py`, and `reference.py` decides when a port and a case disagree (the shelf and link contract layout).
- **The app sides stay thin.**
  - The Mac's `HookServer` keeps a `[id: (fd, DispatchSource)]` map next to the queue. Every queue mutation runs on the main actor, as today.
  - `AppState.pendingApproval` and `AppState.pendingQuestion` stay, as **mirrors** of the oldest approval and the oldest question. They are written in one function, `publishRequests()`, so the ~25 readers that already exist keep working unchanged.
  - Windows and Linux keep Rust's per-request channel (`pipe.rs` already holds any number of requests). The page acks each request when it enters the queue.
- **No new actor, no timer of its own, no polling.**
  - Each request keeps the one one-shot deadline it has today, armed at arrival: Mac approval 115 s, Mac question 120 s, Windows 110 s.
  - The queue also drops a request whose time has passed whenever it is touched (`prune(now:)`).

**Tech stack:**
- Swift 6 (`swiftc` test programs and the app)
- Python 3 (the reference and case builder; standard library only)
- Node (`node --test`, `--experimental-strip-types`)
- TypeScript (the Tauri page)
- Bash

Rust gets two comment lines only, and no cargo run.

**Base.** Make a new branch `b1/request-queue` in a git worktree from `main`. This plan was dry-run against `main` at **`2cb10adf`**: every **Find** block below was checked by script to occur exactly once in its file at that commit. **If a Find block no longer occurs exactly once, stop and report; do not guess.** Line numbers are those of `2cb10adf`.
- The dry-run checked 47 Find blocks and 22 pin anchors (Tasks 5.8 and 6.11), and every one occurs exactly once.
- There is one deliberate exception: the Projects feed line in `windows/scripts/cat-tests/focus-wiring.test.mjs` occurs twice (lines 100 and 102), and both lines change.

---

## Owner decisions (all six decided 2026-11-06: as recommended)

The tasks are written for the recommended answers, so the plan can be built as soon as these are answered. A different answer changes only the tasks named.

1. **Does a question that arrives while an approval card is on screen take the screen (the approval comes back after the question), or wait its turn in strict arrival order?**
   - **Decided 2026-11-06: as recommended.**
   - Recommended: **it takes the screen**, as F11 describes. The approval stays first among the approvals. When it comes back, its 600 ms click guard starts again.
   - The answer is one flag, `questionsFirst` (default `true`). "Strict order" sets it `false` and adds nothing.
   - Tasks: 1, 2, 3 (the flag's default and the cases), 4.
2. **Show a "1 of N" counter on the card when more requests wait?**
   - **Decided 2026-11-06: as recommended.**
   - Recommended: **no new element in this plan.** Shipped cards are not restyled. The pill's approval badge, the Projects waiting count and the island staying open already say that something waits.
   - If yes, a follow-up task adds `"\(i)/\(n)"` in the question card's existing grey 10 pt counter style (`IslandViewContent.swift:546-549`), with a render for the owner.
   - Tasks: none (a yes adds one task after Task 6).
3. **Does a request that goes to the back of the queue play the approval sound when it arrives?**
   - **Decided 2026-11-06: as recommended.**
   - Recommended: **yes, once on arrival**, as every request does today. Moving up to the front plays nothing.
   - Tasks: 4, 6.
4. **How many requests may wait per kind, and what happens past that?**
   - **Decided 2026-11-06: as recommended.** Owner's addition: a request handed back past the cap does **not** count as a Projects wait (Tasks 1, 5, 6).
   - Recommended: **16 approvals and 16 questions.** That matches projects-core's `PENDING_MAX` of 16 per session.
   - The request past the cap (the **newest**) is handed back at once: "ask" on the Mac, a decline on Windows and Linux. An older card is never dropped to make room.
   - Tasks: 1 to 6.
5. **A Projects row click for a session whose request is queued but not at the front: what does it do?**
   - **Decided 2026-11-06: as recommended.**
   - Recommended: **as today.** It brings that session's app forward, so the user can answer there.
   - The order changes only by arrival and resolution, never by a click. A row whose session owns the front card opens that card, as today.
   - Tasks: 5 (Mac), 6 (Windows).
6. **When the card on screen leaves without a click (handled in the terminal, or timed out) and another request waits, is the "Handled in …" / "Still waiting in …" note shown first?**
   - **Decided 2026-11-06: as recommended.**
   - Recommended: **no.** The next card shows at once and the note is skipped. The note shows only when nothing else waits, as today.
   - Tasks: 1, 4.

---

## Global constraints (every task)

- **Clicks.** Every allow, deny, always or answer comes only from an explicit click on the card. `ApprovalClickGuard` (600 ms, Mac) and `windows/src/views/clickguard.ts` apply to every card that comes to the front, including an approval that comes back after a question.
- **Never block a hook.** No hook waits longer than today:
  - A request leaves the queue at its existing deadline, counted **from arrival**. A request that waited 100 s behind another card shows with 15 s left (Mac), and then leaves.
  - A request past the cap, a stepped-back request, a tagged agent's request and a paused island are answered at once, as today.
- **No auto-answer.** A timeout or hang-up never sends allow.
  - On the Mac, an approval leaving without a click gets no line (the closed connection is the answer), and a question gets `{"permissionDecision":"ask"}`, as today.
  - On Windows and Linux, an expiry sends nothing, and a session end or overflow sends a decline.
- **No timer of its own, no polling.** The per-request one-shots are the ones that exist today, re-armed per request and never per front change. Nothing reads the frontmost app again when a queued request reaches the front: focus-aware step-back is decided **once, at arrival**.
- **No restyle.** No shipped view changes its look.
- **Frozen IDs.** Pill IDs, `nm-hook`, `nm.sock`, `notchmeow-hook`, `nm_kind` and `nm_agent` are unchanged.
- **0 % CPU when hidden.** Nothing new runs while the queue is empty.
- **Privacy.** The queue holds no command, prompt, path or answer. `tool` and `inputKey` (the sorted-keys JSON already used by the gate) stay in memory, never in a log. `nbLog` lines stay as they are.
- **Mac ≥ Windows.**
  - The Mac gets the approval queue, the question queue, F11 and the event gate over every queued item.
  - Windows and Linux get the approval queue. They have no question card and no `--ask` hook (`windows/README.md`), so F11's question part does not apply there.
- **Before every commit**, run `git rev-parse --show-toplevel` (it must be this worktree) and `git branch --show-current` (it must be `b1/request-queue`). Commit only when the owner asks, using `git commit -F <file>` with the model's trailer. Never push.

## Models (CLAUDE.md "Working with AI agents")

- **Controlling session:** Sonnet 5.5, high (trigger 5: both apps, a shared contract, a concurrency change).
- **Task 1 (contract), Task 2 (Swift port), Task 3 (TS port), Task 5 (Mac readers and pins):** Haiku 5.5, high (`nm-implementer`).
- **Task 4 (Mac HookServer rewiring):** Sonnet 5.5, high (`nm-implementer-deep`), trigger 1. This task designs the per-item lifecycle of fds and `DispatchSource`s on the main actor, the receipt sequence taken off the main actor before the hop, and the gate over every queued item.
- **Task 6 (Windows/Linux page):** Sonnet 5.5, high (`nm-implementer-deep`), trigger 1. The receipt order must hold across `takeHook`'s 300 ms `foreground_app` await, and the 800 ms Rust ack must be sent at enqueue.
- **Task 7 (docs):** Haiku 5.5, medium (`nm-implementer-light`).
- **Reviews:**
  - Every task gets an `nm-reviewer` pass (Haiku 5.5, high).
  - Task 8 is the whole-branch review: `nm-reviewer-deep` (Sonnet 5.5, high, trigger 4) plus `security-review`, because this is permission handling.
- **Skills:**
  - Coding agents load `ponytail:ponytail`, `superpowers:test-driven-development`, `superpowers:verification-before-completion`, `karpathy-guidelines`, `incremental-implementation` and `doubt-driven-development`. Tasks 4 and 6 also load `superpowers:systematic-debugging`.
  - Reviewers load `ponytail:ponytail-review` and `code-review-and-quality`.

## Review Focus

The five failure modes most likely to reach a user. Each one has a pinned test in the task named.

1. **Two parallel requests from one session; the user answers the first.**
   - The second shows with a fresh 600 ms guard.
   - The Sidekick ledger still counts the session as waiting (no `ledgerAnswered` while a same-session approval remains).
   - Pinned by the case `same-session-pair-answer-first` (Task 1) and `RequestQueueWiringTests` "the guard restarts" (Task 5).
2. **A question arrives while the pointer is over Allow.**
   - The approval is pushed aside, not answered.
   - When the approval comes back, its 600 ms guard runs again. The island keeps every view built and fades the inactive ones, so `ApprovalView` is NOT rebuilt (amended 2026-12-13, Task 4 review): `IslandViewContent` passes each request card `front: state.view == .approval` / `.question`, and the guard's `.task(id:)` is keyed on the request and `front`, so it restarts each time the card comes to the front and its buttons stay shut while it is hidden. The question card gets the same guard on its answers (`ApprovalClickGuard.duration`), and its keys answer only while it is in front and past its guard.
   - Pinned by the cases `question-pushes-approval-aside` and `approval-returns-after-question` (Task 1), the `ClickArm` checks of `tests/ApprovalClickGuardTests.swift`, and the wiring pins on `.task(id: arm.key(approval?.token, onScreen: front && state.mode == .expanded)) {` and `.task(id: arm.key(cardRequest, onScreen: front && state.mode == .expanded)) {` (`scripts/test-u1-wiring.sh`; Task 5). Each question of a card waits again: the question card guards one question, not one card, through `private var cardRequest: String? { question == nil ? nil : ApprovalClickGuard.question(card: state.questionCardId, index: questionIndex) }`.
3. **A queued (not shown) request is answered in the terminal.**
   - Its connection closes, it leaves silently, and the card on screen stays.
   - Pinned by the case `queued-hangup-is-silent` (Task 1). In Task 4, the source's event handler calls `leaveRequests([id], reason: .handedOff)` keyed by id, not by fd.
4. **A request queued for most of its life.**
   - It expires at its deadline from arrival, the next request shows, and no note appears.
   - Pinned by the cases `queued-expiry-is-silent` and `front-expiry-shows-next` (Task 1), and the wiring pin that the 115 s and 120 s one-shots call `expireRequest(id)` (Task 5).
5. **The user switches to Shelf, Music or Projects, or folds the island, while a question waits (F11).**
   - The question is not handed back.
   - Reopening the island, ⌃⌥ go-to-alert, or the session's Projects row brings it back.
   - Pinned by `RequestQueueWiringTests` "QuestionView no longer releases on disappear" and "defaultView reads the queue's front" (Task 5).

---

## The rule (what Tasks 1 to 3 build)

**Entry.**
- Fields: `id` (string), `seq` (receipt number, an integer), `kind` (`approval` | `question`), `session`, `pill`, `tool` (`"AskUserQuestion"` for a question), `inputKey` (`""` for a question), `at` (ms, wall clock at receipt).
- Entries are kept sorted by `seq`; ties are broken by `id`.

**Config.**
- `maxPerKind` 16.
- `lifetimeMs.approval`: 115000 on the Mac, 110000 on Windows and Linux.
- `lifetimeMs.question`: 120000.
- `questionsFirst`: `true` (decision 1).

**Front** (the card that shows):
- With `questionsFirst`, the lowest-`seq` question, else the lowest-`seq` approval.
- Without it, the lowest-`seq` entry.

**`admit(entry)`.**
- If the kind already has `maxPerKind` entries, the entry is not added. Result `admitted: false`, effects `[handBack(id)]`.
- Otherwise the entry is inserted in `seq` order, with these effects:
  - If the front changed, `[show(newFront.id)]`. This covers a question pushing an approval aside, and a late-received older request.
  - If the front did not change, `[badge(entry.pill)]`.

**`leave(ids, reason)`.** `reason` is `answered`, `handedOff` or `timedOut`. Ids not in the queue are ignored. The ids are removed, then the effects come in this order:
1. `releasePill(p)` for each pill that now has no entry, in the order of the removed entries.
2. `ledgerAnswered(session)` only when `reason == answered`, the one removed entry is an approval, and no approval of the same session remains.
3. If the old front was removed:
   - If the queue is not empty, `show(newFront.id)` (decision 6: no note).
   - If it is empty and the old front was a question, `overview`.
   - If it is empty and the old front was an approval: `answered` gives `overview`, `handedOff` gives `noteHandled`, `timedOut` gives `noteStillWaiting`.
   - If the old front was not removed, no screen effect.

**`event(name, session, pill, tool, inputKey)`** (the Mac's gate).
- For every entry with the same `pill` and `session`, compute `HookOrigin.pendingVerdict(eventName: name, sameSession: true, sameTool: entry.tool == tool, sameInput: entry.kind == question || entry.inputKey == inputKey)`.
- Entries whose verdict is `.resolves` leave with `handedOff`.
- Result:
  - `resolved`: the removed ids, in `seq` order.
  - `hold`: `resolved` is empty and an **approval** of that pill and session remains. Questions never hold an event, as today.
  - `pillHeld`: an entry of that pill remains.
  - `effects`: those of the leave.
- An event of another pill or session changes nothing (`resolved: []`, `hold: false`, `pillHeld` computed).

**`prune(now)`.** Every entry with `now - at >= lifetimeMs[kind]` leaves with `timedOut`. Result: the removed ids plus the leave's effects.

**`cardOnScreen(front, expanded, view)`** (static).
- `expanded && front != nil && view == front`, where `view` is the island view's name.
- This is the Sidekick waiting nudge's `ownCard`: the nudge waits while **any** request card is on screen, and may show once the user has switched away from a waiting card.

**`waiting(pill, kind?)`.** An entry of that pill, optionally of that kind, remains.

**`admits(kind)`.** The kind has fewer than `maxPerKind` entries.

**`countsAsWait(kind)`** (owner, 2026-11-06). Whether a new request of this kind may be fed to Projects as a wait. It equals `admits(kind)`. A request handed back past the cap is never fed to Projects, so it never counts as waiting. A stepped-back request is not a queue request and is fed as today (an in-app wait).

**Projects (not in the queue).** Projects' waiting count is the number of **sessions** with a live ask, and a card ask lives for 120 s (approval) or 130 s (question) **from arrival** (`shared/projects-core.js` `liveAsk`). A queued request is fed to Projects at arrival, like any request, so Projects needs no change. Task 1 pins this invariant with a check against `projects-core.js`.

---

## Task 0: Worktree and base

- [ ] From the repo root: `git worktree add .claude/worktrees/b1 -b b1/request-queue main`. Work only inside `.claude/worktrees/b1`.
- [ ] Run `git log --oneline -1` and record the base hash in the ledger. If it is not `2cb10adf`, run the dry-run script (Task 8, step 8.0) before Task 1 and report every Find block that no longer occurs exactly once.
- [ ] Run `cd NotchBuddy && xcodegen`. The project picks up `Sources/App/` by folder, so `project.yml` needs no change.

## Task 1: The contract (`tests/fixtures/requests/`)

**Files:**
- Create: `tests/fixtures/requests/reference.py`, `tests/fixtures/requests/build_cases.py`, `tests/fixtures/requests/queue-cases.json` (written by `build_cases.py`), `tests/fixtures/requests/projects_check.mjs`, `docs/REQUESTS-CONTRACT.md`, `scripts/test-request-queue-contract.sh`.
- Modify: `.github/workflows/build.yml` (one step).

**Interfaces.** Produces the case file both ports replay. Its shape:

```json
{
  "version": 1,
  "constants": { "maxPerKind": 16, "lifetimeMs": { "mac": { "approval": 115000, "question": 120000 }, "tauri": { "approval": 110000, "question": 120000 } } },
  "cases": [
    {
      "name": "question-pushes-approval-aside",
      "config": { "maxPerKind": 16, "lifetimeMs": { "approval": 115000, "question": 120000 }, "questionsFirst": true },
      "steps": [
        { "op": "admit", "entry": { "id": "a1", "seq": 1, "kind": "approval", "session": "s1", "pill": "integration_claude", "tool": "Bash", "inputKey": "k1", "at": 0 },
          "expect": { "admitted": true, "front": "a1", "order": ["a1"], "effects": [{ "do": "show", "id": "a1" }] } },
        { "op": "admit", "entry": { "id": "q1", "seq": 2, "kind": "question", "session": "s2", "pill": "integration_claude", "tool": "AskUserQuestion", "inputKey": "", "at": 1000 },
          "expect": { "admitted": true, "front": "q1", "order": ["a1", "q1"], "effects": [{ "do": "show", "id": "q1" }] } }
      ]
    }
  ]
}
```

- Every step's `expect` carries `front` (an id or `null`) and `order` (the ids in `seq` order).
- The other `expect` keys by op:
  - `admit`: `admitted`, `effects`
  - `leave`: `effects`
  - `event`: `resolved`, `hold`, `pillHeld`, `effects`
  - `prune`: `removed`, `effects`
  - `cardOnScreen`: `onScreen` (that op has `front`, `expanded` and `view` instead of an entry)
  - `countsAsWait`: `counts` (that op has `kind`)
- Effects are `{"do": "show"|"badge"|"handBack"|"releasePill"|"ledgerAnswered"|"overview"|"noteHandled"|"noteStillWaiting", "id"?, "pill"?, "session"?}`.

- [ ] **1.1 Write `reference.py`.**
  - It is a class `RequestQueue(config)` with `admit`, `leave`, `event`, `prune`, `front`, `order`, `waiting`, `admits` and a static `card_on_screen`, exactly as **The rule** says.
  - `pending_verdict(event, same_session, same_tool, same_input)` is a transcription of `HookOrigin.pendingVerdict` (`NotchBuddy/Sources/App/HookOrigin.swift:144-151`).
  - Run as a script, it loads `queue-cases.json`, replays every case, prints `ok <name>` per case, and exits 1 on the first mismatch, printing the step index and both values.
- [ ] **1.2 Write `build_cases.py`.**
  - It builds the case list in Python and writes `queue-cases.json` with `json.dumps(..., indent=1, sort_keys=True)` plus a trailing newline.
  - The expectations come from `reference.py`. The builder also asserts the hand-written expectations listed below, so a reference bug fails the build.
  - `--check` exits 1 when the file on disk differs.
  - The cases:

| name | what it pins |
|---|---|
| `fifo-two-approvals` | a1 (s1) then a2 (s2), same pill: front a1, a2 gets `badge`; answering a1 gives `ledgerAnswered s1`, `show a2` (no `releasePill`: a2 is on the same pill) |
| `answer-last-goes-overview` | single approval answered: `releasePill`, `ledgerAnswered`, `overview` |
| `same-session-pair-answer-first` | a1, a2 both s1: answering a1 gives no `ledgerAnswered` (a2 remains), `show a2`; answering a2 then gives `ledgerAnswered s1` |
| `question-pushes-approval-aside` | the example above |
| `approval-returns-after-question` | continues it: leave q1 `answered` gives `show a1` |
| `question-stays-put` | q1 shown, a2 arrives: `badge`, front still q1; q2 arrives: `badge`, front still q1 |
| `strict-order-without-questionsFirst` | `questionsFirst: false`: a1 then q1 gives `badge` for q1, front a1 |
| `late-receipt-sorts-first` | admit seq 2 then seq 1 (the Windows await): order [seq1, seq2], second admit gives `show seq1` |
| `queued-hangup-is-silent` | a1 front, a2 queued: leave a2 `handedOff` gives no screen effect and no `releasePill` (same pill) |
| `front-hangup-shows-next` | leave a1 `handedOff` with a2 waiting gives `show a2`, no note |
| `front-hangup-last-notes-handled` | gives `releasePill`, `noteHandled` |
| `front-timeout-last-notes-waiting` | `prune(115000)` gives `removed [a1]`, `releasePill`, `noteStillWaiting` |
| `queued-expiry-is-silent` | q1 (s2) at 50000 shown, a1 at 0 queued behind it: `prune(115000)` removes a1 with no effects at all (no `releasePill`: q1 is on the same pill; no screen effect); front still q1 |
| `front-expiry-shows-next` | a1 at 0 shown, a2 at 50000 queued: `prune(115000)` removes a1 and gives `show a2`, no note |
| `prune-boundary` | `prune(114999)` removes nothing; `prune(115000)` removes |
| `question-leaves-to-overview` | a question front leaving with nothing else (every reason) gives `overview`, never a note |
| `cap-hands-back-newest` | 16 approvals admitted; the 17th gives `admitted false`, `handBack a17`; the order keeps a1..a16; a question is still admitted |
| `cap-hand-back-is-no-projects-wait` | with 16 approvals queued: `countsAsWait(approval)` gives `false` and `countsAsWait(question)` gives `true`; after a1 leaves `answered`, `countsAsWait(approval)` gives `true` again |
| `empty-queue-counts` | on an empty queue, `countsAsWait` gives `true` for both kinds |
| `event-resolves-matching-only` | a1 (Bash, k1) and a2 (Bash, k2), same s1: PostToolUse(Bash, k2) resolves a2 only, `hold false` |
| `event-holds-same-session` | PreToolUse from s1 with a1 waiting: `resolved []`, `hold true` |
| `event-other-session-passes` | an event from s2 on the same pill: `resolved []`, `hold false`, `pillHeld true` |
| `session-end-clears-session` | a1, a2 (s1) and a3 (s2): SessionEnd s1 resolves a1 and a2, `show a3`, `pillHeld true` |
| `stop-resolves-question` | q1 (s1): Stop s1 resolves q1, `overview` |
| `event-other-pill-untouched` | an event on `agent_codex` leaves `integration_claude` entries alone |
| `card-on-screen` | (`approval`, expanded, `approval`) gives true; (`approval`, expanded, `shelf`) false; (`question`, collapsed, `question`) false; (null, expanded, `approval`) false |

- [ ] **1.3 Write `projects_check.mjs`** (Node, imports `../../../shared/projects-core.js` the way `scripts/test-projects-contract.sh`'s tests do).
  - Feed three `PermissionRequest` payloads to one registry at `at = 0`: s1 Bash, s1 Write and s2 Bash, all Claude Code (no `nm_agent`), with cwd `/w/p`.
  - Assert that `projectsView(...).waiting` is `2` at `now = 119999` and `0` at `now = 120000`.
  - This pins "Projects counts sessions, from arrival".
- [ ] **1.4 Write `scripts/test-request-queue-contract.sh`.** Model it on `scripts/test-shelf-contract.sh`. It runs `python3 tests/fixtures/requests/reference.py`, then `python3 tests/fixtures/requests/build_cases.py --check`, then `node tests/fixtures/requests/projects_check.mjs`.
- [ ] **1.5 Write `docs/REQUESTS-CONTRACT.md`.** Copy **The rule** section above, the effect list, the case table, and "if an app and a case disagree, `reference.py` decides".
- [ ] **1.6 Add the CI step.** In `.github/workflows/build.yml`, **Find** (once):

```text
      - name: Link contract (Noise vectors, pairing code, frames, flow, file names, fixtures, no drift)
```

Insert before it:

```yaml
      - name: Request queue contract (B1 + F11: order, front, hang-up, expiry, session end, cap, fixtures, no drift)
        run: bash scripts/test-request-queue-contract.sh

```

- [ ] **1.7 Verify.** Run `python3 tests/fixtures/requests/build_cases.py`, then `bash scripts/test-request-queue-contract.sh`. Expected: one `ok` line per case (at least 25), the projects check passes, and exit 0. Then hand-edit one expectation in the JSON, re-run, and confirm it fails. Restore the file.

## Task 2: The Mac port (`RequestQueue.swift`)

**Files:**
- Create: `NotchBuddy/Sources/App/RequestQueue.swift`, `tests/RequestQueueTests.swift`, `scripts/test-request-queue.sh`.
- Modify: `.github/workflows/build.yml` (one step).

**Interfaces:**
- Consumes `HookOrigin.pendingVerdict(eventName:sameSession:sameTool:sameInput:)`.
- Produces (Foundation only, all `Sendable`):

```swift
enum RequestKind: String, Sendable, Equatable { case approval, question }
enum RequestLeave: String, Sendable { case answered, handedOff, timedOut }
struct RequestEntry: Sendable, Equatable { let id: String; let seq: UInt64; let kind: RequestKind; let sessionId: String; let pillId: String; let tool: String; let inputKey: String; let at: Double }
enum RequestEffect: Sendable, Equatable { case show(id: String), badge(pill: String), handBack(id: String), releasePill(String), ledgerAnswered(session: String), overview, noteHandled, noteStillWaiting }
struct RequestConfig: Sendable, Equatable {
    var maxPerKind = 16; var approvalLifetimeMs: Double; var questionLifetimeMs: Double; var questionsFirst = true
    static let mac = RequestConfig(approvalLifetimeMs: 115_000, questionLifetimeMs: 120_000)
}
struct RequestEventVerdict: Sendable, Equatable { let resolved: [String]; let hold: Bool; let pillHeld: Bool; let effects: [RequestEffect] }
struct RequestQueue: Sendable, Equatable {
    let config: RequestConfig
    private(set) var entries: [RequestEntry]
    init(config: RequestConfig = .mac)
    var front: RequestEntry? { get }
    var isEmpty: Bool { get }
    func first(_ kind: RequestKind) -> RequestEntry?
    func contains(_ id: String) -> Bool
    func admits(_ kind: RequestKind) -> Bool
    func countsAsWait(_ kind: RequestKind) -> Bool   // == admits(kind): a request handed back past the cap is never a Projects wait
    func waiting(onPill pill: String, kind: RequestKind? = nil) -> Bool
    mutating func admit(_ entry: RequestEntry) -> (admitted: Bool, effects: [RequestEffect])
    mutating func leave(_ ids: [String], reason: RequestLeave) -> [RequestEffect]
    mutating func event(name: String, sessionId: String, pillId: String, tool: String, inputKey: String) -> RequestEventVerdict
    mutating func prune(now: Double) -> (removed: [String], effects: [RequestEffect])
    static func cardOnScreen(front: RequestKind?, expanded: Bool, view: String) -> Bool
}
```

- [ ] **2.1 Write the failing test.**
  - `tests/RequestQueueTests.swift` is an `@main enum RequestQueueTests` using `CT.section` and `CT.check` (`tests/CatTestSupport.swift`).
  - It reads `tests/fixtures/requests/queue-cases.json` with `JSONSerialization`, builds a `RequestQueue(config:)` per case from the case's `config`, replays every step, and compares `front?.id`, `entries.map(\.id)` and each op's expected keys.
  - Effects are mapped from `{"do": …}` to `RequestEffect`.
  - Add three checks the cases cannot write:
    - `CT.check("the Mac's lifetimes", [RequestConfig.mac.approvalLifetimeMs, RequestConfig.mac.questionLifetimeMs], [115_000, 120_000])`
    - `CT.check("the cap", RequestConfig.mac.maxPerKind, 16)`
    - `CT.checkTrue("questions go first by default (owner decision 1)", RequestConfig.mac.questionsFirst)`
  - Also check that the constants equal the JSON's `constants.maxPerKind` and `constants.lifetimeMs.mac`.
- [ ] **2.2 Write `scripts/test-request-queue.sh`.** Model it on `scripts/test-shelf-rules.sh`. It compiles `NotchBuddy/Sources/App/RequestQueue.swift`, `NotchBuddy/Sources/App/HookOrigin.swift`, `tests/CatTestSupport.swift` and `tests/RequestQueueTests.swift` with `swiftc -swift-version 6`.
- [ ] **2.3 Run it.** Expected: it fails to compile (`RequestQueue` is not defined).
- [ ] **2.4 Implement `RequestQueue.swift`.**
  - `import Foundation` only. No `Timer`, `DispatchQueue`, `AppKit` or `SwiftUI`.
  - Keep `entries` sorted on insert.
  - Leave the verdict to `HookOrigin.pendingVerdict` (do not copy it).
- [ ] **2.5 Run it.** Expected: every check passes and the script exits 0.
- [ ] **2.6 Add the CI step.** In `.github/workflows/build.yml`, **Find** (once):

```text
      - name: Shelf rules on the Mac (zoneAt, shelfClean, shelfAdd and the strict JSON reader against the fixtures)
```

Insert before it:

```yaml
      - name: Request queue on the Mac (RequestQueue against tests/fixtures/requests/)
        run: bash scripts/test-request-queue.sh

```

## Task 3: The Windows/Linux port (`requestqueue.ts`)

**Files:**
- Create: `windows/src/core/requestqueue.ts`, `windows/scripts/cat-tests/request-queue.test.mjs`.

**Interfaces.** Produces the same names in camelCase:

```ts
export type RequestKind = "approval" | "question";
export type RequestLeave = "answered" | "handedOff" | "timedOut";
export interface RequestEntry { id: string; seq: number; kind: RequestKind; sessionId: string; pillId: string; tool: string; inputKey: string; at: number }
export type RequestEffect = { do: "show" | "handBack"; id: string } | { do: "badge" | "releasePill"; pill: string } | { do: "ledgerAnswered"; session: string } | { do: "overview" | "noteHandled" | "noteStillWaiting" };
export interface RequestConfig { maxPerKind: number; lifetimeMs: { approval: number; question: number }; questionsFirst: boolean }
export const TAURI_REQUEST_CONFIG: RequestConfig; // { maxPerKind: 16, lifetimeMs: { approval: 110_000, question: 120_000 }, questionsFirst: true }
export function pendingVerdict(eventName: string, sameSession: boolean, sameTool: boolean, sameInput: boolean): "resolves" | "passes" | "holds";
export class RequestQueue {
  constructor(config?: RequestConfig);
  get front(): RequestEntry | null; get isEmpty(): boolean; get entries(): readonly RequestEntry[];
  first(kind: RequestKind): RequestEntry | null; contains(id: string): boolean; admits(kind: RequestKind): boolean; countsAsWait(kind: RequestKind): boolean;
  waiting(pillId: string, kind?: RequestKind): boolean;
  admit(entry: RequestEntry): { admitted: boolean; effects: RequestEffect[] };
  leave(ids: string[], reason: RequestLeave): RequestEffect[];
  event(name: string, sessionId: string, pillId: string, tool: string, inputKey: string): { resolved: string[]; hold: boolean; pillHeld: boolean; effects: RequestEffect[] };
  prune(now: number): { removed: string[]; effects: RequestEffect[] };
  static cardOnScreen(front: RequestKind | null, expanded: boolean, view: string): boolean;
}
```

- [ ] **3.1 Write the failing test** `request-queue.test.mjs` (`node:test` and `node:assert/strict`, importing `../../src/core/requestqueue.ts`).
  - One `test()` per case of `../../../tests/fixtures/requests/queue-cases.json`. It replays the steps and uses `assert.deepEqual` on `front`, `order` and every expected key.
  - Drift pins:
    - `TAURI_REQUEST_CONFIG.lifetimeMs` equals the JSON's `constants.lifetimeMs.tauri`.
    - `maxPerKind` equals `constants.maxPerKind`.
    - The approval lifetime is `110_000`, matching the `110_000` in `windows/src/island/hooks.ts` (read the file, `assert.match(hooks, /110_000/)`).
    - `pendingVerdict` returns what `NotchBuddy/Sources/App/HookOrigin.swift`'s body says. Read the Swift source and assert it contains `case "Stop", "StopFailure", "UserPromptSubmit", "SessionEnd", "Interrupt": return .resolves` and `case "PostToolUse", "PostToolUseFailure": return sameTool && sameInput ? .resolves : .holds`, then check the TS function over those event names.
- [ ] **3.2 Run** `cd windows && npm run check:cat`. Expected: FAIL, module not found.
- [ ] **3.3 Implement `requestqueue.ts`.** Pure: no `window`, no `State`, no timers. A hand port of the rule, not generated.
- [ ] **3.4 Run** `cd windows && npm run check:cat`. Expected: every case passes, and the existing cat tests still pass.

## Task 4: The Mac HookServer rewiring (deep)

**Files.** Modify `NotchBuddy/Sources/App/HookServer.swift`, `NotchBuddy/Sources/App/AppState.swift` and `NotchBuddy/Sources/App/IslandViewContent.swift` (the two QuestionView lines only).

**Interfaces.**
- Consumes `RequestQueue`, `RequestEntry`, `RequestEffect`, `RequestLeave` and `RequestConfig.mac` (Task 2).
- Produces:
  - `AppState.requests: RequestQueue` (`@Published`; HookServer is its only writer).
  - `AppState.questionCardId: String` (the shown question's id, `""` when none).
  - In HookServer: `publishRequests()`, `leaveRequests(_ ids: [String], reason: RequestLeave)`, `expireRequest(_ id: String)` and `pruneRequests()`, all `@MainActor` and private.
  - The public entry points keep their names: `sendApprovalDecision(_:)`, `sendQuestionAnswers(_:)`, `sendQuestionAsk()`.
  - `releaseQuestionFD()` is deleted.

**Design (what the implementer must hold to).**
- **Isolation.** Every read and write of `requests`, `requestLines` and `requestCards` happens in a `@MainActor` function, as `pendingApprovalFD` is today. There is no new actor and no `Task` hop inside the queue paths. The class stays `@unchecked Sendable`.
- **Receipt order.** `nextRequestSeq()` is `nonisolated`. It increments a `UInt64` under the existing `connectionLock`. It is called in `handleClient` on the client's thread, **before** the `Task { @MainActor … }` hop, and the value is passed into the handler.
- **Per-item state.**
  - `private struct HookRequestLine: @unchecked Sendable { let fd: Int32; let source: any DispatchSourceRead }` lives in `private var requestLines: [String: HookRequestLine]`.
  - `private enum HookRequestCard { case approval(ApprovalInfo); case question(AskQuestion, replyLink: String) }` lives in `private var requestCards: [String: HookRequestCard]`.
  - An id is `"r\(seq)"`, which is unique for the app's life. Every closure captures the **id**, never the fd. That removes the fd-reuse token and request-number checks.
- **Arrival** (both handlers, after the step-back and ask-at-once returns, which stay first and unchanged).
  1. Build the entry with `at = Date().timeIntervalSince1970 * 1000`.
  2. If `!state.requests.admits(kind)`, write `{"permissionDecision":"ask"}` and `close(fd)` exactly as the step-back path does, then return (decision 4).
  3. Otherwise:
     - Make the read source. Its event handler calls `leaveRequests([id], reason: .handedOff)`, and its cancel handler calls `close(fd)`.
     - Store the line and the card.
     - Call `admit`.
     - Apply the effects.
     - Play `"approval"` (decision 3).
     - Arm the one-shot: `DispatchQueue.main.asyncAfter(deadline: .now() + 115)` for an approval and `+ 120` for a question, calling `self?.expireRequest(id)`.
     - `expireRequest(id)` leaves **that id** with `.timedOut` if it is still queued, whatever the wall clock says, then calls `pruneRequests()` for the rest. The dispatch clock and the wall clock can disagree (NTP slew, a clock set back), so the one-shot never relies on `now - at`.
     - `pruneRequests()` is also called at the start of every `admit` and every `leaveRequests`. That is the read-time expiry, and it needs no timer.
  4. The pill steps of today stay at arrival: `upsertWorkspaceTask`, `showCardState(id:state:)` with `.approval` or `.question`, the kitten's `CatKittenHooks.permission`, `SidekickExplain` into `ApprovalInfo`, the high-risk emote, and `Sidekick.shared.feed`.
- **Effects** (one `@MainActor private func apply(_ effects: [RequestEffect], left: [String: HookRequestCard], reason: RequestLeave?)`).
  - `show(id)`:
    1. If `focusBeforeRequests == nil`, save `state.focusId`.
    2. Focus the entry's pill (with the same spring animation as today).
    3. `state.showCardState(id: pill, state: kind == .question ? .question : .approval)`.
    4. `state.isPinned = true`.
    5. `expandIfNeeded(to: kind == .question ? .question : .approval)`.
  - `badge(pill)`: `setPillBadge(id: pill, badge: .approval)` and `state.showCardState(id: pill, state: …)`. No view change.
  - `releasePill(pill)`: `let shown = state.releasePill(id: pill, fallback: .working)`, `if shown == .finished { scheduleFinishedIdle(agentId: pill, external: false) }`, then `clearPillBadge(id: pill)`.
  - `ledgerAnswered(session)`: `Sidekick.shared.approvalAnswered(agentId: info.ledgerAgent ?? info.pillId, sessionId: session)`, using the left card's `ApprovalInfo`.
  - `overview`, `noteHandled`, `noteStillWaiting`:
    1. Unpin.
    2. Restore `focusBeforeRequests` as today.
    3. `overview` sets `state.view = state.tasks.isEmpty ? .empty : .overview`.
    4. A note shows through `showRequestNote(_ note: String, session: String)`. That function keeps today's `FocusAware.cardNote(note, mark: …)` line and `state.view = .note`. It posts `.islandCollapse` 3 s later **only if `state.requests.isEmpty` then** (Review Focus 4).
    5. The note's text is `HookOrigin.note(host: info.host, stillWaiting: effect == .noteStillWaiting)`.
    6. Then `resurfaceChatApproval()` under `#if !APPSTORE`.
  - `handBack(id)`: not produced by `leave` (only by `admit`, step 2 above).
- **Leaving** (`leaveRequests`).
  1. Capture the cards and lines of the ids.
  2. `let fx = state.requests.leave(ids, reason:)`.
  3. `publishRequests()`.
  4. `apply(fx, …)`.
  5. For each left approval, `resolveApprovalKitten(info)`.
  6. For each line, by reason:
     - `answered`: the caller has already sent the decision line (see below). Cancel the source after the write, the same `Task.detached` then `DispatchQueue.main.async { source.cancel() }` pattern as today.
     - `handedOff`: `source.cancel()` only.
     - `timedOut`: an approval gets `source.cancel()` only. A question gets `{"permissionDecision":"ask"}`, then cancel.
  7. Remove the lines and cards.
- **`publishRequests()`.** This is the only writer of the mirrors.
  - `state.pendingApproval` = the first approval's card or nil.
  - `state.pendingQuestion`, `state.questionPillId`, `state.questionSessionId`, `state.questionReplyLink` and `state.questionCardId` are set from the first question.
  - Writes are skipped when unchanged, so the `didSet` and view `onChange` fire only on a real change.
  - Keep the queue itself in `AppState.requests`. HookServer mutates it through `AppState.shared.requests` (`var q = state.requests; let fx = q.admit(e); state.requests = q`), so there is one copy.
- **The buttons.**
  - `sendApprovalDecision(_:)` acts on `state.requests.first(.approval)`: write the decision JSON as today, then `leaveRequests([id], reason: .answered)`.
  - `sendQuestionAnswers(_:)` and `sendQuestionAsk()` act on `first(.question)` the same way. `sendQuestionAsk` writes `{"permissionDecision":"ask"}`.
- **The gate in `processEvent`.** It replaces the `if let pending = state.pendingApproval …` block (Find below). It runs `state.requests.event(...)` over every queued item of the pill, publishes, and applies. Then:
  - On `hold`, return.
  - Otherwise set `approvalHeld = verdict.pillHeld`, so the `SessionEnd` branch's guard keeps the pill while another session waits.
  - For lines removed by an event, cancel the source; a question also gets no line, because the session moved on.
- **F11.**
  - `QuestionView` no longer releases on disappear.
  - It resets its picks when the shown question changes (`questionCardId`), not on content equality.
  - Leaving the view or folding the island leaves the question queued until it is answered, handed off or timed out.

**Steps.**

**Gates first** (owner, 2026-11-06). Both run before any rewiring step. If either gate fails, the task stops and reports, and steps 4.1 onward do not start.

- [ ] **4.0a Gate: the `@Published var requests` shape compiles under the app's Swift 6 settings.**
  - Add only the two `AppState` properties from step 4.9 (`@Published var requests = RequestQueue()` and `@Published var questionCardId: String = ""`). Task 2's `RequestQueue.swift` is already in `Sources/App/`.
  - Run `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build`.
  - Pass: `** BUILD SUCCEEDED **`, with no new error or warning naming `requests`, `RequestQueue`, `Sendable`, `MainActor` or "isolated default value".
  - Fail: stop, and report the compiler's exact lines. Do not change the queue's shape or isolation on your own; the controller decides.
  - On a pass, keep the two properties: step 4.9's insertion is then already done, and only its `cardWaiting` replacement remains.
- [ ] **4.0b Gate: `scripts/fake-terminal-events.py` can hold a request open.**
  - Read the script. It holds a request open if its `send()` leaves the socket open on a `PermissionRequest` until a reply line or its `permission_timeout`. Lines 32 to 45 at `2cb10adf` show `s.settimeout(permission_timeout if payload.get("hook_event_name") == "PermissionRequest" else 5)` and a `recv` loop, but it sends one event at a time.
  - Check that two requests can be held **at once**: the queue needs two or three open connections in parallel, and an `AskUserQuestion` sent with `nm_kind: "ask_user_question"`.
  - Run `bash scripts/test-fake-terminal-events.sh`. Pass: it exits 0 against its own socket, never the app's.
  - If the script cannot hold several requests at once, or cannot send a question, add the smallest extension and say so in the report and the ledger:
    - a `--parallel N` flag that opens N `PermissionRequest` connections from N sessions in threads, then waits for each reply;
    - a `--question` flag that sends one `ask_user_question` payload the same way.
    - Add a matching case to `scripts/test-fake-terminal-events.sh`, using its own socket.
  - If even that cannot work (for example, the test harness cannot answer from a fake server), stop and report.

- [ ] **4.1 Replace the fd fields.** **Find** in `NotchBuddy/Sources/App/HookServer.swift` (once):

```text
    private var pendingApprovalFD: Int32 = -1         // held open while user decides
    private var approvalFDSource: (any DispatchSourceRead)? = nil  // monitors pendingApprovalFD
    private var pendingQuestionFD: Int32 = -1         // held open while user answers AskUserQuestion
    private var questionRequestNo: UInt64 = 0         // one per question request: its 120 s timer checks it, since an fd number is reused by the next connection
    private var questionFDSource: (any DispatchSourceRead)? = nil  // monitors pendingQuestionFD
    private var focusBeforeQuestion: String? = nil    // saved focus to restore after question
```

Replace it with the `requestLines` and `requestCards` maps, `private var requestSeq: UInt64 = 0` (guarded by `connectionLock`), `private var focusBeforeRequests: String? = nil`, and the two private types from the Design. Then **Find** (once) and delete:

```text
    private var focusBeforeApproval: String? = nil    // saved focus to restore after approval
```

- [ ] **4.2 Remove the single-card helpers.** Delete from **Find** (once) `    // MARK: - Approval fd helpers` up to, not including, **Find** (once) `    /// Returns the tool_input serialized as sorted-keys JSON, "" if absent or empty.`.
  - This removes `cancelApprovalFDSource`, `dismissApprovalCard`, `cancelQuestionFDSource`, `dismissQuestionCard`, `sendQuestionAnswers`, `releaseQuestionFD` and `sendQuestionAsk`.
  - Keep `resolveApprovalKitten`: re-add it unchanged above the new functions.
  - In its place, write `nextRequestSeq()`, `publishRequests()`, `apply(…)`, `showRequestNote(_:session:)`, `leaveRequests(_:reason:)`, `pruneRequests()` (`let now = Date().timeIntervalSince1970 * 1000; var q = state.requests; let r = q.prune(now: now); …` through the same leave path with `.timedOut`), and the new `sendQuestionAnswers(_:)` and `sendQuestionAsk()`.
- [ ] **4.3 Stamp the receipt order.** **Find** (once):

```text
            Task { @MainActor in self.processPermissionRequest(fd: fd, payload: payload) }
```

Replace it with `let seq = self.nextRequestSeq()` and `Task { @MainActor in self.processPermissionRequest(fd: fd, payload: payload, seq: seq) }`. **Find** (once):

```text
                Task { @MainActor in self.processQuestionRequest(fd: fd, parsed: parsed, payload: payload) }
```

Do the same, with `seq: seq`. Change both handler signatures accordingly. **Find** (once) `    private func processPermissionRequest(fd: Int32, payload: [String: Any]) {` and (once) `    private func processQuestionRequest(fd: Int32, parsed: AskQuestion, payload: [String: Any]) {`.

- [ ] **4.4 The permission arrival.** Replace from **Find** (once):

```text
        Sidekick.shared.feed(payload: payload)   // before the previous request is displaced
```

through **Find** (once):

```text
            self.dismissApprovalCard(note: HookOrigin.note(host: host, stillWaiting: true))
        }
    }
```

with the arrival path from the Design. `Sidekick.shared.feed(payload: payload)` stays first, with its comment changed to `// every request, queued or shown`. The step-back, ask-at-once and `AskUserQuestion` returns above it are untouched.

- [ ] **4.5 The question arrival.** Replace from **Find** (once):

```text
        Sidekick.shared.feed(payload: payload)
        state.touchPill(pillId)
        // Displace any previous question waiting for an answer.
```

through **Find** (once):

```text
            self.dismissQuestionCard(note: "")
        }
    }

    /// Updates or transiently creates a workspace pill (VS Code or Cursor) task.
```

with the arrival path for a question. Keep the trailing doc comment line `    /// Updates or transiently creates a workspace pill (VS Code or Cursor) task.` in place.

- [ ] **4.6 The approval button.** Replace from **Find** (once) `    /// Called by ApprovalView buttons. Writes the decision to the waiting nm-hook and cleans up.` through, not including, **Find** (once) `    // MARK: - A chat's own Claude Code run (Agent level)`. The new `sendApprovalDecision(_:)` keeps the four-way decision `switch` exactly, then calls `leaveRequests([id], reason: .answered)`.
- [ ] **4.7 The gate.** **Find** (once):

```text
        var approvalHeld = false
        if let pending = state.pendingApproval, agentId == pending.pillId {
            let verdict = HookOrigin.pendingVerdict(eventName: name, sameSession: sessionId == pending.sessionId,
                                                    sameTool: (payload["tool_name"] as? String ?? "") == pending.tool,
                                                    sameInput: Self.approvalInputKey(payload["tool_input"] as? [String: Any] ?? [:]) == pending.inputKey)
            switch verdict {
            case .resolves: dismissApprovalCard(note: HookOrigin.note(host: pending.host, stillWaiting: false))
            case .passes: approvalHeld = true
            case .holds: return
            }
        }
```

Replace it with:

```swift
        // Every request queued on this pill (RequestQueue.event): its own session's resolving event takes it off the queue, wherever it waits; its own other events wait
        // while an approval of that session is queued; another session's events are processed and leave the queue alone (`approvalHeld`).
        let gate = gateRequests(name: name, sessionId: sessionId, pillId: agentId, tool: payload["tool_name"] as? String ?? "",
                                inputKey: Self.approvalInputKey(payload["tool_input"] as? [String: Any] ?? [:]))
        if gate.hold { return }
        let approvalHeld = gate.pillHeld
```

Write `@MainActor private func gateRequests(name:sessionId:pillId:tool:inputKey:) -> RequestEventVerdict`. It mutates `state.requests` through `event`, publishes, applies the effects, and cancels the sources of `resolved`. This keeps the queue's mutation in one place.

- [ ] **4.8 The two alert checks and the upsert guard.**
  - **Find** (once) `            } else if isAlert && state.pendingApproval == nil {` and replace it with `            } else if isAlert && state.requests.isEmpty {`.
  - **Find** (once) `        } else if isAlert && (view == .approval || view == .question || state.pendingApproval == nil) {` and replace it with `        } else if isAlert && (view == .approval || view == .question || state.requests.isEmpty) {`.
  - **Find** (once) `            guard !respectsCard || state.pendingApproval?.pillId != id else { return }` and replace it with `            guard !respectsCard || !state.requests.waiting(onPill: id, kind: .approval) else { return }`.
- [ ] **4.9 AppState.** Gate 4.0a has already made the insertion below; check that it is there, and do the `cardWaiting` replacement.
  - **Find** in `NotchBuddy/Sources/App/AppState.swift` (once):

```text
    // Pending approval request from Claude Code hook
    @Published var pendingApproval: ApprovalInfo? = nil
```

Insert above it:

```swift
    /// Every permission request and question waiting on the notch, in arrival order (B1 + F11, RequestQueue). HookServer is its only writer; the
    /// two mirrors below are its oldest approval and its oldest question (HookServer.publishRequests).
    @Published var requests = RequestQueue()
    /// The shown question's request id ("" when none): the question card resets its picks when this changes, not when two questions merely look alike.
    @Published var questionCardId: String = ""
```

  - **Find** (once):

```text
    func cardWaiting(on id: String) -> Bool { pendingApproval?.pillId == id || (pendingQuestion != nil && questionPillId == id) }
```

and replace it with:

```swift
    func cardWaiting(on id: String) -> Bool { requests.waiting(onPill: id) }
```

- [ ] **4.10 QuestionView (F11).**
  - **Find** in `NotchBuddy/Sources/App/IslandViewContent.swift` (once) `        .onChange(of: state.pendingQuestion) { _, _ in resetQuestionState() }` and replace it with `        .onChange(of: state.questionCardId) { _, _ in resetQuestionState() }`.
  - **Find** (once) `        .onDisappear { HookServer.shared.releaseQuestionFD() }` and delete the line.
- [ ] **4.11 Build.** Run `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build`, then the App Store configuration the way `scripts/check-app-binary.sh appstore` builds it.
  - Expected: both build with no new warnings in `HookServer.swift`.
  - Run `bash scripts/test-request-queue.sh` and `bash scripts/test-hook-origin.sh`. Expected: they pass.
  - The wiring scripts that pin the old text fail until Task 5. Note which ones in the ledger.
- [ ] **4.12 Owner's fake run (Debug build, no real `~/.claude`).** Use `scripts/fake-terminal-events.py` to send two `PermissionRequest`s from two sessions, then one `AskUserQuestion` with `nm_kind: "ask_user_question"`. Expected:
  - The first card shows and the second badges.
  - The question takes the screen.
  - Answering it brings back the first approval, with its buttons dead for 600 ms.
  - Allow brings the second.
  - Record the run in the ledger.
  - Use the script as gate 4.0b left it, including its `--parallel` and `--question` flags if that gate added them.

## Task 5: Mac readers and pins

**Files.**
- Modify: `NotchBuddy/Sources/App/IslandWindowController.swift`, `Sidekick.swift`, `AgentTarget.swift` and `ProjectsScreen.swift`.
- Modify the tests: `tests/HookOriginWiringTests.swift`, `tests/SidekickWiringTests.swift`, `tests/CatWiringTests.swift`, `tests/ClaudeCodeWiringTests.swift`, `tests/ProjectsWiringTests.swift` and `tests/FocusAwareWiringTests.swift`.
- Create: `tests/RequestQueueWiringTests.swift`, `scripts/test-request-queue-wiring.sh`, and one CI step.

**Interfaces.** Consumes `AppState.requests`, `RequestQueue.cardOnScreen` and `HookServer.publishRequests`, plus the names from Task 4.

**The readers, sorted** (Review Focus 5):

| reader | front or any queued | change |
|---|---|---|
| `IslandWindowController.defaultView()` | front | below |
| `.goToAlert` | front | below |
| Sidekick `env.cardInFront` | front kind | below |
| Sidekick `env.ownCardShown` | front on screen | below |
| `AgentTarget.bringForward(pillId:)` `cardSession` | front | below |
| `ProjectsScreenHost.open(_:)` | front (decision 5) | below |
| `cardWaiting(on:)`, `isHeldOpen`, `isHoverHeld`, `decisionWaiting`, CatSleep, DesktopCat alert, Companion guards, `showChatApproval` / `resurfaceChatApproval` | any queued | none: the mirrors are non-nil while any request of that kind waits, and `cardWaiting` reads the queue (Task 4) |

- [ ] **5.1 Write the failing wiring test.** `tests/RequestQueueWiringTests.swift` follows the style of `HookOriginWiringTests` (`source`, `count`, `at`). Its checks:
  - "HookServer keeps no single-card fd": `count("pendingApprovalFD", in: hooks) + count("pendingQuestionFD", in: hooks) + count("questionRequestNo", in: hooks) + count("Displace", in: hooks) == 0`.
  - "both requests enter the queue once each": `count(".admit(", in: hooks) == 2`.
  - "a stepped-back or tagged request returns before the queue": in each handler, `at("if stepped != nil {", …)` and `at("HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent)", …)` come before that handler's `.admit(`.
  - "the receipt order is taken before the hop": `count("let seq = self.nextRequestSeq()", in: hooks) == 2`, and each occurs before its `Task { @MainActor in self.process`.
  - "the mirrors have one writer": the `state.pendingApproval =` and `state.pendingQuestion =` writes in HookServer all sit inside `private func publishRequests()`.
  - "the one-shots expire their own id": `count("self?.expireRequest(id)", in: hooks) == 2`, with `+ 115)` and `+ 120)` each once.
  - "a note folds the island only when nothing waits": in `showRequestNote`, the `.islandCollapse` post is preceded by `state.requests.isEmpty` / `AppState.shared.requests.isEmpty`.
  - "QuestionView no longer releases on disappear": `count("releaseQuestionFD", in: view) == 0`, and `view.contains(".onChange(of: state.questionCardId)")`.
  - "the guard restarts for every card that comes to the front" (amended 2026-12-13: the old pin passed on the bug): `view.contains("ApprovalView(state: state, front: state.view == .approval)")`, `view.contains("QuestionView(state: state, front: state.view == .question)")`, `view.contains(".task(id: arm.key(approval?.token, onScreen: front && state.mode == .expanded)) {")`, `view.contains(".task(id: arm.key(cardRequest, onScreen: front && state.mode == .expanded)) {")`, `count(".onChange(of: onScreen) { _, shown in if !shown { arm.leave() } }", in: view) == 2`, `count("do { try await Task.sleep(for: ApprovalClickGuard.duration) } catch { return }", in: view) == 2`, `view.contains("onScreen && idx < 9 ? KeyboardShortcut(")`, `count(".keyboardShortcut(digitKey(idx))", in: view) == 3` and `!view.contains(".task(id: approval?.token)")`; each question of a card waits again: `view.contains("private var cardRequest: String? { question == nil ? nil : ApprovalClickGuard.question(card: state.questionCardId, index: questionIndex) }")`. `scripts/test-u1-wiring.sh` pins the same strings and the guard checks inside the handlers.
  - "defaultView reads the queue's front": `wc.contains("if let front = state.requests.front { return front.kind == .question ? .question : .approval }")`.
  - "the waiting nudge waits for any request card on screen": `sidekick.contains("RequestQueue.cardOnScreen(")`.
  - "RequestQueue.swift is pure": it imports only Foundation and has no `Timer`, `DispatchQueue`, `AppKit` or `SwiftUI`.
- [ ] **5.2 Write `scripts/test-request-queue-wiring.sh`.** Model it on `scripts/test-hook-origin-wiring.sh`, compiling `tests/CatTestSupport.swift tests/RequestQueueWiringTests.swift`. Run it. Expected: the readers' checks fail.
- [ ] **5.3 defaultView.** **Find** in `NotchBuddy/Sources/App/IslandWindowController.swift` (once):

```text
        if state.pendingApproval != nil { return .approval }
```

Replace it with:

```swift
        if let front = state.requests.front { return front.kind == .question ? .question : .approval }
```

- [ ] **5.4 goToAlert.** **Find** in `NotchBuddy/Sources/App/IslandWindowController.swift` (once):

```text
            if state.pendingApproval != nil {
                openWithKeyboard(.approval)
            } else if state.pendingQuestion != nil {
                openWithKeyboard(.question)
            } else {
```

Replace it with:

```swift
            if let front = state.requests.front {
                openWithKeyboard(front.kind == .question ? .question : .approval)
            } else {
```

- [ ] **5.5 Sidekick.** In `NotchBuddy/Sources/App/Sidekick.swift`, **Find** (once):

```text
            return app.pendingApproval != nil ? "approval" : app.pendingQuestion != nil ? "question" : nil
```

Replace it with `            return app.requests.front?.kind.rawValue`. Then **Find** (once):

```text
        env.ownCardShown = { let app = AppState.shared; return app.pendingApproval != nil && app.mode == .expanded && app.view == .approval }
```

Replace it with:

```swift
        // Any request card on screen holds the waiting nudge; once the user has switched away from a waiting card it may remind them (B1 + F11).
        env.ownCardShown = { let app = AppState.shared; return RequestQueue.cardOnScreen(front: app.requests.front?.kind, expanded: app.mode == .expanded, view: app.view == .approval ? "approval" : app.view == .question ? "question" : "") }
```

- [ ] **5.6 AgentTarget.** **Find** in `NotchBuddy/Sources/App/AgentTarget.swift` (once):

```text
            let cardSession = appState.pendingApproval.flatMap { $0.pillId == pillId ? $0.sessionId : nil }
```

Replace it with `            let cardSession = appState.requests.front.flatMap { $0.pillId == pillId ? $0.sessionId : nil }`.

- [ ] **5.7 ProjectsScreen (decision 5).** **Find** in `NotchBuddy/Sources/App/ProjectsScreen.swift` (once):

```text
        if let approval = state.pendingApproval, ProjectsRegistry.same(approval.sessionId, session) {
            state.view = .approval
        } else if state.pendingQuestion != nil, ProjectsRegistry.same(state.questionSessionId, session) {
            state.view = .question
        } else {
```

Replace it with:

```swift
        if let front = state.requests.front, ProjectsRegistry.same(front.sessionId, session) {
            state.view = front.kind == .question ? .question : .approval
        } else {
```

Update the doc comment above it to say "the session's request at the front of the queue opens its card; a queued one, or none, brings its app forward (owner decision 5)".

- [ ] **5.7b A request handed back past the cap is no Projects wait (owner, 2026-11-06).** Today the feed runs before the ask-at-once checks. Keep that order, and skip the feed only for a request that would reach the queue and find it full.
  - In the permission handler, **Find** in `NotchBuddy/Sources/App/HookServer.swift` (once):

```text
        let waitIn = stepped?.host ?? HookOrigin.cardlessWaitHost(rawAgent: rawAgent, tool: payload["tool_name"] as? String ?? "")
        ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn)
```

Replace it with:

```swift
        let waitIn = stepped?.host ?? HookOrigin.cardlessWaitHost(rawAgent: rawAgent, tool: payload["tool_name"] as? String ?? "")
        // A request that would be handed back past the queue's cap is no wait on the notch: Projects never hears of it (B1, owner 2026-11-06).
        let handedBackPastCap = stepped == nil && !HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent)
            && (payload["tool_name"] as? String) != "AskUserQuestion" && !state.requests.countsAsWait(.approval)
        if !handedBackPastCap { ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn) }
```

  - In the question handler, **Find** in `NotchBuddy/Sources/App/HookServer.swift` (once):

```text
        let waitIn = stepped?.host
        ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn)
```

Replace it with:

```swift
        let waitIn = stepped?.host
        // As the permission handler: a question handed back past the cap is no Projects wait (B1, owner 2026-11-06).
        let handedBackPastCap = stepped == nil && !HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) && !state.requests.countsAsWait(.question)
        if !handedBackPastCap { ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn) }
```

  - The text `ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn)` is kept whole, so the pins in `FocusAwareWiringTests` (lines 42 and 48) and `ProjectsWiringTests.feedLine` still find it. Run both after this step. If a pin compares the full line with its indentation, re-anchor it on the substring and keep its intent.
  - Add to `RequestQueueWiringTests` (step 5.1): "a request handed back past the cap is no Projects wait": `count("let handedBackPastCap = stepped == nil", in: hooks) == 2`, `count("if !handedBackPastCap { ProjectsModel.shared.feedFromHook(payload: payload, waitIn: waitIn) }", in: hooks) == 2`, and `count("countsAsWait(", in: hooks) == 2`.
  - The feed's arrival-time check and Task 4's admission read the same queue on the main actor in one synchronous run, so nothing can change the cap between them.

- [ ] **5.8 Rewrite the pins that read old text.** Each item names a unique anchor in the test file. Replace the assertion with one that checks the new text, and keep its intent.
  - `tests/HookOriginWiringTests.swift`:
    - **Find** `CT.check("the verdict compares the session, once"`. The new assertion: `count("gateRequests(name: name, sessionId: sessionId, pillId: agentId", in: hooks) == 1`, and `rules`-free.
    - **Find** `let gateStart = at("if let pending = state.pendingApproval, agentId == pending.pillId {", in: hooks)`. Re-anchor the gate block at `let gate = gateRequests(` and check `if gate.hold { return }` and `let approvalHeld = gate.pillHeld`. Drop the `dismissApprovalCard` checks in that block. The "handled" note is now pinned in `RequestQueueWiringTests`.
    - **Find** `CT.checkTrue("an alert does not replace the card in a compact island either"`. The new text: `state.requests.isEmpty) {`.
    - **Find** `let heldGuard = at("guard !respectsCard || state.pendingApproval?.pillId != id else { return }", in: hooks)`, and the check with the same text after it. The new text: `guard !respectsCard || !state.requests.waiting(onPill: id, kind: .approval) else { return }`.
    - **Find** `CT.checkTrue("processPermissionRequest's upsert passes respectsCard: false, and runs before it assigns its own card"`. Re-anchor "assigns its own card" at `.admit(`.
    - **Find** `CT.checkTrue("(a) a card waits on a pill when its approval is there, or its question with the pill that owns it"`. The new text: `func cardWaiting(on id: String) -> Bool { requests.waiting(onPill: id) }`.
    - **Find** `CT.checkTrue("(b) the approval's two closures keep .working as the fallback, after the card is cleared"`, and the two `(b)` checks after it. Replace all three with one check: `state.releasePill(id: pill, fallback: .working)` occurs exactly once (in `apply`).
    - **Find** `let approvalTimerAt = at("let token = state.pendingApproval?.token", in: hooks)` through the check labelled `"the question timer fires only while the card still holds that number"`. Replace that run of checks with: the one-shots capture an id (`self?.expireRequest(id)` twice), and no closure compares an fd (`count("== captured", in: hooks) == 0`).
  - `tests/SidekickWiringTests.swift`:
    - **Find** `let gate = at("if let pending = state.pendingApproval, agentId == pending.pillId {", in: hooks)`. Re-anchor at `let gate = gateRequests(`.
    - **Find** `let displaced = at("// Displace the previous request", in: hooks, from: permission)`. The intent is "the Sidekick is fed before the queue". Re-anchor at `.admit(` after `permission`, and check `Sidekick.shared.feed(payload: payload)   // every request, queued or shown` comes before it.
  - `tests/CatWiringTests.swift`: **Find** `CT.checkTrue("a request from a subagent is remembered in the approval (subagentId), and its kitten is resolved when the card is answered, dismissed or displaced"`. Its `resolveApprovalKitten` count becomes 1 call site, in `leaveRequests`, plus the definition. Relabel the check: "…answered, handed off or timed out".
  - `tests/ClaudeCodeWiringTests.swift`: **Find** `for name in ["dismissApprovalCard", "sendApprovalDecision", "dismissQuestionCard"] {`. The functions that end a card are now `["apply", "sendApprovalDecision", "sendQuestionAnswers"]`, and each must reach `resurfaceChatApproval()`. In practice `apply` calls it on `overview` and on a note, and the other two call `leaveRequests`. Assert `resurfaceChatApproval()` occurs inside `apply`. Keep the other assertions at lines 193 and 212 unchanged: they read texts that stay.
  - `tests/ProjectsWiringTests.swift`: **Find** `let gate = at("if let pending = state.pendingApproval, agentId == pending.pillId {", in: hooks, from: procEvent)`. Re-anchor at `let gate = gateRequests(`.
  - `tests/FocusAwareWiringTests.swift`: **Find** `let dismiss = at("private func dismissApprovalCard(note: String) {", in: hs)`. Re-anchor at `private func showRequestNote(`, and keep the `FocusAware.cardNote(note, mark:` check inside it.
- [ ] **5.9 Add the CI step.** In `.github/workflows/build.yml`, **Find** (once):

```text
      - name: Hook routing wiring (source pins of HookServer, ApprovalInfo, AppState and the pill's tap)
```

Insert before it:

```yaml
      - name: Request queue wiring (HookServer, AppState, QuestionView, defaultView, Sidekick, Projects)
        run: bash scripts/test-request-queue-wiring.sh

```

- [ ] **5.10 Verify.** Run every Mac script that compiles a file touched here, and expect each to exit 0: `bash scripts/test-request-queue-wiring.sh`, `test-hook-origin-wiring.sh`, `test-sidekick-wiring.sh`, `test-cat-wiring.sh`, `test-claude-code.sh` (its wiring part), `test-projects-wiring.sh`, `test-focus-aware-wiring.sh`, `test-u1-wiring.sh` and `test-request-queue.sh`. Find each script's exact name with `ls scripts | grep -i wiring`. Then build Debug and App Store again.

## Task 6: Windows and Linux (deep)

**Files.**
- Modify: `windows/src/island/hooks.ts`, `windows/src/island/island.ts`, `windows/src/core/state.ts`, `windows/src-tauri/src/pipe.rs` (two comments).
- Modify the tests: `windows/scripts/cat-tests/b8-expired.test.mjs`, `kitten-wiring.test.mjs`, `focus-wiring.test.mjs`, `windows/scripts/projects-tests/wiring.test.mjs`.
- Create: `windows/scripts/cat-tests/request-queue-wiring.test.mjs`.

**Interfaces.**
- Consumes `RequestQueue`, `TAURI_REQUEST_CONFIG` and `RequestEffect` (Task 3).
- Produces:
  - `State.requests: RequestQueue`
  - `State.approvalCards: Map<string, ApprovalInfo>`
  - `export function settleRequest(island: Island, requestId: string, reason: RequestLeave): void` (hooks.ts)
  - `handleHook(island, payload, stepBack?, seq?)`
- `State.pendingApproval` stays the mirror of `State.requests.first("approval")`'s card. It is written only in `syncRequests()` (hooks.ts).

**Design.**
- **Receipt order.**
  - `takeHook` takes `const seq = nextSeq()` (a module counter) as its first statement, before `stepBackOrNone`, and passes it into `handleHook`.
  - `handleHook` called without `seq` (dev `__nm.hook`) takes one itself.
  - The `late-receipt-sorts-first` case covers what the await can reorder.
- **Ack at enqueue.** Every admitted request is acked at once (`Bridge.approvalAck(requestId)`), shown or queued. Otherwise `pipe.rs`'s 800 ms `ACK_TIMEOUT` would refuse every queued request.
- **Admission** (in the `PermissionRequest` case, after the `expiredApprovals`, step-back, tagged-agent and `AskUserQuestion` breaks, which stay):
  - If the queue does not admit, `Bridge.approvalDecline(requestId)` and break (decision 4).
  - Otherwise:
    1. Build the `ApprovalInfo` as today and store it in `State.approvalCards`.
    2. `admit` with `at = Date.now()`.
    3. Ack.
    4. Arm a per-request `window.setTimeout(() => settleRequest(island, requestId, "timedOut"), 110_000)` in a `Map` (`requestTimeouts`), replacing `pendingTimeout`.
    5. `Sound.play("approval")` (decision 3).
    6. Apply the effects. `show` runs today's on-screen branch: `updateTask(CLAUDE_ID, "approval")`, pin, `island.alert("approval")` when focused, else badge and reveal. `badge` runs `State.setPillBadge(CLAUDE_ID, "approval")` and `island.reveal()`.
    7. The high-risk emote stays.
- **`settleRequest`.**
  1. Clear the request's timeout.
  2. `leave([id], reason)`.
  3. `syncRequests()`.
  4. Apply the effects:
     - `releasePill`: `updateTask(pill, "working")` and clear the badge, as `dropPendingCard` does today.
     - `ledgerAnswered`: `Hub.sk?.approvalAnswered(card.ledgerAgent ?? card.pillId, card.sessionId)`.
     - `show`: `island.setView("approval")` and keep the pin.
     - `overview` and the notes (Windows shows no note today): unpin (`State.isPinned = false; island.dropPin()`), `if (State.view === "approval") island.setView(State.defaultView())`, then `resurfaceChatApproval(island)`.
  5. `State.subagentApprovalOver(card)` for the left card.
  6. Delete the card.
  7. `State.notify()`.
- **`approval-expired`.** `expiredApprovals.remember(requestId)` stays first. If `State.requests.contains(requestId)`, call `settleRequest(island, requestId, "handedOff")`, for any position in the queue. Never decline or decide there: Rust has finished it.
- **SessionEnd.**
  - Before today's branch, run `const v = State.requests.event("SessionEnd", payload.session_id ?? "", CLAUDE_ID, "", "")`.
  - For each resolved id, `Bridge.approvalDecline(id)` (Rust is still waiting on it), clear its timeout and delete its card.
  - Apply `v.effects` through the same applier.
  - If `v.pillHeld`, skip `clearSession()` and the idle state for the Claude pill (another session still waits), as the Mac's `approvalHeld` does.
- **The decide path** (`island.ts`):
  - `Bridge.approvalDecision` stays the first line after the sound.
  - Replace the direct clears with `settleRequest(this, req.requestId, "answered")`.
  - `this.fsm.pinned = false` only when `State.requests.isEmpty`.
- **The Projects feed** (step 6.3).
  - A Claude App request behind another card is now queued in the notch, so it is a card wait, not an in-app wait. `cardlessClaudeAppHost` gets `null` as its pending id.
  - A request the queue would hand back past its cap is not fed to Projects at all (owner, 2026-11-06).
  - `cardlessClaudeAppHost` itself and `b8-projects.test.mjs` are unchanged.

**Steps.**

- [ ] **6.1 Write the failing wiring test** `request-queue-wiring.test.mjs`. It reads `hooks.ts`, `island.ts` and `state.ts` as text. Its checks:
  - "no single-card decline": `doesNotMatch(hooks, /One card, one request/)`.
  - "receipt order before the await": `hooks.indexOf("const seq = nextSeq();")` is less than `hooks.indexOf("void stepBackOrNone({")`.
  - "every admitted request is acked at enqueue": `void Bridge.approvalAck(requestId);` occurs once, after `.admit(` and before the `show` branch.
  - "a full queue declines the newest": `State.requests.admits("approval")` and `void Bridge.approvalDecline(requestId);` occur in the `PermissionRequest` case.
  - "an expiry settles any queued request": the `approval-expired` body contains `State.requests.contains(requestId)` and `settleRequest(island, requestId, "handedOff")`, and no `approvalDecision` or `approvalAck`.
  - "per-request timeouts": `requestTimeouts` is a `Map`, there is one `110_000`, and `pendingTimeout` is gone.
  - "the mirror has one writer": `State.pendingApproval =` occurs only inside `function syncRequests(`.
  - "the decide path settles": `island.ts` contains `settleRequest(this, req.requestId, "answered")`.
- [ ] **6.2 Run** `cd windows && npm run check:cat`. Expected: the new file fails.
- [ ] **6.3 Change the Projects feed.** **Find** in `windows/src/island/hooks.ts` (once):

```text
  State.projects.hook(payload, stepBack?.host ?? cardlessClaudeAppHost(payload, State.pendingApproval?.requestId ?? null));
```

Replace it with:

```ts
  // A Claude app request behind another card waits in the notch's queue (a card wait), so no pending id is passed. A request the queue would hand back past
  // its cap is no wait at all: Projects never hears of it (B1, owner 2026-11-06).
  const handedBackPastCap = payload.hook_event_name === "PermissionRequest" && !stepBack && (isClaudeDesktopTag(payload.nm_agent) || validateAgent(payload.nm_agent) === null)
    && payload.tool_name !== "AskUserQuestion" && !(payload.request_id && expiredApprovals.has(payload.request_id)) && !State.requests.countsAsWait("approval");
  if (!handedBackPastCap) State.projects.hook(payload, stepBack?.host ?? cardlessClaudeAppHost(payload, null));
```

The agent test is the one `handleHook` applies a few lines below (`fromClaudeApp ? null : validateAgent(...)`): a Claude Code or Claude app request reaches the queue, and a tagged agent's is declined without being queued. Together with the stepped-back, `AskUserQuestion` and already-expired checks, it matches the conditions under which the `PermissionRequest` case would call `admit`.
- Add to `request-queue-wiring.test.mjs` (step 6.1): "a request handed back past the cap is no Projects wait". Assert that `const handedBackPastCap =` occurs once, that it contains `State.requests.countsAsWait("approval")`, and that `if (!handedBackPastCap) State.projects.hook(` occurs once, before `const name = payload.hook_event_name`.
- `b8-projects.test.mjs` is unchanged, because `cardlessClaudeAppHost` itself does not change.

- [ ] **6.4 Stamp the order.** **Find** (once):

```text
export function takeHook(island: Island, payload: HookPayload): void {
  void stepBackOrNone({
```

Insert `  const seq = nextSeq();` between the two lines. **Find** (once) `      handleHook(island, payload, mark ?? undefined);` and replace it with `      handleHook(island, payload, mark ?? undefined, seq);`. **Find** (once) `export function handleHook(island: Island, payload: HookPayload, stepBack?: FocusMark) {` and replace it with `export function handleHook(island: Island, payload: HookPayload, stepBack?: FocusMark, seq: number = nextSeq()) {`. Add `let seqCounter = 0; function nextSeq(): number { seqCounter += 1; return seqCounter; }` beside `expiredApprovals`.

- [ ] **6.5 Timeouts and the expiry.** **Find** (once):

```text
/** Clears the approval card if no decision was made before the hook gave up. */
let pendingTimeout: number | null = null;
```

Replace it with `/** Each queued request's own 110 s (the hook gives up at 110 s): one one-shot per request, armed at arrival, never re-armed. */ const requestTimeouts = new Map<string, number>();`. **Find** (once):

```text
    if (State.pendingApproval?.requestId !== requestId) return;
    dropPendingCard(island);
```

Replace it with `    if (State.requests.contains(requestId)) settleRequest(island, requestId, "handedOff");`. Then replace the whole `dropPendingCard` function, from **Find** (once):

```text
function dropPendingCard(island: Island) {
```

(with the doc comment line above it) through the function's closing brace, ending at **Find** (once):

```text
  if (State.view === "approval") island.setView(State.defaultView());
  resurfaceChatApproval(island);
  State.notify();
}
```

Write `syncRequests()`, the effect applier and `export function settleRequest(...)` in its place.

- [ ] **6.6 The PermissionRequest case.** Replace from **Find** (once):

```text
      const requestId = payload.request_id ?? "";
      // One card, one request. A second one must never quietly replace the first
```

through **Find** (once):

```text
      pendingTimeout = window.setTimeout(() => dropPendingCard(island), 110_000);
      break;
```

with the admission path from the Design. Keep the `upsert(projectName, cwd)` call, the `Hub.sk?.explain` line, the `ApprovalInfo` fields exactly as they are, and the high-risk emote.

- [ ] **6.7 SessionEnd.** **Find** (once):

```text
    case "SessionEnd":
      if (isExternalAgent) {
```

Insert the queue's session-end handling from the Design right after `case "SessionEnd":`, and gate the Claude branch on `!v.pillHeld`.

- [ ] **6.8 The decide path.** In `windows/src/island/island.ts`, **Find** (once):

```text
        Hub.sk?.approvalAnswered(req.ledgerAgent ?? req.pillId, req.sessionId);
        State.subagentApprovalOver(req);
        State.pendingApproval = null;
        State.isPinned = false;
        this.fsm.pinned = false;
        State.updateTask("integration_claude", "working");
        State.setPillBadge("integration_claude", null);
        this.setView(State.defaultView());
```

Replace it with:

```ts
        settleRequest(this, req.requestId, "answered");   // the ledger, the kitten, the pill and the next card (B1)
        if (State.requests.isEmpty) this.fsm.pinned = false;
```

Import `settleRequest` from `./hooks.ts`. hooks.ts imports only `type Island`, so there is no runtime cycle. Check the line after the replaced block, `resurfaceChatApproval(this);`: `settleRequest` already resurfaces the chat card on `overview`, so delete that call together with its comment line `        // A chat card still queued comes back after the user's own approval.`.

- [ ] **6.9 State.** In `windows/src/core/state.ts`, **Find** (once) `  pendingApproval: ApprovalInfo | null = null;` and insert after it:

```ts
  /** Every permission request waiting on the notch, in arrival order (B1, core/requestqueue.ts). hooks.ts is its only writer; `pendingApproval` is its oldest approval's card. */
  requests = new RequestQueue(TAURI_REQUEST_CONFIG);
  /** The card of each queued request, by request id. Memory only. */
  approvalCards = new Map<string, ApprovalInfo>();
```

- [ ] **6.10 Rust comments (no behaviour change).** In `windows/src-tauri/src/pipe.rs`:
  - **Find** (once) `    /// The card is on screen and a human can act on it.` and replace it with `    /// The request is on the island (on screen, or queued behind another card) and a human can act on it.`.
  - **Find** (once) `    /// Nobody can act on it — paused, or another request already holds the card.` and replace it with `    /// Nobody can act on it — paused, a stepped-back or tagged agent's request, the queue is full, or its session ended.`.
- [ ] **6.11 Rewrite the old pins.**
  - `b8-expired.test.mjs`:
    - **Find** `  assert.match(body, /if \(State\.pendingApproval\?\.requestId !== requestId\) return;/);` and the next two lines. Assert `State.requests.contains(requestId)` and `settleRequest(island, requestId, "handedOff")` in the body, and `requestTimeouts` with `110_000` in hooks.
    - Re-anchor the line-39 and line-45 `indexOf`s on `State.requests.contains(requestId)`.
    - Re-anchor line 55's `"State.pendingApproval = {"` on `State.approvalCards.set(`.
  - `kitten-wiring.test.mjs`: **Find** `  assert.match(hooks, /State\.subagentApprovalOver\(State\.pendingApproval\);\s*State\.pendingApproval = null;/, "the 108 s timeout");` and the next line. Assert `State.subagentApprovalOver(card)` once in `settleRequest`, and `settleRequest(this, req.requestId, "answered")` in island.ts.
  - `focus-wiring.test.mjs` (lines 100 and 102) and `projects-tests/wiring.test.mjs` (line 10): change the pinned feed text to the new line from step 6.3.
- [ ] **6.12 Verify.** Run `cd windows && npm run check:cat && npm run check:projects && npm run check:sidekick && npx tsc --noEmit -p .`. Expected: all pass. Then run `npx vite`, open `http://127.0.0.1:1420/?dev`, and use `window.__nm.hook(...)` to send three `PermissionRequest`s with `request_id` r1, r2 and r3 (Tauri is absent, so the acks are no-ops). Expected: the r1 card shows, Allow brings r2 with its buttons dead for 600 ms, and so on. Record the run in the ledger.

## Task 7: Docs

**Files.** Modify `CLAUDE.md`, `docs/SPEC.md` and `windows/README.md`.

- [ ] **7.1 CLAUDE.md.** **Find** in `CLAUDE.md` (once):

```text
- `docs/SPEC.md`, `docs/INTEGRATIONS.md` — behaviour, views, states, integrations (in French).
```

Insert before it one bullet:

```markdown
- `NotchBuddy/Sources/App/RequestQueue.swift` and `windows/src/core/requestqueue.ts` — the permission-and-question queue (B1 + F11): requests wait in arrival order (the receipt number is taken before any hop or await), a question takes the screen from an approval and the approval comes back after it, a new request never displaces an older one (16 per kind; the newest past that is handed back), a request leaves when it is answered, its relay hangs up, its own session resolves it or ends, or its deadline from arrival passes (Mac 115 s approval, 120 s question; Windows/Linux 110 s), and the next card shows at once with no note. Pure rules with effects; the app carries them out. `tests/fixtures/requests/` (`reference.py` decides, `build_cases.py --check`), `docs/REQUESTS-CONTRACT.md`, `scripts/test-request-queue{,-contract,-wiring}.sh`, `windows/scripts/cat-tests/request-queue*.test.mjs`. `AppState.pendingApproval` and `pendingQuestion` are mirrors of the oldest of each kind, written only by `HookServer.publishRequests()`; Windows acks each request at enqueue. No timer of its own: each request keeps its one deadline one-shot. Windows and Linux queue approvals only (no question card there).
```

- [ ] **7.2 docs/SPEC.md.** Append at the end of the file a section `## File d'attente des demandes (B1 + F11)`. In French, matching the doc's register, it states the arrival order, the question that takes the screen, the approval that comes back with a new 600 ms guard, the hand-back past 16, the deadlines from arrival, the next card shown with no note, and the waiting question that is kept when the user changes view or folds the island.
- [ ] **7.3 windows/README.md.** In the section that lists what differs from the Mac (search for `--ask`), add one line: "Permission requests queue in arrival order (B1); there is no question card, so F11's question part is Mac-only."
- [ ] **7.4 Verify** with `bash scripts/check-versions.sh` (it is unaffected; this is a smoke check that the docs edit broke nothing it reads) and `git diff --stat`.

## Task 8: Whole-branch review

- [ ] **8.0 Dry-run the Find blocks** against the branch's base. Run the plan's own checker: `python3 <scratch>/dryrun.py docs/superpowers/plans/2026-11-06-b1-f11-request-queue.md`. The checker extracts every `**Find** in \`path\`` code block and every inline `**Find** (once) \`…\`` and asserts that each occurs once in its file (copy the checker from the planning session's scratchpad, or rewrite it in 30 lines). Expected: every block is reported `1` against the base commit.
- [ ] **8.1 Run every test:**
  - all Mac `scripts/test-*.sh` touched above
  - `scripts/check-app-binary.sh` for debug, release and appstore
  - `cd windows && npm run check:cat && npm run check:projects && npm run check:sidekick && npx tsc --noEmit -p .`
- [ ] **8.2 `nm-reviewer-deep` (Sonnet 5.5, high) plus `security-review`** over `git diff main...HEAD`. The brief names the Review Focus list, the Global constraints and these questions:
  - Can any path send allow without a click?
  - Can a hook wait past its deadline?
  - Can a closure act on a reused fd?
  - Is every `requests` mutation on the main actor?
  - Does any log carry a tool input?
- [ ] **8.3 Owner checks (owed, listed in the ledger):**
  - On a real Mac with two Claude Code sessions in two terminals: a parallel tool call from each, a question in the middle, and switching to Shelf while the question waits.
  - On Windows: two sessions, Allow on the first, the second shows.

---

## Self-review notes

- **Coverage of the brief.**

| What the brief asks | Where it is covered |
|---|---|
| order | rule; cases `fifo-two-approvals`, `late-receipt-sorts-first` |
| which card shows | `question-pushes-approval-aside`, `question-stays-put`, `strict-order-without-questionsFirst` |
| hang-up | `queued-hangup-is-silent`, `front-hangup-*`; Mac source handler, Windows `approval-expired` |
| expiry while queued | `queued-expiry-is-silent`, `prune-boundary`, the one-shots |
| session end | `session-end-clears-session`; Mac gate, Windows SessionEnd |
| focus-aware step-back | decided at arrival, before `.admit(` (pinned in Tasks 5 and 6) |
| Projects' waiting count | `projects_check.mjs` (sessions, from arrival) |
| Sidekick waiting nudge | `ledgerAnswered` cases plus `cardOnScreen` cases; Mac `ownCardShown`. The Windows `ownCard` already reads the front approval on screen and stays as it is. |

- **Nothing forbidden is needed.** There is no new timer: the per-request one-shots exist today. No hook is blocked longer, nothing is answered automatically, and nothing is restyled.
- **Known limits.**
  - Half-made picks on a question are cleared when the question comes back (it is rebuilt).
  - A request queued for most of its life shows briefly before its deadline.
- **Out of scope: a follow-up (pre-existing, not fixed by this plan).**
  - While an approval waits, the Mac drops its own session's other events that do not resolve it (`HookOrigin.pendingVerdict`'s `.holds`, today's rule).
  - With a queue, this means: when two approvals from one session wait and the first is answered, that tool's `PostToolUse` (and its diff step) is dropped while the second still waits.
  - This plan keeps today's hold rule unchanged and pins it in `event-holds-same-session`. A follow-up could let a non-resolving `PostToolUse` through, and it would change `pendingVerdict` and that case.
- **Fixed by owner decision (2026-11-06):** a request handed back past the cap is never fed to Projects (`countsAsWait`; Tasks 1, 5.7b, 6.3), so it never counts as waiting.

# The request queue contract (B1 + F11)

The rules for the permission and question requests that arrive while a card is already on screen. The Mac port (Task 2), the Windows and Linux port (Task 3) and the Mac's readers (Task 5) replay `tests/fixtures/requests/queue-cases.json`.

- `tests/fixtures/requests/reference.py` is the reference (standard library only). It replays the cases: `python3 tests/fixtures/requests/reference.py` prints `ok <name>` per case and exits 1 on the first mismatch.
- `tests/fixtures/requests/build_cases.py` writes `queue-cases.json`. The expectations are written by hand in the builder; it runs the reference and asserts them, so a reference bug fails the build. `--check` fails on drift.
- `tests/fixtures/requests/projects_check.mjs` pins "Projects counts sessions, from arrival" against `shared/projects-core.js`.
- `bash scripts/test-request-queue-contract.sh` runs all three.

If an app and a case disagree, `reference.py` decides.

## The rule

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

**Projects (not in the queue).** Projects' waiting count is the number of **sessions** with a live ask, and a card ask lives for 120 s (approval) or 130 s (question) **from arrival** (`shared/projects-core.js` `liveAsk`). A queued request is fed to Projects at arrival, like any request, so Projects needs no change. `projects_check.mjs` pins this.

## Effects

`{"do": ..., "id"?, "pill"?, "session"?}`, with `do` one of:

| do | keys | meaning |
|---|---|---|
| `show` | `id` | show this entry's card |
| `badge` | `pill` | mark the pill as having a queued request |
| `handBack` | `id` | answer this request at once (past the cap) |
| `releasePill` | `pill` | the pill has no request left |
| `ledgerAnswered` | `session` | the Sidekick ledger: this session's last approval was answered |
| `overview` | none | go back to the overview |
| `noteHandled` | `pill` | the pill's card note: handled in the terminal |
| `noteStillWaiting` | `pill` | the pill's card note: still waiting |

The note effects carry `pill` (the removed front's pill) so a port knows which card to note. The brief named only the effect's `do`; the `pill` key is this contract's choice.

## Steps in the case file

Each case is `{name, config, steps}`. Each step is `{op, ...params, expect}`:

- `admit` (`entry`): `expect` always has `front` and `order`; `admitted` and `effects` are there only when the case states them.
- `leave` (`ids`, `reason`): `expect` always has `front` and `order`; `effects` only when stated.
- `event` (`name`, `session`, `pill`, `tool`, `inputKey`): `expect` always has `front` and `order`; `resolved`, `hold`, `pillHeld` and `effects` only when stated.
- `prune` (`now`): `expect` always has `front` and `order`; `removed` and `effects` only when stated.
- `cardOnScreen` (`front`, `expanded`, `view`): `expect` has `onScreen` only (no queue).
- `countsAsWait` (`kind`): `expect` always has `counts`, `front` and `order`.

Every queue step's `expect` carries `front` (an id or `null`) and `order` (the ids in `seq` order). The other keys are the ones the case's hand expectations name; `reference.py` compares exactly the keys present.

## Case table

| name | what it pins |
|---|---|
| `fifo-two-approvals` | a1 (s1) then a2 (s2), same pill: front a1, a2 gets `badge`; answering a1 gives `ledgerAnswered s1`, `show a2` (no `releasePill`: a2 is on the same pill) |
| `answer-last-goes-overview` | single approval answered: `releasePill`, `ledgerAnswered`, `overview` |
| `same-session-pair-answer-first` | a1, a2 both s1: answering a1 gives no `ledgerAnswered` (a2 remains), `show a2`; answering a2 then gives `ledgerAnswered s1` |
| `question-pushes-approval-aside` | a question arrives while an approval is shown: the question is shown |
| `approval-returns-after-question` | leave q1 `answered` gives `show a1` |
| `question-stays-put` | q1 shown, a2 arrives: `badge`, front still q1; q2 arrives: `badge`, front still q1 |
| `strict-order-without-questionsFirst` | `questionsFirst: false`: a1 then q1 gives `badge` for q1, front a1 |
| `late-receipt-sorts-first` | admit seq 2 then seq 1: order [seq1, seq2], second admit gives `show seq1` |
| `queued-hangup-is-silent` | a1 front, a2 queued: leave a2 `handedOff` gives no screen effect and no `releasePill` |
| `front-hangup-shows-next` | leave a1 `handedOff` with a2 waiting gives `show a2`, no note |
| `front-hangup-last-notes-handled` | gives `releasePill`, `noteHandled` |
| `front-timeout-last-notes-waiting` | `prune(115000)` gives `removed [a1]`, `releasePill`, `noteStillWaiting` |
| `queued-expiry-is-silent` | q1 (s2) at 50000 shown, a1 at 0 queued behind it: `prune(115000)` removes a1 with no effects at all; front still q1 |
| `front-expiry-shows-next` | a1 at 0 shown, a2 at 50000 queued: `prune(115000)` removes a1 and gives `show a2`, no note |
| `prune-boundary` | `prune(114999)` removes nothing; `prune(115000)` removes |
| `question-leaves-to-overview` | a question front leaving with nothing else (answered, handedOff or timed out) gives `releasePill`, `overview`, never a note |
| `cap-hands-back-newest` | 16 approvals admitted; the 17th gives `admitted false`, `handBack a17`; the order keeps a1..a16; a question is still admitted |
| `cap-hand-back-is-no-projects-wait` | with 16 approvals queued: `countsAsWait(approval)` gives `false` and `countsAsWait(question)` gives `true`; after a1 leaves `answered`, `countsAsWait(approval)` gives `true` again |
| `empty-queue-counts` | on an empty queue, `countsAsWait` gives `true` for both kinds |
| `event-resolves-matching-only` | a1 (Bash, k1) and a2 (Bash, k2), same s1: PostToolUse(Bash, k2) resolves a2 only, `hold false` |
| `event-holds-same-session` | PreToolUse from s1 with a1 waiting: `resolved []`, `hold true` |
| `event-other-session-passes` | an event from s2 on the same pill: `resolved []`, `hold false`, `pillHeld true` |
| `session-end-clears-session` | a1, a2 (s1) and a3 (s2): SessionEnd s1 resolves a1 and a2, `show a3`, `pillHeld true` |
| `stop-resolves-question` | q1 (s1): Stop s1 resolves q1, `releasePill`, `overview` |
| `event-other-pill-untouched` | an event on `agent_codex` leaves `integration_claude` entries alone |
| `card-on-screen` | (`approval`, expanded, `approval`) true; (`approval`, expanded, `shelf`) false; (`question`, collapsed, `question`) false; (null, expanded, `approval`) false |
| `tauri-approval-expiry-110s` | the Windows and Linux approval lifetime: `prune(109999)` removes nothing, `prune(110000)` removes |
| `unknown-id-is-ignored` | `leave` of an id not in the queue removes nothing and gives no effect |
| `event-question-never-holds` | a question (q1, s1) front, PreToolUse from s1: `resolved []`, `hold false` (only an approval holds), `pillHeld true`, no effects |
| `ties-by-id` | two entries with equal `seq` (b, then a): the order is sorted by id, `[a, b]`, and the later admit of a shows it |
| `session-end-one-release-per-pill` | two approvals of one pill and session (a1, a2) both resolved by SessionEnd: exactly one `releasePill`, then `noteHandled` |

## Platforms

- The Mac gets the approval queue, the question queue, F11 and the event gate over every queued item.
- Windows and Linux get the approval queue. They have no question card and no `--ask` hook (`windows/README.md`), so F11's question part does not apply there. An expiry sends nothing; a session end or overflow sends a decline.
- A clicked answer is the only thing that allows or denies. A timeout or hang-up never sends allow.

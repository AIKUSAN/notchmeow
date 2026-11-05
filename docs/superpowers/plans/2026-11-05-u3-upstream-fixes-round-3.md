# U3: Upstream fixes, round 3: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Port, by hand, the confirmed gaps among rows F4 to F17 of the upstream survey of 2026-11-04 (`.claude/archive/coucou-update-2026-11-04.md`, section 2):
- (F4) the relay's listener outlives a failed accept (Mac) or a failed pipe connect (Windows);
- (F6) the finished card names the agent that finished, not "Claude Code" for everyone (Mac and Windows/Linux);
- (F7) a finish or an error stays quiet while the session's own app is in front (Mac);
- (F13) the island's own text fields take no Writing Tools button, which macOS 15 puts by the notch (Mac);
- (F17) Stripe adds up one currency, GitHub counts stars past the first 100 repositories (Mac and Windows/Linux), and n8n does not replay a past run at launch (Mac).

**Architecture:** Each fix is a small pure rule plus its call sites:
- `HookListen.swift` (new): what the accept loop does after a failed accept.
- `SessionStepText.finishedLabel` and its Windows twin `finishedLabel` in `windows/src/core/steps.ts`.
- `FocusAware.quietEnd` (pure) and `FocusAwareApp.endInFront` (the app side), which reuse FocusAware's host and frontmost check and keep its single read of the frontmost app.
- One SwiftUI helper, `islandWritingTools(inWindow:)`.
- `ServiceTotals.swift` (new) and its Rust twins in `integrations.rs`.

The call sites are pinned by a new `scripts/test-u3-wiring.sh` and a new `windows/scripts/cat-tests/u3-wiring.test.mjs`.

**Tech stack:** Swift 6 (`swiftc` test programs), TypeScript (node's test runner), Rust through `windows/scripts/cargo-linux.sh` (Docker), Bash.

**Base: U3 branches from `main` after B8 (`b8/cards-for-every-agent`, head `799bd1ab`) is merged.**
- B8 touches `HookServer.swift`, `IslandViewContent.swift`, `windows/src-tauri/src/pipe.rs`, `CLAUDE.md` and `windows/README.md`. The find texts for those five files were written against `main` (30de9337) with B8's diff `264a0f6c..799bd1ab` applied. The patch applies cleanly, so this is the tree that the merge gives. They also occur exactly once in B8's head `799bd1ab` itself.
- Every other file's find texts were written against `main` 30de9337. B8 does not touch any of them.
- Before Task 1, run the dry-run script in the appendix against the worktree. If B8's merged tree differs from `799bd1ab` (B8 got more commits, or the merge was resolved by hand) and any find text no longer occurs exactly once, stop and report. Do not guess.

**Rules for every task:**
- **Port by hand.** Never `git merge`, `cherry-pick` or check out an upstream ref, and never add an upstream remote. Never read or copy Coucou's assets, character or wardrobe code.
- **Frozen identity strings.** `nm-hook`, `nm.sock`, `notchmeow-hook`, `nm_agent`, the pill IDs and the `NotchMeow` folders are never renamed.
- **Never block an agent.** A relay that gets no answer exits fast. Nothing in U3 changes what the relay waits for.
- **Every allow or deny needs an explicit click.** Nothing here answers a request.
- **0 % CPU while hidden.** No new timer, poll or observer. The 100 ms pause in Task 1 runs only after a failed accept, on the listener's own thread. The frontmost read in Task 3 happens once per Stop or StopFailure event, only with the switch on and a known host.
- **Never restyle shipped views.** F6 changes words only. F13 changes no layout, colour or size.
- **The Mac gets at least what Windows/Linux gets.**
- **Tests use only fakes and temp folders.** Nothing reads or writes the real `~/.claude`, `~/.gemini` or `~/.codex`. Every Swift test script sets `NM_LOG_DIR` to a temp folder.
- **Rust:** only through `windows/scripts/cargo-linux.sh` with `--target-dir /repo/windows/target/u3`. Windows-only (`#[cfg(windows)]`) code is type-checked with `windows/scripts/cargo-windows-check.sh --target-dir /repo/windows/target/win-u3`. Running it is owed to CI (`windows-tests.yml`).
- **Builds** use `CODE_SIGNING_ALLOWED=NO`.
- **Before every commit:** run `git rev-parse --show-toplevel` and `git branch --show-current`. The first must print this worktree's folder, the second `u3/upstream-fixes-round-3`.
- **Commits:** use `git commit -F <file>`, end the message with the model's `Co-Authored-By:` trailer, and never push.

**Models (CLAUDE.md, "Working with AI agents"):**

| Task | Agent | Model, effort |
|---|---|---|
| 1. F4 | `nm-implementer` (multi-file: Swift, Rust, two new scripts, CI) | Haiku 5.5, high |
| 2. F6 | `nm-implementer-light` (given code) | Haiku 5.5, medium |
| 3. F7 | `nm-implementer` | Haiku 5.5, high |
| 4. F13 | `nm-implementer-light` (given code) | Haiku 5.5, medium |
| 5. F17 | `nm-implementer` (Swift and Rust) | Haiku 5.5, high |
| 6. Whole-branch review | `nm-reviewer-deep` (trigger 4) | Sonnet 5.5, high |

- Every task gets an `nm-reviewer` pass (Haiku 5.5, high).
- A task that Haiku fails twice moves to `nm-implementer-deep` (Sonnet 5.5, high, trigger 2), and the ledger names the trigger.
- Coders load `ponytail:ponytail`, `superpowers:test-driven-development` and `superpowers:verification-before-completion`. Reviewers load `ponytail:ponytail-review` and `code-review-and-quality`.
- Before Task 4, context7 confirms that `View.writingToolsBehavior(_:)` and `WritingToolsBehavior.automatic` and `.disabled` exist for macOS 15. Send only the API name.

## Verify table

Evidence lines are in the merged base (main + B8), except where a row says "main".

| Row | Our file:line evidence | Gap | Task |
|---|---|---|---|
| F4 Mac | `HookServer.swift:251` `guard clientFD >= 0 else { break }`: one failed `accept` ends the listener thread for good, and every later hook goes unanswered until a relaunch. | **yes** | Task 1 |
| F4 Windows | `pipe.rs:83-86`: a failed `connect()` sleeps 200 ms and retries the same broken instance forever. | **yes** | Task 1 |
| F4 Windows, reopen | `pipe.rs:88-94`: `cannot reopen the relay pipe` returns and ends the listener. Upstream left this path as it is. | not now (Owner decision 4) | none |
| F4 Linux | `pipe.rs` (Linux `start`, main `pipe.rs:133-137`): a failed `accept` sleeps 200 ms and continues. | no | none |
| F5 Mac | A read source takes the card down when the relay hangs up, for the approval (`HookServer.swift:739-745`), the question (`:1024-1030`) and the chat's approval (`:838-840`). | no | none |
| F5 Windows | B8 2c54b644: `decide_or_hang_up` and `approval-expired` (`pipe.rs`, `island/hooks.ts`). Windows holds no question on the pipe; only `PermissionRequest` waits. | covered by B8 | none |
| B8 Task 4b (Mac timeout keyed on the token) | B8 9b70b2b5: `HookServer.swift:752-756` checks `pendingApproval?.token`. | covered by B8 | none |
| F6 Mac | `IslandViewContent.swift:772` `AgentWho(task: state.focusTask, label: "Claude Code finished")` | **yes** | Task 2 |
| F6 Windows/Linux | `windows/src/views/views.ts:498` (main) `agentWho(State.focusTask, "Claude Code finished")` | **yes** | Task 2 |
| F7 Mac | `HookServer.swift:484` and `:494`: Stop and StopFailure always play a sound and open the card. FocusAware covers requests only (`FocusAwareApp.stepBack`). | **yes** | Task 3 |
| F7 Windows/Linux | Not checked: Mac only in this plan (Owner decision 1d). | later pass | none |
| F12 | `DesktopCatPanel.swift:21` (main) `hidesOnDeactivate = false`. | no | none |
| F13 | No `writingToolsBehavior` anywhere. The island's fields: `IslandViewContent.swift:569` (the Question card's "Your answer…"), `:1197` (the Mail body), `:1486` (the chat field, shared with the pop-out window through `inWindow`), `:4836` (`MailField`), and `CompanionViews.swift:246` (main; the conversation rename field, inside the chat). | **yes** | Task 4 |
| F15 | Upstream c68a39e is Windows-only: the survey's "M" tag was wrong. It restores the front that upstream's "alerts from every pill" borrows. Neither of our apps has that feature (no `restoreAlertFocus` or `alertsFromAllPills`). The Mac's one borrow, the approval card's, gives the front back at `HookServer.swift:86` and `:798`. | no (feature absent) | none |
| F17 Stripe | `StripePoller.swift:58-62` (main) and `integrations.rs:157-176` (main) add up every bucket whatever its currency. | **yes**, both | Task 5 |
| F17 GitHub | `GithubPoller.swift:59-75` (main) and `integrations.rs:296-317` (main) read one page of 100. | **yes**, both | Task 5 |
| F17 n8n, Mac | `N8nPoller.swift:11` (main): `lastExecutionId = ""`, so the newest finished run plays its sound and badge at every launch (`:87-101`). | **yes** | Task 5 |
| F17 n8n, Windows/Linux | `integrations.rs:128-134` (main): `is_new` fills the first id silently. Upstream's `limit=10` and the run dates feed a run list that our Mac does not have. | no | none |

## Owner decisions (answered 2026-11-05: all four as recommended)

1. **F7: what stays quiet, and where.**
   - a. Is it under the same switch, `island.focusAware` (Settings → General → Island)? **Recommended: yes.** Turning it off brings every sound and card back.
   - b. What changes? **Recommended:** no sound and no card. The pill still gets its finished or error badge, as upstream does. The alternative, the sound only, leaves a card the user did not need.
   - c. Which events? **Recommended: Stop and StopFailure only.** The rate-limit sound, SessionStart's work sound and n8n's finishes stay as they are.
   - d. Which platforms? **Recommended: Mac only now.** Windows and Linux get it in the later Windows/Linux pass, with F9, F16, F18 and F19, through the existing `foreground_app` read.
2. **F6: what the finished card says.** AgentWho shows the pill's name, then the label. The Cursor, Codex and Claude Code pills carry the project's name. **Recommended:** name the agent from the catalog unless the pill's name already is the agent's, ignoring case:
   - "● my-app Cursor finished"
   - "● Gemini CLI finished"
   - "● my-app Claude Code finished", which is unchanged.

   One awkward case is pinned by a test, for the owner to see: when Gemini sends events while its pill is off in Settings, the pill is made with the tag `gemini` as its name. The card then reads "● gemini Gemini CLI finished".

   Upstream's version says plain "finished" for any agent ("● my-app finished"), which hides who finished. If the owner picks upstream's version, Task 2 passes `agent: nil` for every pill but Claude Code's.
3. **F13: the pop-out chat window.** **Recommended:** it keeps Writing Tools (`.automatic`), because the button there lands next to its own window. Only the island's fields turn it off (`.disabled`).
4. **F4: the Windows "cannot reopen the relay pipe" path.** **Recommended: leave it.** It needs a failure to create a pipe instance, which is rare (resource exhaustion), and upstream left it. A retry there would be a new failure-time loop that holds the connected client.

## Task 0: Worktree

- [ ] Confirm that B8 is merged: `git merge-base --is-ancestor 799bd1ab main` succeeds. If it fails, stop: U3 waits for B8.
- [ ] From the repo root, run `git worktree add .claude/worktrees/u3 -b u3/upstream-fixes-round-3 main`. Then work only inside `.claude/worktrees/u3`.
- [ ] Save the appendix's script outside the repo, in the session's scratchpad (`<scratchpad>/u3-dry-run.py`), and run `python3 -I <scratchpad>/u3-dry-run.py docs/superpowers/plans/2026-11-05-u3-upstream-fixes-round-3.md .`. Every line must print `ok` and the last line `0 bad`. Otherwise stop and report.

## Task 1: F4, the relay's listener outlives a failed accept or connect

**Why.**
- **Mac:** `accept` can fail for reasons that pass: an interrupted call, a client that hung up before it was accepted, or a full descriptor table under many hooks. Today the first failure ends the loop, and every later hook goes unanswered until the app relaunches. Each relay still exits fast, so Claude Code asks in the terminal, but the notch goes silent.
- **Windows:** a pipe instance whose `connect` failed never connects again, and the loop retries it forever (upstream 16ebb5a, #853).

**Files:**
- Create `NotchBuddy/Sources/App/HookListen.swift`, `tests/HookListenTests.swift`, `scripts/test-hook-listen.sh` and `scripts/test-u3-wiring.sh`.
- Modify `NotchBuddy/Sources/App/HookServer.swift` (merged base), `windows/src-tauri/src/pipe.rs` (merged base) and `.github/workflows/build.yml` (main).
- XcodeGen picks up `Sources/App/` by folder. Run `xcodegen` and add nothing to `project.yml`.

**`NotchBuddy/Sources/App/HookListen.swift` (complete):**

```swift
import Foundation

/// What the relay socket's accept loop does after `accept` fails (upstream 16ebb5a, #853). The loop used to end at the first failure, and every hook after it went
/// unanswered until the app was relaunched. Pure: the errno in, the step out.
enum HookListen {
    enum AfterFailedAccept: Equatable, Sendable { case retry, pauseThenRetry, stop }

    /// The pause after a failure that is not transient (a full descriptor table, no buffers), so a lasting one cannot spin the listener's thread.
    static let pauseMicroseconds: UInt32 = 100_000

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
```

**`tests/HookListenTests.swift` (complete):**

```swift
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
        CT.finish()
    }
}
```

**`scripts/test-hook-listen.sh` (complete):**

```bash
#!/usr/bin/env bash
# The relay listener's rule after a failed accept (HookListen.swift, upstream #853). Its call site in HookServer is pinned by scripts/test-u3-wiring.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-hook-listen.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs
swiftc -swift-version 6 NotchBuddy/Sources/App/HookListen.swift tests/CatTestSupport.swift tests/HookListenTests.swift -o "$TEST_DIR/hook-listen-tests"
"$TEST_DIR/hook-listen-tests"
```

**`scripts/test-u3-wiring.sh` (complete as Task 1 writes it; later tasks insert lines before its `echo` line):**

```bash
#!/usr/bin/env bash
# Where the app calls the pure rules of "upstream fixes, round 3" (U3), pinned as source text: the relay listener (F4), the finished card's words (F6), the quiet
# finishes (F7), the island's Writing Tools (F13) and the service totals (F17). Each line is a check that fails, naming itself, when the text is gone.
set -euo pipefail
cd "$(dirname "$0")/.."
A=NotchBuddy/Sources/App
pass=0; fail=0
has()   { if grep -qF -- "$3" "$2"; then pass=$((pass + 1)); echo "✓ $1"; else fail=$((fail + 1)); echo "✗ $1: [$3] not found in $2"; fi; }
hasnt() { if grep -qF -- "$3" "$2"; then fail=$((fail + 1)); echo "✗ $1: [$3] must not be in $2"; else pass=$((pass + 1)); echo "✓ $1"; fi; }
lines() { local n; n=$(grep -cF -- "$3" "$2" || true); if [ "$n" -eq "$4" ]; then pass=$((pass + 1)); echo "✓ $1"; else fail=$((fail + 1)); echo "✗ $1: [$3] on $n lines of $2, want $4"; fi; }

# F4: the relay's listener outlives a failed accept (Mac) or a failed connect (Windows).
hasnt "a failed accept no longer ends the Mac listener"      $A/HookServer.swift "guard clientFD >= 0 else { break }"
has   "the accept loop asks the rule"                        $A/HookServer.swift "switch HookListen.afterFailedAccept(errno: code) {"
has   "a lasting failure pauses on the listener's own thread" $A/HookServer.swift "case .pauseThenRetry: usleep(HookListen.pauseMicroseconds); continue"
has   "a failed pipe instance is replaced by a fresh one"    windows/src-tauri/src/pipe.rs "if let Ok(fresh) = ServerOptions::new().create(&name) {"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
```

Find in `NotchBuddy/Sources/App/HookServer.swift`:
```swift
            let clientFD = Darwin.accept(fd, nil, nil)
            guard clientFD >= 0 else { break }
```
Replace with:
```swift
            let clientFD = Darwin.accept(fd, nil, nil)
            guard clientFD >= 0 else {
                // A failed accept never ends the listener (upstream #853): only a socket that is gone does (HookListen).
                let code = errno
                switch HookListen.afterFailedAccept(errno: code) {
                case .retry: continue
                case .pauseThenRetry: usleep(HookListen.pauseMicroseconds); continue
                case .stop:
                    NSLog("HookServer: the relay socket stopped accepting (errno \(code))")
                    return
                }
            }
```

Find in `windows/src-tauri/src/pipe.rs`:
```rust
            if server.connect().await.is_err() {
                tokio::time::sleep(Duration::from_millis(200)).await;
                continue;
            }
```
Replace with:
```rust
            if server.connect().await.is_err() {
                // A failed instance never connects again (upstream #853): listen on a fresh one, made before the
                // old one is dropped, so a listening instance always exists.
                if let Ok(fresh) = ServerOptions::new().create(&name) {
                    server = fresh;
                }
                tokio::time::sleep(Duration::from_millis(200)).await;
                continue;
            }
```

Find in `.github/workflows/build.yml`:
```yaml
      - name: Hook ownership (only NotchMeow's own nm-hook entries are touched)
        run: bash scripts/test-hook-ownership.sh
```
Replace with:
```yaml
      - name: Hook ownership (only NotchMeow's own nm-hook entries are touched)
        run: bash scripts/test-hook-ownership.sh

      - name: Relay listener after a failed accept (HookListen)
        run: bash scripts/test-hook-listen.sh

      - name: "U3 wiring (source pins: relay listener, finished words, quiet finishes, Writing Tools, service totals)"
        run: bash scripts/test-u3-wiring.sh
```

- [ ] Write `tests/HookListenTests.swift` and `scripts/test-hook-listen.sh`. Run `bash scripts/test-hook-listen.sh` and see it fail to compile (no `HookListen`).
- [ ] Write `scripts/test-u3-wiring.sh`. Run it and see its four pins fail: three in `HookServer.swift`, one in `pipe.rs`.
- [ ] Create `HookListen.swift`. Then `bash scripts/test-hook-listen.sh` passes.
- [ ] Make the `HookServer.swift` and `pipe.rs` edits. Then `bash scripts/test-u3-wiring.sh` passes.
- [ ] `bash scripts/test-hook-relay.sh`, `bash scripts/test-u1-wiring.sh` and `bash scripts/test-focus-aware-wiring.sh` still pass.
- [ ] `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds, and so does the same with `-scheme NotchMeowAppStore`.
- [ ] Rust:
  - `windows/scripts/cargo-linux.sh test --target-dir /repo/windows/target/u3 -p notchmeow pipe::` passes. This covers the Linux path and B8's tests; the edit is Windows-only.
  - `windows/scripts/cargo-windows-check.sh --target-dir /repo/windows/target/win-u3` succeeds. Running the Windows path is owed to CI.
- [ ] Make the `build.yml` edit.
- [ ] Commit: `fix(hooks): the relay listener outlives a failed accept or pipe connect`.

## Task 2: F6, the finished card names the agent that finished

**Why.** `FinishedView` says "Claude Code finished" for every pill, and Windows' twin does the same (upstream dae7bba, #593). The rule follows Owner decision 2: name the agent unless the pill's name already is the agent's, ignoring case. A pill with no agent to name says only "finished".

**Files:**
- Modify `NotchBuddy/Sources/App/SessionStepText.swift` (main), `NotchBuddy/Sources/App/IslandViewContent.swift` (merged base), `tests/SessionStepTextTests.swift` (main), `windows/src/core/steps.ts` (main), `windows/src/views/views.ts` (main) and `scripts/test-u3-wiring.sh` (Task 1's).
- Create `windows/scripts/cat-tests/u3-wiring.test.mjs`.

Find in `NotchBuddy/Sources/App/SessionStepText.swift`:
```swift
    /// Collapses whitespace so a multi-line command stays one ticker row.
```
Replace with:
```swift
    // MARK: - The finished card

    /// The finished card's words after the pill's name (AgentWho draws the name first): the agent is named unless the pill's own name already is it, case aside
    /// (upstream #593 said "Claude Code finished" for every agent). With no agent to name, "finished". The Windows twin is `finishedLabel` in `windows/src/core/steps.ts`.
    static func finishedLabel(agent: String?, pillName: String?) -> String {
        guard let agent, !agent.isEmpty, agent.lowercased() != pillName?.lowercased() else { return "finished" }
        return "\(agent) finished"
    }

    /// Collapses whitespace so a multi-line command stays one ticker row.
```

Find in `tests/SessionStepTextTests.swift`:
```swift
        check("a Codex plan", step("update_plan", [:]), "Tasks")
```
Replace with:
```swift
        check("a Codex plan", step("update_plan", [:]), "Tasks")

        let fin = SessionStepText.finishedLabel
        check("Claude Code's pill, named for its project", fin("Claude Code", "my-app"), "Claude Code finished")
        check("Claude Code's pill before a project names it", fin("Claude Code", "Claude Code"), "finished")
        check("an agent's pill named for its project", fin("Cursor", "my-app"), "Cursor finished")
        check("an agent's pill whose name is the agent's", fin("Gemini CLI", "Gemini CLI"), "finished")
        check("case aside", fin("Deepseek", "deepseek"), "finished")
        check("no agent to name (an unlisted agent's pill)", fin(nil, "deepseek"), "finished")
        check("an empty name is no name", fin("", "my-app"), "finished")
        check("no pill in front: the old words", fin("Claude Code", nil), "Claude Code finished")
        check("a listed agent's pill made by its own events, named by its tag (Owner decision 2)", fin("Gemini CLI", "gemini"), "Gemini CLI finished")
```

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
struct FinishedView: View {
    @ObservedObject var state: AppState
```
Replace with:
```swift
struct FinishedView: View {
    @ObservedObject var state: AppState

    /// The agent the finished card names (U3, upstream #593): the pill's catalog name, nil for a pill the catalog does not list, and Claude Code when no pill is in front.
    private var finishedAgent: String? {
        guard let task = state.focusTask else { return "Claude Code" }
        return PillCatalog.definition(for: task.id)?.name
    }
```

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
                AgentWho(task: state.focusTask, label: "Claude Code finished")
```
Replace with:
```swift
                AgentWho(task: state.focusTask, label: SessionStepText.finishedLabel(agent: finishedAgent, pillName: state.focusTask?.name))
```

Append to the end of `windows/src/core/steps.ts`:
```ts

/** The finished card's words after the pill's name (agentWho draws the name first): the agent is named unless the pill's own name already is it, case aside (upstream #593). With no agent to name, "finished". The Mac's `SessionStepText.finishedLabel`. */
export function finishedLabel(agent: string | null, pillName: string | null | undefined): string {
  if (!agent || agent.toLowerCase() === (pillName ?? "").toLowerCase()) return "finished";
  return `${agent} finished`;
}
```

Find in `windows/src/views/views.ts`:
```ts
import { finishedAction } from "../core/openagent.ts";
```
Replace with:
```ts
import { finishedAction } from "../core/openagent.ts";
import { finishedLabel } from "../core/steps.ts";
```

Find in `windows/src/views/views.ts`:
```ts
      who.append(agentWho(State.focusTask, "Claude Code finished"));
```
Replace with:
```ts
      // The agent is named once (U3, upstream #593): Claude Code's pill says Claude Code, an agent's pill its agent; a pill that is no agent's says only "finished".
      const t = State.focusTask;
      const agent = !t ? "Claude Code" : t.id === "integration_claude" || t.id.startsWith("agent_") ? agentLabel(t.id) : null;
      who.append(agentWho(t, finishedLabel(agent, t?.name ?? null)));
```

**`windows/scripts/cat-tests/u3-wiring.test.mjs` (complete as Task 2 writes it; Task 5 appends one test):**

```js
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import { finishedLabel } from "../../src/core/steps.ts";

// U3 (upstream fixes, round 3) on Windows and Linux: the finished card's words, and pins that hold the Rust and TypeScript twins to the Mac's.
const read = (rel) => fs.readFileSync(new URL(`../../${rel}`, import.meta.url), "utf8");
const repo = (rel) => fs.readFileSync(new URL(`../../../${rel}`, import.meta.url), "utf8");

test("the finished card names the agent once: the Mac's cases (SessionStepTextTests)", () => {
  assert.equal(finishedLabel("Claude Code", "my-app"), "Claude Code finished");
  assert.equal(finishedLabel("Claude Code", "Claude Code"), "finished");
  assert.equal(finishedLabel("Cursor", "my-app"), "Cursor finished");
  assert.equal(finishedLabel("Gemini CLI", "Gemini CLI"), "finished");
  assert.equal(finishedLabel("Deepseek", "deepseek"), "finished");
  assert.equal(finishedLabel(null, "deepseek"), "finished");
  assert.equal(finishedLabel("", "my-app"), "finished");
  assert.equal(finishedLabel("Claude Code", null), "Claude Code finished");
  assert.equal(finishedLabel("Gemini CLI", "gemini"), "Gemini CLI finished");
});

test("the finished card asks the rule on both apps, and the Mac's rule says the same words", () => {
  const views = read("src/views/views.ts");
  assert.ok(!views.includes('"Claude Code finished"'), "no hard-coded label in views.ts");
  assert.ok(views.includes("who.append(agentWho(t, finishedLabel(agent, t?.name ?? null)));"));
  const swift = repo("NotchBuddy/Sources/App/SessionStepText.swift");
  assert.ok(swift.includes('return "\\(agent) finished"'));
  assert.ok(swift.includes('agent.lowercased() != pillName?.lowercased() else { return "finished" }'));
});
```

Insert before the line `echo "$pass passed, $fail failed"` in `scripts/test-u3-wiring.sh`:
```bash
# F6: the finished card names the agent once.
hasnt "no hard-coded finished label on the Mac"   $A/IslandViewContent.swift 'label: "Claude Code finished"'
has   "the finished card asks the rule"           $A/IslandViewContent.swift "SessionStepText.finishedLabel(agent: finishedAgent, pillName: state.focusTask?.name)"
has   "the agent is the pill's catalog name"      $A/IslandViewContent.swift "return PillCatalog.definition(for: task.id)?.name"
```

- [ ] Tests first: add the `SessionStepTextTests` cases, write `u3-wiring.test.mjs` and add the wiring lines. Each fails: `bash scripts/test-session-steps.sh` (no `finishedLabel`), `cd windows && npm run check:cat` (no export) and `bash scripts/test-u3-wiring.sh`.
- [ ] Make the code edits. Then all three pass.
- [ ] `cd windows && npx --no-install tsc --noEmit` succeeds. This is the type check that `npm run build` runs first; do not run the full build.
- [ ] The Debug build succeeds (`CODE_SIGNING_ALLOWED=NO`).
- [ ] Commit: `fix(island): the finished card names the agent that finished`.

## Task 3: F7, a finish or an error stays quiet while the session's app is in front (Mac)

**Why.** If the user is looking at the terminal, VS Code, Cursor, Codex or the Claude app that runs the session, the finish is already in front of them. Today the island still plays a sound and opens the card (upstream 9e95732).

The rule follows Owner decision 1. FocusAware's own pieces decide it:
- the switch;
- `FocusAware.host`, the session's app;
- `FocusAware.decide`, the match against the frontmost app.

It applies to Stop and StopFailure only. The pill still gets its badge, and nothing else changes: no mark, no note and no log. The frontmost app is still read in one place, `FocusAwareApp.frontmostBundleId()`, so `FocusAwareWiringTests`' count of one still holds.

**Files:**
- Modify `NotchBuddy/Sources/App/FocusAware.swift` (main), `NotchBuddy/Sources/App/FocusAwareApp.swift` (main), `NotchBuddy/Sources/App/HookServer.swift` (merged base), `tests/FocusAwareTests.swift` (main), `CLAUDE.md` (merged base), `docs/superpowers/specs/2026-10-17-focus-awareness-design.md` (main), `windows/README.md` (merged base) and `scripts/test-u3-wiring.sh`.

Find in `NotchBuddy/Sources/App/FocusAware.swift`:
```swift
    static func decide(enabled: Bool, host: Host?, frontmost: () -> String?) -> Bool {
        guard enabled, let host else { return false }
        return matches(host, frontmost: frontmost())
    }
```
Replace with:
```swift
    static func decide(enabled: Bool, host: Host?, frontmost: () -> String?) -> Bool {
        guard enabled, let host else { return false }
        return matches(host, frontmost: frontmost())
    }

    /// The turn-ending events that stay quiet while the session's own app is in front (U3, upstream 9e95732).
    static let quietEndEvents: Set<String> = ["Stop", "StopFailure"]

    /// A finish or an error the user already sees: one of `quietEndEvents`, under the same switch, host and match as a step-back. `frontmost` is read only when the
    /// event is one of them and `decide` would read it.
    static func quietEnd(event: String, enabled: Bool, host: Host?, frontmost: () -> String?) -> Bool {
        guard quietEndEvents.contains(event) else { return false }
        return decide(enabled: enabled, host: host, frontmost: frontmost)
    }
```

Find in `NotchBuddy/Sources/App/FocusAwareApp.swift`:
```swift
        #if APPSTORE
        let githubBuild = false
        #else
        let githubBuild = true
        #endif
        let host = FocusAware.host(route: route, rawAgent: rawAgent, termProgram: termProgram, bundleId: bundleId, githubBuild: githubBuild)
        // The only read of the frontmost app: only when the setting is on and the session's host is known (FocusAware.decide).
        guard FocusAware.decide(enabled: true, host: host, frontmost: { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }) else { return nil }
```
Replace with:
```swift
        let host = FocusAware.host(route: route, rawAgent: rawAgent, termProgram: termProgram, bundleId: bundleId, githubBuild: githubBuild)
        // The frontmost app is read only when the setting is on and the session's host is known (FocusAware.decide).
        guard FocusAware.decide(enabled: true, host: host, frontmost: { frontmostBundleId() }) else { return nil }
```

Find in `NotchBuddy/Sources/App/FocusAwareApp.swift`:
```swift
        appendAppLog("nm.log", "\(kind == .permission ? "PermissionRequest" : "Question") stepped back [\(pillId)]")
        return mark
    }
}
```
Replace with:
```swift
        appendAppLog("nm.log", "\(kind == .permission ? "PermissionRequest" : "Question") stepped back [\(pillId)]")
        return mark
    }

    /// A turn's end (Stop, StopFailure) from a session whose own app is in front (U3, upstream 9e95732): the user already sees it, so HookServer gives the pill its
    /// badge with no sound and no card. Same switch, host and match as `stepBack`; the frontmost app is read only for those two events. No mark, no log, nothing kept.
    static func endInFront(event: String, payload: [String: Any], route: HookOrigin.Route) -> Bool {
        guard FocusAware.quietEndEvents.contains(event) else { return false }
        let host = FocusAware.host(route: route, rawAgent: payload["nm_agent"] as? String ?? "", termProgram: payload["term_program"] as? String ?? "",
                                   bundleId: payload["bundle_id"] as? String ?? "", githubBuild: githubBuild)
        return FocusAware.quietEnd(event: event, enabled: AppState.shared.focusAware, host: host, frontmost: { frontmostBundleId() })
    }

    #if APPSTORE
    private static let githubBuild = false
    #else
    private static let githubBuild = true
    #endif

    /// The one place the frontmost app is read (FocusAwareWiringTests counts it).
    private static func frontmostBundleId() -> String? { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }
}
```
If Swift 6 refuses the closure because of actor isolation, mark `frontmostBundleId` `nonisolated`. Make no other change.

Find in `NotchBuddy/Sources/App/HookServer.swift`:
```swift
            SoundEngine.shared.play("finish")
            if focused {
                expandIfNeeded(to: .finished)
            } else {
```
Replace with:
```swift
            // The session's own app is in front: the finish is already in view, so the pill takes its badge with no sound and no card (U3, upstream 9e95732).
            let endInFront = FocusAwareApp.endInFront(event: name, payload: payload, route: route)
            if !endInFront { SoundEngine.shared.play("finish") }
            if focused && !endInFront {
                expandIfNeeded(to: .finished)
            } else {
```

Find in `NotchBuddy/Sources/App/HookServer.swift`:
```swift
            state.updateTask(id: agentId, state: .error)
            SoundEngine.shared.play("error")
            if focused {
                expandIfNeeded(to: .error)
            } else {
```
Replace with:
```swift
            state.updateTask(id: agentId, state: .error)
            // As Stop: an error in the app in front takes only its badge (U3).
            let endInFront = FocusAwareApp.endInFront(event: name, payload: payload, route: route)
            if !endInFront { SoundEngine.shared.play("error") }
            if focused && !endInFront {
                expandIfNeeded(to: .error)
            } else {
```

Find in `tests/FocusAwareTests.swift`:
```swift
        CT.check("a mark made now ends in 600 s", F.lapseMs(markAt: 1000, now: 1000, nowMs: 0), 600_000)
```
Replace with:
```swift
        CT.check("a mark made now ends in 600 s", F.lapseMs(markAt: 1000, now: 1000, nowMs: 0), 600_000)

        CT.section("a turn's end stays quiet while the session's own app is in front (U3, upstream 9e95732)")
        var endReads = 0
        let term: () -> String? = { endReads += 1; return "com.apple.Terminal" }
        let other: () -> String? = { endReads += 1; return "com.apple.Safari" }
        CT.check("the quiet events", F.quietEndEvents, ["Stop", "StopFailure"])
        CT.checkTrue("a Stop in front is quiet", F.quietEnd(event: "Stop", enabled: true, host: .app("com.apple.Terminal"), frontmost: term))
        CT.checkTrue("a StopFailure in front is quiet", F.quietEnd(event: "StopFailure", enabled: true, host: .app("com.apple.Terminal"), frontmost: term))
        CT.check("each read the frontmost app once", endReads, 2)
        CT.checkTrue("another app in front: not quiet", !F.quietEnd(event: "Stop", enabled: true, host: .app("com.apple.Terminal"), frontmost: other))
        CT.checkTrue("the VS Code family in front", F.quietEnd(event: "Stop", enabled: true, host: .vscodeFamily, frontmost: { "com.microsoft.VSCode" }))
        endReads = 0
        CT.checkTrue("the switch off: not quiet", !F.quietEnd(event: "Stop", enabled: false, host: .app("com.apple.Terminal"), frontmost: term))
        CT.checkTrue("no host: not quiet", !F.quietEnd(event: "Stop", enabled: true, host: nil, frontmost: term))
        CT.checkTrue("another event is never quiet", !F.quietEnd(event: "Notification", enabled: true, host: .app("com.apple.Terminal"), frontmost: term))
        CT.checkTrue("nor a request (stepBack's own)", !F.quietEnd(event: "PermissionRequest", enabled: true, host: .app("com.apple.Terminal"), frontmost: term))
        CT.check("none of those read the frontmost app", endReads, 0)
```

Find in `CLAUDE.md`:
```text
Tests: `scripts/test-focus-aware.sh`, `scripts/test-focus-aware-wiring.sh`; picture: `scripts/render-focus-aware.sh`.
```
Replace with:
```text
Tests: `scripts/test-focus-aware.sh`, `scripts/test-focus-aware-wiring.sh`; picture: `scripts/render-focus-aware.sh`. Quiet finishes (U3, Mac): under the same switch, a Stop or StopFailure from a session whose own app is in front plays no sound and opens no card; the pill takes its badge (`FocusAware.quietEnd`, `FocusAwareApp.endInFront`; the frontmost app is read once per such event, in the same one place).
```

Find in `docs/superpowers/specs/2026-10-17-focus-awareness-design.md`:
```text
the frontmost app is read once per request, at the moment it arrives, and nowhere else.
```
Replace with:
```text
the frontmost app is read once per request, at the moment it arrives, and nowhere else. U3 (2026-11-05, Mac) adds one more moment: once per Stop or StopFailure, under the same switch and host, so a finish in the app in front is quiet (badge only).
```

Find in `windows/README.md`:
```text
The setting is General → Island, `focusAware` in `settings.json`.
```
Replace with:
```text
The setting is General → Island, `focusAware` in `settings.json`. Quiet finishes (on the Mac, a finish or an error from the session's own app in front plays no sound and opens no card) are Mac-only for now.
```

Insert before the line `echo "$pass passed, $fail failed"` in `scripts/test-u3-wiring.sh`:
```bash
# F7: a finish or an error in the app in front is quiet (Stop and StopFailure only; FocusAware's one read of the frontmost app).
lines "Stop and StopFailure each ask FocusAware"        $A/HookServer.swift "let endInFront = FocusAwareApp.endInFront(event: name, payload: payload, route: route)" 2
has   "the finish sound waits for the check"           $A/HookServer.swift 'if !endInFront { SoundEngine.shared.play("finish") }'
has   "the error sound waits for the check"            $A/HookServer.swift 'if !endInFront { SoundEngine.shared.play("error") }'
lines "neither card opens in front"                    $A/HookServer.swift "if focused && !endInFront {" 2
lines "the frontmost app is read in one place"         $A/FocusAwareApp.swift "NSWorkspace.shared.frontmostApplication" 1
hasnt "the pure rule reads nothing of the system"      $A/FocusAware.swift "NSWorkspace"
```

- [ ] Tests first: add the `FocusAwareTests` cases and the wiring lines. They fail: `bash scripts/test-focus-aware.sh` does not compile, and `bash scripts/test-u3-wiring.sh` fails.
- [ ] Make the code edits. Then `bash scripts/test-focus-aware.sh`, `bash scripts/test-focus-aware-wiring.sh` and `bash scripts/test-u3-wiring.sh` pass.
- [ ] `cd windows && npm run check:cat` passes. `focusaware.test.mjs` reads `FocusAware.swift`'s constants.
- [ ] The Debug and `NotchMeowAppStore` builds succeed (`CODE_SIGNING_ALLOWED=NO`).
- [ ] Make the `CLAUDE.md` and spec edits.
- [ ] Commit: `feat(focus-aware): a finish or an error in the app in front stays quiet (Mac)`.

## Task 4: F13, no Writing Tools button on the island's text fields (Mac)

**Why.** On macOS 15, a focused text field in the island shows the Writing Tools button, and the system places it by the notch over the island (upstream 27602be and 16fb32f, #936). Upstream's final fix is the opt-out only. Do not port 27602be's key-window changes: 16fb32f reverted them because they broke the island's shortcuts and its Question field.

Our island has more fields than upstream's. The rule follows Owner decision 3: the pop-out chat window (`PromptView(inWindow: true)`) keeps Writing Tools. The deployment target is macOS 15.0 (`project.yml`), so no availability check is needed.

**Files:** modify `NotchBuddy/Sources/App/IslandViewContent.swift` (merged base), `NotchBuddy/Sources/App/CompanionViews.swift` (main) and `scripts/test-u3-wiring.sh`.

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
struct MailField: View {
```
Replace with:
```swift
extension View {
    /// The island's own text fields take no Writing Tools: on macOS 15 its button lands by the notch, over the island (upstream #936). The chat's pop-out window keeps it.
    func islandWritingTools(inWindow: Bool = false) -> some View {
        writingToolsBehavior(inWindow ? .automatic : .disabled)
    }
}

struct MailField: View {
```

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
```
Replace with:
```swift
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .islandWritingTools()
```

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
                            .focused($otherFieldFocused)
```
Replace with:
```swift
                            .focused($otherFieldFocused)
                            .islandWritingTools()
```

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
                TextEditor(text: $bodyText)
                    .scrollContentBackground(.hidden)
```
Replace with:
```swift
                TextEditor(text: $bodyText)
                    .scrollContentBackground(.hidden)
                    .islandWritingTools()
```

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
                        .focused($focused)
                        .onSubmit { sendMessage() }
```
Replace with:
```swift
                        .focused($focused)
                        .islandWritingTools(inWindow: inWindow)
                        .onSubmit { sendMessage() }
```

Find in `NotchBuddy/Sources/App/IslandViewContent.swift`:
```swift
                    ConversationListPane(state: state)
```
Replace with:
```swift
                    ConversationListPane(state: state, inWindow: inWindow)
```

Find in `NotchBuddy/Sources/App/CompanionViews.swift`:
```swift
struct ConversationListPane: View {
    @ObservedObject var state: AppState
```
Replace with:
```swift
struct ConversationListPane: View {
    @ObservedObject var state: AppState
    /// In the chat's pop-out window: its rename field keeps Writing Tools (U3).
    var inWindow = false
```

Find in `NotchBuddy/Sources/App/CompanionViews.swift`:
```swift
                TextField("Name", text: $draft)
                    .textFieldStyle(.plain)
```
Replace with:
```swift
                TextField("Name", text: $draft)
                    .textFieldStyle(.plain)
                    .islandWritingTools(inWindow: inWindow)
```

Insert before the line `echo "$pass passed, $fail failed"` in `scripts/test-u3-wiring.sh`:
```bash
# F13: the island's text fields take no Writing Tools; the chat's pop-out window keeps it.
has   "the one helper"                                  $A/IslandViewContent.swift "writingToolsBehavior(inWindow ? .automatic : .disabled)"
lines "Question, Mail body, Mail fields, chat field"    $A/IslandViewContent.swift ".islandWritingTools(" 4
has   "the chat field keeps it in the window"           $A/IslandViewContent.swift ".islandWritingTools(inWindow: inWindow)"
has   "the conversation list knows where it is"         $A/IslandViewContent.swift "ConversationListPane(state: state, inWindow: inWindow)"
has   "the rename field too"                            $A/CompanionViews.swift ".islandWritingTools(inWindow: inWindow)"
lines "no other place sets the behaviour"               $A/IslandViewContent.swift "writingToolsBehavior(" 1
```

- [ ] Add the wiring lines. They fail.
- [ ] Make the edits. Then `bash scripts/test-u3-wiring.sh` passes.
- [ ] The Debug and `NotchMeowAppStore` builds succeed (`CODE_SIGNING_ALLOWED=NO`).
- [ ] `bash scripts/test-companion-wiring.sh` still passes. Run `bash scripts/render-companion.sh` once and check that the pictures look as before: the helper changes nothing drawn.
- [ ] Commit: `fix(island): no Writing Tools button on the island's own text fields`.

## Task 5: F17, service totals (Stripe and GitHub on both apps, n8n on the Mac)

**Why.**
- **Stripe** adds up every balance bucket and labels the sum with the first bucket's currency, so 100 EUR and 100 USD read as 200 EUR (upstream ba298ec, #860).
- **GitHub** reads one page of 100 repositories, so stars past the first 100 are missing (upstream affaedb, #862).
- **n8n on the Mac** starts with an empty last id, so the newest finished run plays its sound and badge again at every launch (upstream 75473d1, #861). Windows' `is_new` already fills the first id silently. The Mac now does the same, and nothing more: upstream's `limit=10` and run dates feed a run list that our Mac does not have.

**Failure behaviour is kept per app.** On the Mac, a failed page publishes nothing, so the last count stays, as one failed read did before. On Windows, a failed page ends the count where it is (page 1 failing gives 0, as before).

**Rate.** At most 50 pages, every 5 minutes, is 600 GitHub requests an hour in the worst case, against GitHub's 5,000.

**Files:**
- Create `NotchBuddy/Sources/App/ServiceTotals.swift`, `tests/ServiceTotalsTests.swift` and `scripts/test-service-totals.sh`.
- Modify `NotchBuddy/Sources/App/StripePoller.swift`, `GithubPoller.swift` and `N8nPoller.swift` (main), `windows/src-tauri/src/integrations.rs` (main), `.github/workflows/build.yml` (main), `scripts/test-u3-wiring.sh` and `windows/scripts/cat-tests/u3-wiring.test.mjs`.

**`NotchBuddy/Sources/App/ServiceTotals.swift` (complete):**

```swift
import Foundation

/// The service pills' sums, pure (upstream #860, #862, #861). The Windows twins are `stripe_balance`, `github_pages` and `repo_stars` in
/// `windows/src-tauri/src/integrations.rs`; n8n's rule is that file's `is_new`.
enum ServiceTotals {
    /// Stripe: the available and pending buckets in the first bucket's currency, added up, so 100 EUR and 100 USD never read as 200 EUR. Nil when no bucket names a currency.
    static func stripeBalance(_ json: [String: Any]) -> (amount: Int, currency: String)? {
        let buckets = (json["available"] as? [[String: Any]] ?? []) + (json["pending"] as? [[String: Any]] ?? [])
        guard let currency = buckets.first?["currency"] as? String else { return nil }
        let amount = buckets.filter { ($0["currency"] as? String) == currency }.compactMap { $0["amount"] as? Int }.reduce(0, +)
        return (amount, currency)
    }

    static let githubPageSize = 100
    /// 5,000 repositories at most: with the stats read every 5 minutes, at most 600 requests an hour of GitHub's 5,000.
    static let githubMaxPages = 50

    /// How many pages of `githubPageSize` the owned repositories fill, between 1 and `githubMaxPages`.
    static func githubPages(totalRepos: Int) -> Int { max(1, min(githubMaxPages, (totalRepos + githubPageSize - 1) / githubPageSize)) }

    /// The stars of one page of repositories; a repository with no count adds nothing.
    static func repoStars(_ repos: [[String: Any]]) -> Int { repos.reduce(0) { $0 + (($1["stargazers_count"] as? Int) ?? 0) } }

    /// The page to read after `page`: only when it came back full and the count says there are more. Nil ends the count.
    static func githubNextPage(after page: Int, pageCount: Int, totalRepos: Int) -> Int? {
        pageCount >= githubPageSize && page < githubPages(totalRepos: totalRepos) ? page + 1 : nil
    }

    /// n8n: whether a finished execution is announced (sound, badge). The first one seen after launch is only remembered, so a run from before launch is never
    /// replayed; the Windows twin's `is_new` does the same.
    static func n8nAnnounces(previous: String?, id: String) -> Bool { previous.map { $0 != id } ?? false }
}
```

**`tests/ServiceTotalsTests.swift` (complete):**

```swift
import Foundation

// The service pills' sums (ServiceTotals.swift). Run through scripts/test-service-totals.sh; nothing here reaches the network.

@main
enum ServiceTotalsTests {
    typealias S = ServiceTotals

    @MainActor static func main() {
        CT.section("Stripe: one currency, the first bucket's (upstream #860)")
        let mixed: [String: Any] = [
            "available": [["amount": 10000, "currency": "eur"], ["amount": 5000, "currency": "usd"]] as [[String: Any]],
            "pending": [["amount": 2000, "currency": "eur"], ["amount": 3000, "currency": "usd"]] as [[String: Any]],
        ]
        CT.check("the euros only", S.stripeBalance(mixed)?.amount, 12000)
        CT.check("labelled in euros", S.stripeBalance(mixed)?.currency, "eur")
        let one: [String: Any] = [
            "available": [["amount": 700, "currency": "usd"]] as [[String: Any]],
            "pending": [["amount": 300, "currency": "usd"]] as [[String: Any]],
        ]
        CT.check("one currency: available and pending add up", S.stripeBalance(one)?.amount, 1000)
        let pendingOnly: [String: Any] = ["available": [] as [[String: Any]], "pending": [["amount": 50, "currency": "gbp"]] as [[String: Any]]]
        CT.check("pending only", S.stripeBalance(pendingOnly)?.currency, "gbp")
        CT.checkTrue("no bucket: nothing", S.stripeBalance([:]) == nil)
        CT.checkTrue("a bucket with no currency: nothing", S.stripeBalance(["available": [["amount": 5]] as [[String: Any]]]) == nil)

        CT.section("GitHub: stars past the first 100 repositories (upstream #862)")
        CT.check("the page size", S.githubPageSize, 100)
        CT.check("the cap", S.githubMaxPages, 50)
        CT.check("no repositories: one page", S.githubPages(totalRepos: 0), 1)
        CT.check("a count below zero: one page", S.githubPages(totalRepos: -3), 1)
        CT.check("100: one page", S.githubPages(totalRepos: 100), 1)
        CT.check("101: two pages", S.githubPages(totalRepos: 101), 2)
        CT.check("250: three pages", S.githubPages(totalRepos: 250), 3)
        CT.check("5,000: fifty pages", S.githubPages(totalRepos: 5000), 50)
        CT.check("9,999: still fifty", S.githubPages(totalRepos: 9999), 50)
        CT.check("stars add up; a repository with no count adds nothing",
                 S.repoStars([["stargazers_count": 42], ["stargazers_count": 10], ["name": "x"], ["stargazers_count": 0]]), 52)
        CT.check("a full first page of 250 goes on", S.githubNextPage(after: 1, pageCount: 100, totalRepos: 250), 2)
        CT.check("and the second", S.githubNextPage(after: 2, pageCount: 100, totalRepos: 250), 3)
        CT.check("the last page ends it", S.githubNextPage(after: 3, pageCount: 100, totalRepos: 250), nil)
        CT.check("a short page ends it", S.githubNextPage(after: 1, pageCount: 40, totalRepos: 250), nil)
        CT.check("a count of 100 reads one page", S.githubNextPage(after: 1, pageCount: 100, totalRepos: 100), nil)
        CT.check("never past fifty pages", S.githubNextPage(after: 50, pageCount: 100, totalRepos: 9999), nil)

        CT.section("n8n: a run from before launch is never replayed (upstream #861; Windows' is_new)")
        CT.checkTrue("the first finished run seen is only remembered", !S.n8nAnnounces(previous: nil, id: "41"))
        CT.checkTrue("the same run again: nothing", !S.n8nAnnounces(previous: "41", id: "41"))
        CT.checkTrue("a new run is announced", S.n8nAnnounces(previous: "41", id: "42"))
        CT.finish()
    }
}
```

**`scripts/test-service-totals.sh` (complete):**

```bash
#!/usr/bin/env bash
# The service pills' sums (ServiceTotals.swift: Stripe's one currency, GitHub's pages, n8n's first run). The pollers' calls are pinned by scripts/test-u3-wiring.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-service-totals.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs
swiftc -swift-version 6 NotchBuddy/Sources/App/ServiceTotals.swift tests/CatTestSupport.swift tests/ServiceTotalsTests.swift -o "$TEST_DIR/service-totals-tests"
"$TEST_DIR/service-totals-tests"
```

Find in `NotchBuddy/Sources/App/StripePoller.swift`:
```swift
            // Sum available + pending so recent charges show up immediately
            let available = json["available"] as? [[String: Any]] ?? []
            let pending   = json["pending"]   as? [[String: Any]] ?? []
            let allBuckets = available + pending
            guard let currency = (allBuckets.first)?["currency"] as? String else { return }
            let amount = allBuckets.compactMap { $0["amount"] as? Int }.reduce(0, +)
```
Replace with:
```swift
            // Sum available + pending in the first bucket's currency only, so recent charges show up at once and two currencies never add up (upstream #860)
            guard let balance = ServiceTotals.stripeBalance(json) else { return }
            let amount = balance.amount, currency = balance.currency
```

Find in `NotchBuddy/Sources/App/GithubPoller.swift`:
```swift
    private func fetchStars(token: String, totalRepos: Int) {
        guard let url = URL(string: "https://api.github.com/user/repos?per_page=100&affiliation=owner&sort=pushed") else { return }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: req) { data, response, _ in
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data, code == 200,
                  let repos = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return }

            let totalStars = repos.reduce(0) { $0 + (($1["stargazers_count"] as? Int) ?? 0) }
            DispatchQueue.main.async {
                AppState.shared.githubStats = GitHubStats(totalRepos: totalRepos, totalStars: totalStars)
            }
        }.resume()
    }
```
Replace with:
```swift
    /// Reads the owned repositories a page of 100 at a time, one after the other, and adds their stars (upstream #862: one page counted only the first 100).
    /// At most `ServiceTotals.githubMaxPages` pages. A failed page publishes nothing: the last count stays, as a failed read did before.
    private func fetchStars(token: String, totalRepos: Int, page: Int = 1, starsSoFar: Int = 0) {
        guard let url = URL(string: "https://api.github.com/user/repos?per_page=\(ServiceTotals.githubPageSize)&affiliation=owner&sort=pushed&page=\(page)") else { return }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: req) { [weak self] data, response, _ in
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data, code == 200,
                  let repos = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return }

            let totalStars = starsSoFar + ServiceTotals.repoStars(repos)
            if let next = ServiceTotals.githubNextPage(after: page, pageCount: repos.count, totalRepos: totalRepos) {
                self?.fetchStars(token: token, totalRepos: totalRepos, page: next, starsSoFar: totalStars)
                return
            }
            DispatchQueue.main.async {
                AppState.shared.githubStats = GitHubStats(totalRepos: totalRepos, totalStars: totalStars)
            }
        }.resume()
    }
```

Find in `NotchBuddy/Sources/App/N8nPoller.swift`:
```swift
    private var lastExecutionId: String = ""
```
Replace with:
```swift
    /// Nil until the first finished execution is seen after launch: that one is only remembered, never replayed (ServiceTotals.n8nAnnounces).
    private var lastExecutionId: String? = nil
```

Find in `NotchBuddy/Sources/App/N8nPoller.swift`:
```swift
            self.lastExecutionId = id
            let success = status == "success"
```
Replace with:
```swift
            let announce = ServiceTotals.n8nAnnounces(previous: self.lastExecutionId, id: id)
            self.lastExecutionId = id
            guard announce else {
                self.n8nLog("First execution seen id=\(id) — remembered, not replayed")
                return
            }
            let success = status == "success"
```

Find in `windows/src-tauri/src/integrations.rs`:
```rust
async fn poll_stripe(app: AppHandle) {
```
Replace with:
```rust
/// The available and pending buckets in the first bucket's currency, added up (upstream #860: 100 EUR and 100 USD read as 200 EUR). The Mac's
/// `ServiceTotals.stripeBalance`; no bucket reads as 0 EUR, as before.
fn stripe_balance(json: &Value) -> (i64, String) {
    let buckets: Vec<&Value> = ["available", "pending"]
        .iter()
        .filter_map(|k| json.get(*k).and_then(Value::as_array))
        .flatten()
        .collect();
    let currency = buckets
        .first()
        .and_then(|b| b.get("currency"))
        .and_then(Value::as_str)
        .unwrap_or("eur")
        .to_string();
    let amount: i64 = buckets
        .iter()
        .filter(|b| b.get("currency").and_then(Value::as_str) == Some(currency.as_str()))
        .filter_map(|b| b.get("amount").and_then(Value::as_i64))
        .sum();
    (amount, currency)
}

async fn poll_stripe(app: AppHandle) {
```

Find in `windows/src-tauri/src/integrations.rs`:
```rust
            let json: Value = r.json().await.unwrap_or(json!({}));
            let mut buckets: Vec<Value> = Vec::new();
            for k in ["available", "pending"] {
                if let Some(arr) = json.get(k).and_then(Value::as_array) {
                    buckets.extend(arr.iter().cloned());
                }
            }
            let currency = buckets
                .first()
                .and_then(|b| b.get("currency"))
                .and_then(Value::as_str)
                .unwrap_or("eur")
                .to_string();
            let amount: i64 = buckets
                .iter()
                .filter_map(|b| b.get("amount").and_then(Value::as_i64))
                .sum();
            (amount, currency)
```
Replace with:
```rust
            let json: Value = r.json().await.unwrap_or(json!({}));
            stripe_balance(&json)
```

Find in `windows/src-tauri/src/integrations.rs`:
```rust
async fn poll_github(app: AppHandle) {
```
Replace with:
```rust
const GITHUB_PAGE_SIZE: usize = 100;
/// 5,000 repositories at most; the Mac's `ServiceTotals.githubMaxPages`.
const GITHUB_MAX_PAGES: i64 = 50;

/// How many pages of 100 the owned repositories fill, between 1 and GITHUB_MAX_PAGES (upstream #862: one page counted only the first 100).
fn github_pages(total_repos: i64) -> i64 {
    ((total_repos + 99) / 100).clamp(1, GITHUB_MAX_PAGES)
}

/// The stars of one page of repositories; one with no count adds nothing.
fn repo_stars(repos: &[Value]) -> i64 {
    repos.iter().filter_map(|r| r.get("stargazers_count").and_then(Value::as_i64)).sum()
}

async fn poll_github(app: AppHandle) {
```

Find in `windows/src-tauri/src/integrations.rs`:
```rust
    let repos = http
        .get("https://api.github.com/user/repos?per_page=100&affiliation=owner&sort=pushed")
        .header("Authorization", format!("Bearer {token}"))
        .header("Accept", "application/vnd.github+json")
        .header("User-Agent", "NotchMeow")
        .send()
        .await;
    let stars: i64 = match repos {
        Ok(r) if r.status().is_success() => r
            .json::<Value>()
            .await
            .ok()
            .and_then(|v| v.as_array().cloned())
            .map(|list| {
                list.iter()
                    .filter_map(|r| r.get("stargazers_count").and_then(Value::as_i64))
                    .sum()
            })
            .unwrap_or(0),
        _ => 0,
    };

    emit(&app, IntegrationUpdate {
        id: "integration_github",
        data: json!({ "totalRepos": public + private, "totalStars": stars }),
```
Replace with:
```rust
    // A page of 100 at a time, one after the other, at most GITHUB_MAX_PAGES. A failed page ends the count where it is (page 1 failing gives 0, as before).
    let total_repos = public + private;
    let mut stars: i64 = 0;
    for page in 1..=github_pages(total_repos) {
        let url = format!("https://api.github.com/user/repos?per_page={GITHUB_PAGE_SIZE}&affiliation=owner&sort=pushed&page={page}");
        let response = http
            .get(&url)
            .header("Authorization", format!("Bearer {token}"))
            .header("Accept", "application/vnd.github+json")
            .header("User-Agent", "NotchMeow")
            .send()
            .await;
        let Ok(r) = response else { break };
        if !r.status().is_success() {
            break;
        }
        let Ok(list) = r.json::<Vec<Value>>().await else { break };
        stars += repo_stars(&list);
        if list.len() < GITHUB_PAGE_SIZE {
            break;
        }
    }

    emit(&app, IntegrationUpdate {
        id: "integration_github",
        data: json!({ "totalRepos": total_repos, "totalStars": stars }),
```

Append to the end of `windows/src-tauri/src/integrations.rs`. The file has no test module today; check with `grep -n "cfg(test)" windows/src-tauri/src/integrations.rs`, which must print nothing. If it prints a line, add the tests inside that module instead.
```rust

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stripe_balance_sums_one_currency() {
        let payload = json!({
            "available": [{ "amount": 10000, "currency": "eur" }, { "amount": 5000, "currency": "usd" }],
            "pending": [{ "amount": 2000, "currency": "eur" }, { "amount": 3000, "currency": "usd" }]
        });
        assert_eq!(stripe_balance(&payload), (12000, "eur".to_string()));
    }

    #[test]
    fn stripe_balance_with_no_bucket_is_zero_euros_as_before() {
        assert_eq!(stripe_balance(&json!({})), (0, "eur".to_string()));
    }

    #[test]
    fn github_pages_are_bounded() {
        for (total, pages) in [(-3, 1), (0, 1), (1, 1), (100, 1), (101, 2), (250, 3), (5000, 50), (9999, 50)] {
            assert_eq!(github_pages(total), pages, "{total} repositories");
        }
    }

    #[test]
    fn repo_stars_skips_a_repo_with_no_count() {
        let repos = vec![
            json!({ "stargazers_count": 42 }),
            json!({ "stargazers_count": 10 }),
            json!({ "name": "x" }),
            json!({ "stargazers_count": 0 }),
        ];
        assert_eq!(repo_stars(&repos), 52);
    }
}
```

Find in `.github/workflows/build.yml`:
```yaml
      - name: Hook ownership (only NotchMeow's own nm-hook entries are touched)
        run: bash scripts/test-hook-ownership.sh
```
Replace with:
```yaml
      - name: Hook ownership (only NotchMeow's own nm-hook entries are touched)
        run: bash scripts/test-hook-ownership.sh

      - name: Service totals (Stripe's one currency, GitHub's pages, n8n's first run)
        run: bash scripts/test-service-totals.sh
```
Task 1 leaves these two lines in place, so they still occur exactly once.

Insert before the line `echo "$pass passed, $fail failed"` in `scripts/test-u3-wiring.sh`:
```bash
# F17: the service pollers ask the pure sums.
has   "Stripe adds up one currency"                     $A/StripePoller.swift "guard let balance = ServiceTotals.stripeBalance(json) else { return }"
hasnt "no sum across currencies"                        $A/StripePoller.swift 'allBuckets.compactMap { $0["amount"] as? Int }'
has   "GitHub reads the next page"                      $A/GithubPoller.swift "ServiceTotals.githubNextPage(after: page, pageCount: repos.count, totalRepos: totalRepos)"
has   "n8n remembers the first run"                     $A/N8nPoller.swift "ServiceTotals.n8nAnnounces(previous: self.lastExecutionId, id: id)"
has   "Windows: Stripe's one currency"                  windows/src-tauri/src/integrations.rs "stripe_balance(&json)"
has   "Windows: GitHub's pages"                         windows/src-tauri/src/integrations.rs "for page in 1..=github_pages(total_repos) {"
```

Append to the end of `windows/scripts/cat-tests/u3-wiring.test.mjs`:
```js

test("GitHub's page size and cap are the Mac's on Windows and Linux (ServiceTotals)", () => {
  const swift = repo("NotchBuddy/Sources/App/ServiceTotals.swift");
  const rust = read("src-tauri/src/integrations.rs");
  assert.match(swift, /static let githubPageSize = 100\b/);
  assert.match(swift, /static let githubMaxPages = 50\b/);
  assert.match(rust, /const GITHUB_PAGE_SIZE: usize = 100;/);
  assert.match(rust, /const GITHUB_MAX_PAGES: i64 = 50;/);
});
```

- [ ] Tests first: write `ServiceTotalsTests.swift`, `test-service-totals.sh`, the Rust test module, the wiring lines and the node test. Each fails.
- [ ] Create `ServiceTotals.swift` and make the edits. Then these pass:
  - `bash scripts/test-service-totals.sh`
  - `bash scripts/test-u3-wiring.sh`
  - `cd windows && npm run check:cat`
  - `windows/scripts/cargo-linux.sh test --target-dir /repo/windows/target/u3 -p notchmeow integrations::`
- [ ] `windows/scripts/cargo-linux.sh clippy --target-dir /repo/windows/target/u3 -p notchmeow` adds no warning in `integrations.rs`.
- [ ] The Debug and `NotchMeowAppStore` builds succeed (`CODE_SIGNING_ALLOWED=NO`).
- [ ] Make the `build.yml` edit.
- [ ] Commit: `fix(services): Stripe sums one currency, GitHub counts every page, n8n never replays a past run`.

## Checkpoint: the owner tries the real app (after Task 5, before Task 6)

The worktree session pings the main session with `SendMessage`. The owner runs a Debug build from the worktree and checks:

1. **F6.** Let a Gemini CLI turn finish with its pill in front: the card reads "● Gemini CLI finished". A Claude Code turn still reads "● <project> Claude Code finished". If Cursor or Codex is set up, its card reads "● <project> Cursor finished".
2. **F7.** With Settings → General → Island → Focus aware on, run Claude Code in Terminal and keep Terminal in front until it finishes: no sound, no card, and the pill shows its finished badge. Put another app in front for the next turn: the sound and the card come back. Turn Focus aware off: the sound and the card come back even with Terminal in front.
3. **F13.** Open the chat in the island and click its field: no Writing Tools button by the notch. Check the Question card's "Other…" field and Mail the same way. Pop the chat out: its field still offers Writing Tools.
4. **F17**, where the owner has the accounts:
   - A Stripe test-mode account with two currencies shows only the first currency's sum.
   - A GitHub account with more than 100 owned repositories shows the full star count.
   - Relaunching with n8n set up plays no finish sound for an old run.
5. **F4.** There is nothing to try by hand; the tests and the source pins cover it.

## Task 6: Whole-branch review

- [ ] Run `nm-reviewer-deep` (Sonnet 5.5, high, trigger 4) on `git diff main...HEAD`, with `ponytail:ponytail-review`, `code-review-and-quality` and `security-review`, for the relay listener (Task 1) and the network calls (Task 5).
- [ ] Run the `pr-review-toolkit:silent-failure-hunter` agent beside it. Tasks 1 and 5 change failure paths.
- [ ] Run `antislop-code` on the diff.
- [ ] Report to the main session:
  - the commits;
  - every test line named above, with pass or fail as printed;
  - the CI-owed Windows run of `pipe.rs`;
  - anything not run.

  The owner decides the merge. Nothing is pushed.

## Done means

- A failed `accept` no longer ends the Mac's relay listener, and a failed Windows pipe connect gets a fresh instance (`test-hook-listen.sh`, `test-u3-wiring.sh`, `cargo-windows-check.sh`).
- The finished card names the agent that finished, on both apps (`test-session-steps.sh`, `u3-wiring.test.mjs`).
- On the Mac, a Stop or StopFailure from the session's own app in front plays no sound and opens no card, under the Focus aware switch. The frontmost app is still read in one place (`test-focus-aware.sh`, `test-focus-aware-wiring.sh`, `test-u3-wiring.sh`).
- The island's text fields show no Writing Tools button, and the chat's pop-out window keeps it (`test-u3-wiring.sh`).
- Stripe sums one currency and GitHub counts every page, on both apps, and the Mac's n8n never replays a run from before launch (`test-service-totals.sh`, `cargo test … integrations::`, `u3-wiring.test.mjs`).
- Every test named above passes, and the new scripts run in CI (`build.yml`). Nothing reads or writes a real agent config.

## Appendix: the dry-run script

Every `Find in` block above must occur exactly once in its file. Run the script with the plan and a tree root: the worktree in Task 0, or any copy of the merged base.

```python
#!/usr/bin/env python3
# U3 plan dry run: every "Find in `path`" block of the plan occurs exactly once in <root>/<path>.
# Usage: python3 -I u3-dry-run.py <plan.md> <tree root>
import pathlib, re, sys

plan = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
root = pathlib.Path(sys.argv[2])
blocks = re.compile(r"^Find in `([^`]+)`:\n```[a-z]*\n(.*?)\n```$", re.M | re.S)
bad = total = 0
for m in blocks.finditer(plan):
    path, text = m.group(1), m.group(2)
    f = root / path
    n = f.read_text(encoding="utf-8").count(text) if f.exists() else -1
    total += 1
    ok = n == 1
    bad += 0 if ok else 1
    print(("ok   " if ok else "BAD  ") + f"{path}: {n}  [{text.splitlines()[0].strip()[:72]}]")
print(f"{total} blocks, {bad} bad")
sys.exit(1 if bad else 0)
```

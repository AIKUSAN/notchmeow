# B8: Permission and question cards for every coding agent that can take an answer: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show the notch's permission card, and on the Mac the question card, for every coding agent whose hook protocol can take an answer from the hook, including Claude Code sessions started from the Claude desktop app. Today the notch sends those Claude App requests back to the app. Agents whose protocol cannot take an answer keep stepping back, and the plan says which ones and why. The owner asked for this on 2026-11-05: "plan B8 as a follow-up; we want that on every coding agent, not just VS Code".

**Architecture.** The Mac decides "card or step back" in one pure rule, `HookOrigin.answersAskAtOnce(route:rawAgent:)` (`NotchBuddy/Sources/App/HookOrigin.swift:107`). Today it returns true for a tagged agent and for a Claude App session. B8 keeps that function's name and both call sites (`HookServer.swift:665` and `:983`), and changes only its body: a Claude App session no longer answers "ask" at once. That keeps five wiring pins valid untouched (`FocusAwareWiringTests` 45/51/79, `ProjectsWiringTests` 86/89, `HookOriginWiringTests` 28, `test-u1-wiring.sh` 110). Four smaller Mac fixes follow from it:
- The relay's `--ask` branch tags Claude App questions too.
- The card's notes and the pill's tap name the Claude app, not "the terminal".
- The Sidekick hears the click under its own key for the session.
- The Projects contract stops calling every Claude App ask an in-app wait.

On Windows and Linux, `island/hooks.ts` stops declining Claude App requests. Upstream F5 (#857) is ported there with one addition, the relay hang-up, so that a card the relay no longer waits for is taken down. Windows and Linux have no question card and no `--ask` hook (`windows/README.md:327`), so B8 adds none there. The Mac-primary rule allows that.

**Tech stack:** Swift 6 (`swiftc` test programs and the app), Python 3 (the two embedded relays and their test), Node (the shared contract, `node --test`), TypeScript (the Tauri page), Rust through `windows/scripts/cargo-linux.sh` (Docker), Bash.

**Base.** A new branch `b8/cards-for-every-agent` in a git worktree, made from `main` at the moment the plan starts. This plan was dry-run against `main` at `8231a27a`. Every find text below was checked to occur exactly once in that tree; the one deliberate exception, which occurs twice, is marked. Line numbers are those of `8231a27a`. **If a find text no longer occurs exactly once, stop and report; do not guess.**

**U2 is in flight** (`u2/upstream-fixes-f1-f3`). It edits `HookServer.swift` at about lines 1215 to 1580 (hook install and detection), `IslandViewContent.swift` near 2153 and 4983, `AI/Core/ClaudeChatApproval.swift`, and the Claude Code engine.
- It does not touch any find text in this plan, but it shifts the line numbers of everything in `HookServer.swift` after about line 1215. That includes both embedded relays (from line 1931 on), which Task 2 edits. Trust the find texts, not the line numbers, there.
- Before Task 1, run `git log --oneline main -5` and `git branch --list 'u2/*'`. If U2 has merged, re-run the find-text checks for Task 2 (step 2.0) and Task 3 (step 3.0). Report any change before going on.
- Task 3's lines 620 to 1042 (the two request handlers) and `IslandViewContent.swift:548` sit outside U2's ranges.

**Rules for every task.**
- **Clicks.** Every allow, deny or answer still comes only from an explicit click on the card. `ApprovalClickGuard`'s 600 ms (Mac) and `windows/src/views/clickguard.ts` apply unchanged.
- **Unanswerable requests.** A request NotchMeow cannot answer is never answered allow. It gets "ask" on the Mac and a decline on Windows/Linux, as today.
- **Never block.** A relay that gets no answer exits as fast as today; no timeout in this plan grows.
- **No restyle.** No shipped view changes its look; the one word change (owner decision 6) keeps the link's style.
- **Frozen IDs.** Pill IDs (`integration_claude`, `agent_claude-desktop`, `agent_codex`, `agent_cursor`), the tag `claude-desktop` and the identity strings (`nm-hook`, `nm.sock`, `notchmeow-hook`, `nm_kind`, `nm_agent`) are unchanged.
- **Fakes only.** Tests run fakes and temp folders only. Nothing reads or writes the real `~/.claude`, `~/.gemini`, `~/.codex` or any credential.
- **Rust.** Rust runs only through `windows/scripts/cargo-linux.sh` with `--target-dir /repo/windows/target/b8`.
- **Upstream.** Port by hand. Never add an upstream remote, merge, cherry-pick or check out an upstream ref, and never write a reserved name.
- **Before every commit.** Run `git rev-parse --show-toplevel` (it must print this worktree's folder) and `git branch --show-current` (it must print `b8/cards-for-every-agent`).
- **Commits.** Commit only when the owner asks (CLAUDE.md), with `git commit -F <file>` and the model's trailer. Never push.

**Models (CLAUDE.md "Working with AI agents").**
- **Controlling session:** Sonnet 5.5, high (trigger 5: an app plan across both apps, a shared contract and a concurrency change).
- **Tasks 1, 2 and 7:** Haiku 5.5, medium (`nm-implementer-light`), because their code is given in full.
- **Tasks 3, 4 and 5:** Haiku 5.5, high (`nm-implementer`).
- **Task 6:** Sonnet 5.5, high (`nm-implementer-deep`), trigger 1: a tokio `select!` over the relay connection and the decision channel, designed rather than copied.
- **Reviews:** every task gets an `nm-reviewer` pass (Haiku 5.5, high). Task 8 is the whole-branch review: `nm-reviewer-deep` (Sonnet 5.5, high, trigger 4) plus `security-review`, because this is permission handling.
- **Skills:** coding agents load `ponytail:ponytail`, `superpowers:test-driven-development` and `superpowers:verification-before-completion`, plus the addendum's `karpathy-guidelines`, `incremental-implementation` and `doubt-driven-development`. Reviewers load `ponytail:ponytail-review` and `code-review-and-quality`.

---

## Owner decisions (answered 2026-11-05: all eight as recommended)

Each decision has a recommendation. "From records" means the repo, the survey or the upstream diff answers it; "owner" means only the owner can.

1. **Which agents get cards (from records; see the agent table below).**
   - **Recommended:** cards for every agent whose hook can carry a decision: Claude Code from a terminal, VS Code, Cursor and the Claude desktop app, and Codex (GitHub build, unchanged).
   - Gemini CLI, Antigravity and any other tagged agent keep stepping back. Their installed hooks fire on **every** tool call (Gemini `BeforeTool` at 5 s, Antigravity `PreToolUse` at 10 s; `HookServer.swift:1631-1638`, `:1724-1735`) and no event fires only when the agent would ask. A card there would stop every tool, and a hook "allow" would skip the agent's own prompt. Their decision protocols are **not verified beyond the repo's own docs** (`docs/AGENTS.md:142`).
2. **Claude App sessions get cards on the Mac, as Windows upstream does now (owner, asked 2026-11-05; recommended: yes).**
   - **This is NotchMeow's own design on the Mac.** Upstream B8 (`38658ba`, #441, merged in `2a32233`) changed only `windows/` files. Upstream's Mac `processPermissionRequest` still answers "ask" for any valid tag other than codex, copilot, muse and hermes, which includes `claude-desktop`. It was read read-only on 2026-11-05.
   - **Upstream's Windows fix, for comparison.** It adds `claude-desktop` to the relay's `takes_decisions` and the page's `APPROVAL_AGENTS`, and lets it ask questions. NotchMeow's Windows relay prints any decision the page sends whatever the agent (`windows/hook/src/main.rs:95-115`), so only the page changes here.
   - **What happens to the Claude App's own prompt.** Not verifiable from here. The relay's decision is Claude Code's documented `PermissionRequest` output (`hookSpecificOutput.decision.behavior`), the same bytes a terminal session gets. NotchMeow's notes already assume Claude Code shows its own prompt while the hook waits: "Si l'utilisateur répond dans le terminal, l'app retire l'alerte" (`docs/INTEGRATIONS.md`), the "Handled in …" note and the fd-close handler at `HookServer.swift:736-745`. So the expected behaviour is the same in the app:
     - The app shows its own prompt and the card at once.
     - A click in the notch settles the request, and the app's prompt should go.
     - An answer in the app ends the hook; its connection closes and the card goes with "Handled in Claude App".
     - "Always" sends `updatedPermissions` (the relay's `agent != 'codex'` branch, `HookServer.swift:2164`), which the app's Claude Code should keep as a rule.
     - **Checkpoint 1 is an owner check on the real Claude app**: a decision settles the app's prompt, Always persists, and the no-answer path behaves.
   - **On a timeout.**
     - Mac: the app drops the card at 115 s with "Still waiting in Claude App." and sends nothing (`HookServer.swift:747-753`). The relay gives up at 118 s and prints nothing (`:2140`, `:2193-2195`), and Claude Code falls back to the app's own prompt. The hook's own limit is 120 s.
     - Questions: the card answers "ask" at 120 s (`:1028-1041`). The relay gives up at 125 s and prints nothing (`:2058`), and the question stays in the app. The hook's limit is 130 s.
     - Windows/Linux: the page drops the card at 110 s, Rust at 108 s, and the relay at 110 s with no output (`pipe.rs:36`, `hooks.ts:473-485`, `hook/src/main.rs:33`).
     - Nothing is ever answered allow on a timeout.
   - **Fallback.** If Checkpoint 1 shows that the app keeps its own prompt open after a notch decision, or ignores the decision, put the one line of `answersAskAtOnce`'s old body back (Task 1) and the one condition in `hooks.ts` (Task 5). The rest of B8 (host names, the `--ask` tag, the Sidekick key, F5) is correct either way. Checkpoint 1 runs before Task 4, so the Projects change is never made on the fallback.
   - **A finding: questions were not stepped back in the first place.** CLAUDE.md, `docs/AGENTS.md:104` and the comment at `HookServer.swift:982` say Claude App questions stay in the app. They probably did not. The `--ask` branch of both relays returns (`HookServer.swift:2039-2087`, `:2316`) **before** the `CLAUDE_CODE_ENTRYPOINT` tag is set (`:2108`, `:2384`). So a Claude App question reaches the app untagged. It routes as a plain terminal session (`answersAskAtOnce` is false), gets a card today, and its host reads "the terminal". `scripts/test-hook-relay.sh` only runs `Stop`, so nothing caught it. Task 2 tags the `--ask` branch and tests it.
3. **Focus awareness (from records; recommended: keep it exactly as is).**
   - It stays on by default (`island.focusAware`) and steps back whenever the session's own app is in front, for every host it can name. The Claude app is already one of them (`FocusAware.host`, `FocusAware.swift:75`; Windows `Claude.exe`, `focusaware.ts:24`).
   - With cards for Claude App sessions, a request from the app while the app is in front stays in the app, and one while the user is elsewhere gets a card. That is what it already does for VS Code and terminals.
   - A per-agent switch or a new setting is not needed for B8. Add one later if the owner asks.
   - The Task 2 tag makes the question path name the Claude app as its host too. Today it falls back to the relay's `__CFBundleIdentifier`.
4. **Several requests at once (from records; recommended: B8 does not wait for B1).**
   - **No new risk, because no new agent family gets cards; only the Claude App's sessions do.** When two requests overlap:
     - The Mac displaces the older one with "ask" (`HookServer.swift:699-710`), so it goes back to its own app's prompt.
     - Windows declines the newcomer (`hooks.ts:435-438`).
     - Neither ever allows.
   - B1 (the FIFO queue with F11, survey rows B1 and F11) stays its own plan on Sonnet 5.5 (trigger 1), after B8.
   - **F5 is part of B8 on Windows/Linux (Task 6).** It is cheap and B8 makes it common: a user who answers in the Claude app leaves the Windows card up and clickable for up to 110 s, because `pipe.rs` never watches the relay while it waits. Every other request in that time is declined by the one-card rule.
   - Upstream F5 (`9ccf755`, #857, read read-only) emits `approval-expired` when Rust gives up without a decision. Task 6 ports that and adds the relay hang-up.
   - The Mac already does both, with the fd read source (`HookServer.swift:738-745`) and `HookOrigin.pendingVerdict`.
5. **Projects (from records; recommended: yes).**
   - `shared/projects-core.js:306` counts every Claude App ask as in-app (10 min, "Waiting in Claude App"), because the app always answered "ask".
   - With cards, a Claude App ask on a card is a card wait (120 s approval, 130 s question), as a terminal session's is. It is in-app only when focus awareness stepped it back. Its host words ("Claude App") then come in as `waitIn`, as they already do for every other stepped-back wait.
   - Task 4 changes the contract, its fixtures, its doc and the Swift port, and regenerates the TypeScript copy.
6. **The question card's "Reply in terminal" link (owner; recommended: yes, words only).**
   - For a Claude App session the link is wrong. Recommended: it reads "Reply in Claude App" for such a session and "Reply in terminal" for everyone else, in the same `Button` with the same `.buttonStyle(.plain)`, font, colour and underline. Only the string changes; nothing is restyled.
   - Task 3 step 3.6 does it. If the owner says no, skip step 3.6 and the two `test-u1-wiring.sh` pins that name it.
7. **Windows/Linux question cards (from records; recommended: not in B8).** Windows/Linux has no question card and no `--ask` hook for any agent (`windows/README.md:327`). Claude App questions there behave as terminal questions do there. A Windows question card is its own sub-project.
8. **Editing `CLAUDE.md` (owner).** Task 7 rewrites one clause of CLAUDE.md's U1 bullet, which today says Claude App permission requests stay in the app. The addendum asks for the owner's yes before rules files are edited. Approving this plan approves that one clause; otherwise Task 7 skips it.
9. **Not owner decisions, but in B8 because cards for Claude App sessions make them visible:**
   - **The Sidekick's ledger key.** The ledger keys a Claude App session as `agent_claude-desktop` (`shared/sidekick-core.js:576-582`), while the card's pill is `integration_claude`. A click recorded under the pill would miss the ledger's session, and a stale "still waiting" nudge could follow. Tasks 3 and 5 record the click under the ledger's key.
   - **Windows AskUserQuestion requests.** A `PermissionRequest` for `AskUserQuestion` on Windows would show an approval card with Allow and no answers. Task 5 declines it, as the Mac does (`HookServer.swift:688-694`).

## Agent table

The agents NotchMeow routes; "today" is `main` at `8231a27a`.

| Agent (route) | Hook protocol: can the hook carry a decision? | NotchMeow today | After B8 |
|---|---|---|---|
| Claude Code, any terminal (Mac `.claude` → `integration_claude`) | Yes. `PermissionRequest` → `hookSpecificOutput.decision.behavior` allow/deny (+ `updatedPermissions` for Always), `HookServer.swift:2159-2181`. Questions: `--ask` `PreToolUse` → `permissionDecision: allow` + `updatedInput.answers`, `:2077-2083`. | Card and question card (Mac); permission card only (Windows/Linux) | Unchanged |
| Claude Code in VS Code (`.claude`, host VS Code) | Same as above | Same | Unchanged |
| Claude Code in Cursor (Mac `.cursor` → `agent_cursor`; Windows: Claude Code pill) | Same as above | Card (Mac and Windows) | Unchanged |
| Claude Code from the Claude desktop app (tag `claude-desktop`, Mac `.claude` → `integration_claude`) | Same as above: it is Claude Code (upstream `38658ba` uses the same output for it) | Permission: "ask" at once, no card (`HookServer.swift:665`, `hooks.ts:426`). Question on the Mac: arrives **untagged** and probably gets a card hosted as "the terminal" (decision 2) | Permission card (Mac and Windows/Linux); question card on the Mac with the app as host. Owner check at Checkpoint 1 |
| Codex (Mac GitHub build, `agent_codex`) | Yes. `PermissionRequest` → allow/deny; it refuses `updatedPermissions`, so Always becomes a plain allow (`:2171-2176`). No question hook. | Card, no Always button (`IslandViewContent.swift:486`) | Unchanged |
| Codex in the App Store build / Windows / Linux | No Codex hook is installed (Mac App Store: `.external`; Windows/Linux: absent) | "ask" | Unchanged |
| Gemini CLI (`--agent gemini`) | **No approval-only event.** `BeforeTool` fires for every tool at 5 s; the relay answers `{}` ("no decision"), `:2213-2215`, `docs/AGENTS.md:142`. Not verified beyond repo docs. | Step back ("ask") | Unchanged: keeps stepping back |
| Antigravity (`--agent antigravity`) | **No approval-only event.** `PreToolUse` fires for every tool at 10 s; `{}` there is a denial, so the relay answers `{"decision":"ask"}`, `:2210-2212`. Not verified beyond repo docs. | Step back | Unchanged: keeps stepping back |
| Any other tagged agent (`--agent <name>`) | Unknown protocol | Step back | Unchanged: keeps stepping back |
| A chat's own Claude Code run (`ClaudeHookRouting`) | Yes (its card is in the chat) | Chat card | Unchanged |

---

## Task 0: Worktree and base

- [ ] From the repo root: `git worktree add .claude/worktrees/b8 -b b8/cards-for-every-agent main`, then work only inside `.claude/worktrees/b8`.
- [ ] `git log --oneline -1` and record the base hash in the ledger. Run `git branch --list 'u2/*'` and `git log --oneline main | grep -i u2 | head -3`, then note whether U2 has merged (see "U2 is in flight" above).
- [ ] `cd NotchBuddy && xcodegen` (the project picks up `Sources/App/` by folder; no `project.yml` change in this plan).

## Task 1: The Mac rule (`HookOrigin`)

**Files:** modify `NotchBuddy/Sources/App/HookOrigin.swift`, `tests/HookOriginTests.swift`.
**Interfaces:** produces `HookOrigin.requestHost(rawAgent:pillId:termProgram:bundleId:) -> String`, `HookOrigin.replyLink(rawAgent:) -> String`, `HookOrigin.ledgerAgent(rawAgent:) -> String?`; changes what `answersAskAtOnce` returns for a Claude App session (signature unchanged).

- [ ] **1.1 Test first.** In `tests/HookOriginTests.swift`, find (line 127, exactly once):

```swift
        CT.check("a permission request or a question from the app is answered ask at once, with no card", [O.answersAskAtOnce(route: .claude, rawAgent: "claude-desktop"), O.answersAskAtOnce(route: .external("gemini"), rawAgent: "gemini"), O.answersAskAtOnce(route: .claude, rawAgent: ""), O.answersAskAtOnce(route: .codex, rawAgent: "codex")], [true, true, false, false])
```

replace with

```swift
        CT.check("a tagged agent's request is answered ask at once; a Claude app session's gets its card like any Claude Code session's (B8)", [O.answersAskAtOnce(route: .claude, rawAgent: "claude-desktop"), O.answersAskAtOnce(route: .external("gemini"), rawAgent: "gemini"), O.answersAskAtOnce(route: .claude, rawAgent: ""), O.answersAskAtOnce(route: .codex, rawAgent: "codex")], [false, true, false, false])
        CT.check("a Claude app request's notes name the app, whatever terminal the relay saw (B8)", [O.requestHost(rawAgent: "claude-desktop", pillId: "integration_claude", termProgram: "", bundleId: ""), O.requestHost(rawAgent: "claude-desktop", pillId: "integration_claude", termProgram: "iTerm.app", bundleId: "com.googlecode.iterm2")], ["Claude App", "Claude App"])
        CT.check("every other request's notes read as they did", [O.requestHost(rawAgent: "", pillId: "integration_claude", termProgram: "vscode", bundleId: ""), O.requestHost(rawAgent: "", pillId: "integration_claude", termProgram: "iTerm.app", bundleId: ""), O.requestHost(rawAgent: "codex", pillId: "agent_codex", termProgram: "", bundleId: ""), O.requestHost(rawAgent: "", pillId: "agent_cursor", termProgram: "", bundleId: ""), O.requestHost(rawAgent: "", pillId: "integration_claude", termProgram: "", bundleId: "")], ["VS Code", "iTerm", "Codex", "Cursor", "the terminal"])
        CT.check("the question's link names where the question goes back to (B8, owner decision 6)", [O.replyLink(rawAgent: "claude-desktop"), O.replyLink(rawAgent: ""), O.replyLink(rawAgent: "codex")], ["Reply in Claude App", "Reply in terminal", "Reply in terminal"])
        CT.check("the Sidekick's key for a Claude app session is its tag's pill, as sidekick-core's agentIdOf reads it; nil keeps the card's pill", [O.ledgerAgent(rawAgent: "claude-desktop"), O.ledgerAgent(rawAgent: ""), O.ledgerAgent(rawAgent: "codex")], ["agent_claude-desktop", nil, nil])
```

Run: `bash scripts/test-hook-origin.sh 2>&1 | tail -4`. Expected: FAIL, a compile error (`no member 'requestHost'`).

- [ ] **1.2 The rule.** In `NotchBuddy/Sources/App/HookOrigin.swift`, find (lines 106 to 110):

```swift
    /// Whether a request is answered "ask" at once, with no card: a tagged agent's, and a Claude Code session from the Claude app's (its approvals and questions stay in the app).
    static func answersAskAtOnce(route: Route, rawAgent: String) -> Bool {
        if case .external = route { return true }
        return isDesktop(rawAgent: rawAgent)
    }
```

replace with

```swift
    /// Whether a request is answered "ask" at once, with no card: a tagged agent's, whose hook cannot take a decision from the notch (Gemini CLI, Antigravity and the rest fire on
    /// every tool call). A Claude Code session from the Claude app is Claude Code: its permission requests and questions get their cards like any other session's (B8). `rawAgent` stays
    /// in the signature so the two call sites in HookServer, and the pins that read them, are unchanged.
    static func answersAskAtOnce(route: Route, rawAgent: String) -> Bool {
        if case .external = route { return true }
        return false
    }

    /// Where a request's session runs, for its card's notes ("Handled in …", "Still waiting in …"): the Claude app for a session from it, whatever terminal the relay saw, else `hostName`.
    static func requestHost(rawAgent: String, pillId: String, termProgram: String, bundleId: String) -> String {
        hostName(pillId: isDesktop(rawAgent: rawAgent) ? desktopPill : pillId, termProgram: termProgram, bundleId: bundleId)
    }

    /// The question card's link that hands the question back: "Reply in Claude App" for a session from the Claude app, else "Reply in terminal" as it always was (B8, owner decision 6).
    static func replyLink(rawAgent: String) -> String { isDesktop(rawAgent: rawAgent) ? "Reply in Claude App" : "Reply in terminal" }

    /// The pill the Sidekick's ledger files a session under, when it is not the card's pill: a Claude app session is `agent_claude-desktop` there (sidekick-core.js `agentIdOf`), nil otherwise.
    static func ledgerAgent(rawAgent: String) -> String? { isDesktop(rawAgent: rawAgent) ? desktopPill : nil }
```

- [ ] **1.3 The doc comment.** Same file, find (line 20, exactly once):

```swift
    /// Claude app (`desktopBundleId`, which the pill's button opens), and its permission requests and questions stay in that app. `desktopPill` is a frozen ID that no event reaches.
```

replace with

```swift
    /// Claude app (`desktopBundleId`, which the pill's button opens), and its permission requests and questions get the notch's cards (B8; before B8 they were answered "ask"). `desktopPill`
    /// is a frozen ID that no event reaches as a pill; the Sidekick's ledger still files the session under it (`ledgerAgent`).
```

- [ ] **1.4 Verify.** `bash scripts/test-hook-origin.sh 2>&1 | tail -3` → `All tests passed.` Then `bash scripts/test-hook-origin-wiring.sh`, `bash scripts/test-focus-aware.sh`, `bash scripts/test-focus-aware-wiring.sh`, `bash scripts/test-projects-wiring.sh` and `bash scripts/test-u1-wiring.sh`, all green unchanged (the call-site strings did not move).
- [ ] **1.5 Review.** `nm-reviewer`: the diff, the five scripts' last lines.

## Task 2: The relays tag Claude App questions; a relay test for Claude App requests

**Files:** modify `NotchBuddy/Sources/App/HookServer.swift` (both embedded relays only) and `scripts/test-hook-relay.sh`.

- [ ] **2.0 Check the find texts** (U2 shifts these line numbers):
  - `grep -cF "        payload['nm_kind'] = 'ask_user_question'" NotchBuddy/Sources/App/HookServer.swift` must print `2` (lines 2044 and 2320 at `8231a27a`: one per relay, by design).
  - `grep -cF 'echo "$pass passed, $fail failed"' scripts/test-hook-relay.sh` must print `1`.
- [ ] **2.1 Test first.** In `scripts/test-hook-relay.sh`, find (line 147, exactly once):

```bash
echo "$pass passed, $fail failed"
```

replace with

```bash
# B8: a Claude Code session from the Claude desktop app is answered from the notch like any Claude Code session. Its --ask question is tagged claude-desktop as its other events
# are (before B8 the --ask branch returned before the tag), and a PermissionRequest from it gets Claude Code's own decision shapes back. Without an answer the relay prints nothing.
cat > "$TEST_DIR/desktop-test.py" <<'PY'
import json, os, socket, subprocess, sys
test_dir, home = sys.argv[1], sys.argv[2]
SOCKS = {"github": "Library/Application Support/NotchMeow/nm.sock",
         "appstore": "Library/Containers/io.github.aikusan.notchmeow.store/Data/nm.sock"}
DESK = {"CLAUDE_CODE_ENTRYPOINT": "claude-desktop"}
QUESTION = {"questions": [{"question": "Which one?", "header": "Pick", "multiSelect": False,
                           "options": [{"label": "A", "description": ""}, {"label": "B", "description": ""}]}]}
ASK = {"hook_event_name": "PreToolUse", "session_id": "s1", "cwd": "/tmp/p", "tool_name": "AskUserQuestion", "tool_input": QUESTION}
RULES = [{"type": "addRules", "rules": [{"toolName": "Bash"}], "behavior": "allow", "destination": "session"}]
PERM = {"hook_event_name": "PermissionRequest", "session_id": "s1", "cwd": "/tmp/p", "tool_name": "Bash", "tool_input": {"command": "ls"}, "permission_suggestions": RULES}
def run(label, rel, args, payload, reply, extra_env):
    path = os.path.join(home, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path): os.remove(path)
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(path); srv.listen(1); srv.settimeout(5)
    env = {"HOME": home, "PATH": os.environ.get("PATH", ""), **extra_env}
    p = subprocess.Popen([sys.executable, "-I", f"{test_dir}/nm-hook-{label}.py", *args], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=env)
    p.stdin.write(json.dumps(payload).encode()); p.stdin.close()
    sent = None
    try:
        conn, _ = srv.accept(); conn.settimeout(5)
        buf = b""
        while b"\n" not in buf:
            chunk = conn.recv(4096)
            if not chunk: break
            buf += chunk
        sent = json.loads(buf.decode())
        conn.sendall((json.dumps(reply) + "\n").encode()); conn.close()
    except Exception as e:
        sent = repr(e)
    out = p.stdout.read(); p.wait(10); srv.close()
    return sent, out
def hso(out):
    try: return json.loads(out.decode()).get("hookSpecificOutput", {})
    except Exception: return {}
def say(ok, text): print(("PASS " if ok else "FAIL ") + text)
for label, rel in SOCKS.items():
    sent, out = run(label, rel, ["--ask"], ASK, {"permissionDecision": "answer", "answers": {"Which one?": "B"}}, DESK)
    say(isinstance(sent, dict) and sent.get("nm_kind") == "ask_user_question" and sent.get("nm_agent") == "claude-desktop", f"{label}: a Claude app question is tagged claude-desktop (got {sent!r:.120})")
    h = hso(out)
    say(h.get("permissionDecision") == "allow" and h.get("updatedInput", {}).get("answers") == {"Which one?": "B"}, f"{label}: and its answer from the notch goes back as Claude Code's own (got {out!r:.160})")
    sent, out = run(label, rel, ["--ask"], ASK, {"permissionDecision": "ask"}, {})
    say(isinstance(sent, dict) and "nm_agent" not in sent and out == b"", f"{label}: a terminal question stays untagged, and ask prints nothing (got {out!r})")
    for reply, check, name in [
        ("allow",  lambda h: h.get("decision") == {"behavior": "allow"}, "allow is a plain allow"),
        ("always", lambda h: h.get("decision", {}).get("behavior") == "allow" and h.get("decision", {}).get("updatedPermissions") == RULES, "always keeps Claude Code's suggested rule"),
        ("deny",   lambda h: h.get("decision", {}).get("behavior") == "deny", "deny is a deny"),
    ]:
        sent, out = run(label, rel, [], PERM, {"permissionDecision": reply}, DESK)
        h = hso(out)
        say(isinstance(sent, dict) and sent.get("nm_agent") == "claude-desktop" and h.get("hookEventName") == "PermissionRequest" and check(h), f"{label}: a Claude app request, {name} (got {out!r:.160})")
    sent, out = run(label, rel, [], PERM, {"permissionDecision": "ask"}, DESK)
    say(out == b"", f"{label}: a Claude app request answered ask prints nothing, so the app shows its own prompt (got {out!r})")
PY
while IFS= read -r line; do
    case "$line" in
        PASS*) pass=$((pass + 1)); echo "✓ ${line#PASS }" ;;
        FAIL*) fail=$((fail + 1)); echo "✗ ${line#FAIL }" ;;
    esac
done < <(python3 -I "$TEST_DIR/desktop-test.py" "$TEST_DIR" "$SOCK_HOME")

echo "$pass passed, $fail failed"
```

Run: `bash scripts/test-hook-relay.sh 2>&1 | tail -6`. Expected: FAIL. On both relays, the two lines "a Claude app question is tagged claude-desktop" and "and its answer …" fail on the tag (the answer itself already passes). The others pass.

- [ ] **2.2 The tag.** In `NotchBuddy/Sources/App/HookServer.swift`, find the line below. **It occurs exactly twice by design, once per relay; replace both** (Edit with `replace_all: true`, after step 2.0 showed `2`):

```python
        payload['nm_kind'] = 'ask_user_question'
```

replace with

```python
        payload['nm_kind'] = 'ask_user_question'
        # A question from a Claude Code session in the Claude desktop app is tagged as the other events are (B8), so the app knows its host.
        if not payload.get('nm_agent') and os.environ.get('CLAUDE_CODE_ENTRYPOINT') == 'claude-desktop':
            payload['nm_agent'] = 'claude-desktop'
```

(The text sits inside Swift `"""` string literals; it has no backslash and no `\(`, so it needs no escaping. The installed relay is rewritten from this text at the next launch, `installHookScript`.)

- [ ] **2.3 Verify.** `bash scripts/test-hook-relay.sh 2>&1 | tail -3` → `… passed, 0 failed` (7 new lines per relay, 14 in all). Then `bash scripts/test-u1-wiring.sh`, green unchanged.
- [ ] **2.4 Review.** `nm-reviewer`. The reviewer checks three things:
  - the tag is set only from the exact entrypoint value and never overrides a payload's own `nm_agent`;
  - both relays carry it;
  - no output path prints allow for a reply other than `allow`, `always` or `answer`.

## Task 3: The Mac's request handlers and the question link

**Files:** modify `NotchBuddy/Sources/App/HookServer.swift` (the two request handlers and `sendApprovalDecision` only), `IslandTypes.swift`, `AppState.swift`, `IslandViewContent.swift` (one line) and `scripts/test-u1-wiring.sh`.

- [ ] **3.0 Check the find texts.** Each of these must occur exactly once in `HookServer.swift`:
  - `let host = HookOrigin.hostName(pillId: pillId, termProgram: termProgram, bundleId: bundleId)` (line 675)
  - `if pillId == "integration_claude" { state.noteHost(pillId, session: sessionId, HookOrigin.terminalBundleId(termProgram: termProgram, bundleId: bundleId)) }` (677)
  - `target: why.target, risk: why.risk, line: why.line)` (724)
  - `Sidekick.shared.approvalAnswered(agentId: asked.pillId, sessionId: asked.sessionId)` (786)
  - `// A Claude Code session from the Claude app keeps its approvals in that app` (664)
  - `// A question from the Claude app is answered "ask" at once too` (982)
  - `state.questionPillId = pillId` (1006)
- [ ] **3.1 Pins first.** In `scripts/test-u1-wiring.sh`, find (line 110, exactly once):

```bash
has   "a desktop-tagged request is answered ask at once" HookServer.swift "if HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) {"
```

replace with

```bash
has   "a tagged agent's request is answered ask at once (a Claude app session's gets its card, B8)" HookServer.swift "if HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) {"
has   "a Claude app request's notes name the app (B8)"       HookServer.swift "let host = HookOrigin.requestHost(rawAgent: rawAgent, pillId: pillId, termProgram: termProgram, bundleId: bundleId)"
has   "a Claude app request's pill opens the app (B8)"       HookServer.swift "if pillId == \"integration_claude\" { state.noteHost(pillId, session: sessionId, HookOrigin.hostBundleId(rawAgent: rawAgent, termProgram: termProgram, bundleId: bundleId)) }"
has   "the request keeps the Sidekick's key (B8)"            HookServer.swift "ledgerAgent: HookOrigin.ledgerAgent(rawAgent: rawAgent))"
has   "the Sidekick hears the click under its key (B8)"      HookServer.swift "Sidekick.shared.approvalAnswered(agentId: asked.ledgerAgent ?? asked.pillId, sessionId: asked.sessionId)"
has   "a question's relay tags the Claude app session (B8)"  HookServer.swift "# A question from a Claude Code session in the Claude desktop app is tagged as the other events are (B8)"
has   "the question's link names its app (B8)"               IslandViewContent.swift "Button(state.questionReplyLink) { HookServer.shared.sendQuestionAsk() }"
hasnt "no fixed terminal link is left (B8)"                  IslandViewContent.swift 'Button("Reply in terminal")'
```

Also find (line 105, exactly once):

```bash
# A session from the Claude app is Claude Code's: its tag routes to the Claude Code pill, its host is the app, its requests are answered "ask" with no card, and its tap opens the app.
```

replace with

```bash
# A session from the Claude app is Claude Code's: its tag routes to the Claude Code pill, its host is the app, its requests get the notch's cards (B8), and its tap opens the app.
```

Run: `bash scripts/test-u1-wiring.sh 2>&1 | tail -3`. Expected: the new pins fail, except the relay-tag pin, which Task 2 already made pass.

- [ ] **3.2 `ApprovalInfo` keeps the Sidekick's key.** The memberwise initializer takes its labels in declaration order, and 3.3 passes `ledgerAgent:` after `line:`. So the field goes right after `line`, before `token`. In `NotchBuddy/Sources/App/IslandTypes.swift`, find (line 55, exactly once):

```swift
    var line: String = ""
```

replace with

```swift
    var line: String = ""
    /// The pill the Sidekick's ledger files this request's session under, when it is not `pillId` (a Claude app session: `agent_claude-desktop`, `HookOrigin.ledgerAgent`).
    var ledgerAgent: String? = nil
```

- [ ] **3.3 The permission handler.** In `HookServer.swift`:
  - Find (lines 664 to 665):

```swift
        // A Claude Code session from the Claude app keeps its approvals in that app: "ask" at once, as a tagged agent's (HookOrigin.answersAskAtOnce).
        if HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) {
```

replace with

```swift
        // A tagged agent's request is answered "ask" at once: its hook cannot take a decision from the notch (HookOrigin.answersAskAtOnce). A Claude app session gets its card (B8).
        if HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) {
```

  - Find (line 675):

```swift
        let host = HookOrigin.hostName(pillId: pillId, termProgram: termProgram, bundleId: bundleId)
```

replace with

```swift
        let host = HookOrigin.requestHost(rawAgent: rawAgent, pillId: pillId, termProgram: termProgram, bundleId: bundleId)
```

  - Find (line 677):

```swift
        if pillId == "integration_claude" { state.noteHost(pillId, session: sessionId, HookOrigin.terminalBundleId(termProgram: termProgram, bundleId: bundleId)) }
```

replace with

```swift
        if pillId == "integration_claude" { state.noteHost(pillId, session: sessionId, HookOrigin.hostBundleId(rawAgent: rawAgent, termProgram: termProgram, bundleId: bundleId)) }
```

  - Find (line 724):

```swift
                                              target: why.target, risk: why.risk, line: why.line)
```

replace with

```swift
                                              target: why.target, risk: why.risk, line: why.line, ledgerAgent: HookOrigin.ledgerAgent(rawAgent: rawAgent))
```

  - Find (line 786):

```swift
        if let asked = state.pendingApproval { Sidekick.shared.approvalAnswered(agentId: asked.pillId, sessionId: asked.sessionId) }   // the user's click, for the ledger
```

replace with

```swift
        if let asked = state.pendingApproval { Sidekick.shared.approvalAnswered(agentId: asked.ledgerAgent ?? asked.pillId, sessionId: asked.sessionId) }   // the user's click, for the ledger, under the ledger's own key
```

- [ ] **3.4 The question handler.** In `HookServer.swift`:
  - Find (lines 982 to 983):

```swift
        // A question from the Claude app is answered "ask" at once too (HookOrigin.answersAskAtOnce): the app asks it.
        if HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) {
```

replace with

```swift
        // A stray question from a tagged agent is answered "ask" at once too (HookOrigin.answersAskAtOnce). A Claude app session's question gets its card (B8).
        if HookOrigin.answersAskAtOnce(route: route, rawAgent: rawAgent) {
```

  - Find (line 1006):

```swift
        state.questionPillId = pillId
```

replace with

```swift
        state.questionPillId = pillId
        state.questionReplyLink = HookOrigin.replyLink(rawAgent: rawAgent)
```

- [ ] **3.5 `AppState`.** In `NotchBuddy/Sources/App/AppState.swift`, find (line 618, exactly once):

```swift
    var questionSessionId: String = ""
```

replace with

```swift
    var questionSessionId: String = ""
    /// The question card's link that hands the question back, set with the question (`HookOrigin.replyLink`): "Reply in terminal", or "Reply in Claude App" for a Claude app session (B8).
    var questionReplyLink: String = "Reply in terminal"
```

- [ ] **3.6 The link's words (owner decision 6; skip on a "no").** In `NotchBuddy/Sources/App/IslandViewContent.swift`, find (line 548, exactly once):

```swift
                        Button("Reply in terminal") { HookServer.shared.sendQuestionAsk() }
```

replace with

```swift
                        Button(state.questionReplyLink) { HookServer.shared.sendQuestionAsk() }
```

(Same modifiers on the lines below; nothing else in `QuestionView` changes.)

- [ ] **3.7 Verify.**
  - `bash scripts/test-u1-wiring.sh` → all pass.
  - Then each of: `bash scripts/test-hook-origin.sh`, `test-hook-origin-wiring.sh`, `test-focus-aware.sh`, `test-focus-aware-wiring.sh`, `test-projects-wiring.sh`, `test-sidekick-wiring.sh`, `test-hook-relay.sh`.
  - Then both builds:
    - `cd NotchBuddy && xcodegen && xcodebuild -project NotchBuddy.xcodeproj -scheme NotchBuddy -configuration Debug -derivedDataPath /tmp/nm-b8-dd build CODE_SIGNING_ALLOWED=NO 2>&1 | tail -3` → `** BUILD SUCCEEDED **`
    - `xcodebuild -project NotchBuddy.xcodeproj -scheme NotchMeowAppStore -configuration Debug -derivedDataPath /tmp/nm-b8-dd-store build CODE_SIGNING_ALLOWED=NO 2>&1 | tail -3` → `** BUILD SUCCEEDED **` (nothing in B8 is under `#if !APPSTORE`; Claude App cards are in every build, as terminal cards are).
  - Optional picture: `bash scripts/render-question-card.sh` (about seven minutes) shows the link unchanged in style.
- [ ] **3.8 Review.** `nm-reviewer`. The reviewer checks that:
  - only a click reaches `sendApprovalDecision` and `sendQuestionAnswers`;
  - `ApprovalView` and `QuestionView` changed by one string expression at most;
  - `ledgerAgent` is set only for `claude-desktop`.

## Checkpoint 1: The Mac, end to end (owner)

The controller stops here and pings the main session (`SendMessage`). The owner, or the main session with computer use if the owner asks, runs the Debug build from `/tmp/nm-b8-dd` and the real Claude desktop app. This is the one step outside fakes, and no test does it.
1. In the Claude app's Code tab, with the Claude app **not** in front, ask Claude Code to run a command that needs permission.
   - Expected: the notch's card, "Claude Code needs permission", with the 600 ms guard.
   - Note whether the app shows its own prompt at the same time.
2. Click **Allow**. Expected: the command runs, and the app's own prompt (if one showed) goes away.
3. Repeat with **Deny**. Expected: the app reports the denial ("Denied from NotchMeow").
4. Repeat with **Always**. Expected: a second identical request is not asked again in that session.
5. Repeat, and answer **in the app** instead. Expected: the card goes with "Handled in Claude App."
6. Repeat with the Claude app **in front**. Expected: no card, no sound, the amber dot, and the pill's note reads "Waiting in Claude App" (focus awareness, unchanged; Projects' own wording for it is Task 4's).
7. Ask Claude Code something that makes it ask a question (AskUserQuestion), with the app not in front.
   - Expected: the question card; its link reads "Reply in Claude App" (decision 6).
   - Pick an answer. Expected: the app's session continues with it.
8. Leave a request unanswered for two minutes. Expected:
   - at 115 s the card goes with "Still waiting in Claude App.";
   - the app's own prompt is there and works;
   - nothing was allowed.

Record each result in the ledger. If step 2 or 3 fails, the app ignores the hook's decision. **If the app keeps its own prompt open after a notch decision**, the user would answer twice. Either way, stop and take owner decision 2's fallback to the owner before Tasks 4, 5 and 6. Checkpoint 1 runs before Task 4 on purpose: Task 4's contract change would be reverted on the fallback.

## Task 4: Projects: a Claude App ask on a card is a card wait

**Files:**
- Modify: `shared/projects-core.js`, `scripts/gen-projects-fixtures.mjs`, `tests/fixtures/projects/*.json` (regenerated), `tests/fixtures/mac/projects-scenarios.json`, `docs/PROJECTS-CONTRACT.md`, `NotchBuddy/Sources/App/ProjectsRegistry.swift`, `tests/ProjectsModelTests.swift`, `windows/src/projects/core.generated.ts` (regenerated), `windows/scripts/projects-tests/clock.test.mjs` and `model.test.mjs`.

**The rule.**
- An ask is in-app (10 min, `Waiting in <host>`) only when it was stepped back (`stepped`: a non-blank `waitIn`), whatever the session.
- A Claude App ask with no `waitIn` is a card wait (120 s approval, 130 s question), like a terminal session's.
- A stepped-back Claude App ask keeps its host words (the Mac and Windows send "Claude App").
- `fromApp` still marks the session's host (`claude-app`) and nothing else.

- [ ] **4.1 The contract** (make step 4.2's generator edits first and run `node scripts/gen-projects-fixtures.mjs --check` to see it red, then these). In `shared/projects-core.js`:
  - Find (line 218, exactly once):

```js
waitIn: fromApp ? '' : cutTo(hostText(waitIn), 32), stepped: !fromApp && isStr(waitIn) && waitIn.trim() !== '' };
```

replace with

```js
waitIn: cutTo(hostText(waitIn), 32), stepped: isStr(waitIn) && waitIn.trim() !== '' };
```

  - Find (line 306):

```js
      s.pending.push({ by, kind: ev.kind, at, inApp: s.fromApp || ev.stepped === true, waitIn });
```

replace with

```js
      s.pending.push({ by, kind: ev.kind, at, inApp: ev.stepped === true, waitIn });
```

  - In the doc comments at lines 202, 269, 333 and 398, change "a Claude App event/ask is in-app" wording to: in-app means stepped back, a Claude App session's included; a Claude App ask on a card is a card wait (B8).
- [ ] **4.2 The generator (do this before 4.1, red first).** In `scripts/gen-projects-fixtures.mjs`:
  - Find (line 186):

```js
  ev('a Claude App approval has no wait text, so the label falls back to Claude App', p('PermissionRequest', { nm_agent: 'claude-desktop', tool_name: 'Bash' }), E('approval', { fromApp: true }));
```

replace with

```js
  ev('a Claude App approval with no wait text is a card wait, as any Claude Code request (B8)', p('PermissionRequest', { nm_agent: 'claude-desktop', tool_name: 'Bash' }), E('approval', { fromApp: true }));
```

  - Find (line 189):

```js
  ev('a Claude App approval keeps no host, whatever waitIn it is given', p('PermissionRequest', { nm_agent: 'claude-desktop', tool_name: 'Bash' }), E('approval', { fromApp: true }), T, 'Terminal');
```

replace with

```js
  ev('a stepped-back Claude App approval keeps its host (B8)', p('PermissionRequest', { nm_agent: 'claude-desktop', tool_name: 'Bash' }), E('approval', { fromApp: true, waitIn: 'Claude App', stepped: true }), T, 'Claude App');
```

  - Find (lines 296 to 301):

```js
  seq('the Claude App mark, and its end at the next tool event', [[0, p('UserPromptSubmit', 's1', R, app)], [1000, p('PermissionRequest', 's1', R, { ...app, tool_name: 'Bash' })],
    [2000, [W('notchmeow', 'approval', ['main:approval:app'], { waiting: 1 })]], [3000, p('PostToolUse', 's1', R, { ...app, tool_name: 'Bash' })], [4000, [W('notchmeow', 'working', ['main:working'])]]]);
  seq('the Claude App mark ends by itself after 10 min', [[0, p('UserPromptSubmit', 's1', R, app)], [1000, p('PermissionRequest', 's1', R, { ...app, tool_name: 'Bash' })],
    [1000 + 10 * MIN - 1, [W('notchmeow', 'approval', ['main:approval:app'], { waiting: 1 })]], [1000 + 10 * MIN, [W('notchmeow', 'idle', ['main:idle'])]]]);
  seq('a question notification from the Claude app, ended by Stop', [[0, p('UserPromptSubmit', 's1', R, app)], [1000, p('Notification', 's1', R, { ...app, message: 'Which file should I use?' })],
    [1500, [W('notchmeow', 'question', ['main:question:app'], { waiting: 1 })]], [2000, p('Stop', 's1', R, app)], [2100, [W('notchmeow', 'finished', ['main:finished'])]]]);
```

replace with

```js
  seq('a stepped-back Claude App wait, and its end at the next tool event', [[0, p('UserPromptSubmit', 's1', R, app)], [1000, p('PermissionRequest', 's1', R, { ...app, tool_name: 'Bash' }), 'Claude App'],
    [2000, [W('notchmeow', 'approval', ['main:approval:app'], { waiting: 1 })], ['main:Waiting in Claude App']], [3000, p('PostToolUse', 's1', R, { ...app, tool_name: 'Bash' })], [4000, [W('notchmeow', 'working', ['main:working'])]]]);
  seq('a stepped-back Claude App wait ends by itself after 10 min', [[0, p('UserPromptSubmit', 's1', R, app)], [1000, p('PermissionRequest', 's1', R, { ...app, tool_name: 'Bash' }), 'Claude App'],
    [1000 + 10 * MIN - 1, [W('notchmeow', 'approval', ['main:approval:app'], { waiting: 1 })]], [1000 + 10 * MIN, [W('notchmeow', 'idle', ['main:idle'])]]]);
  seq('a Claude App approval on a notch card ends after 120 s, as a terminal one does (B8)', [[0, p('UserPromptSubmit', 's1', R, app)], [1000, p('PermissionRequest', 's1', R, { ...app, tool_name: 'Bash' })],
    [1000 + 119000, [W('notchmeow', 'approval', ['main:approval'], { waiting: 1 })], []], [1000 + 121000, [W('notchmeow', 'working', ['main:working'])]]]);
  seq('a question notification from the Claude app is a card question, ended by Stop (B8)', [[0, p('UserPromptSubmit', 's1', R, app)], [1000, p('Notification', 's1', R, { ...app, message: 'Which file should I use?' })],
    [1500, [W('notchmeow', 'question', ['main:question'], { waiting: 1 })]], [2000, p('Stop', 's1', R, app)], [2100, [W('notchmeow', 'finished', ['main:finished'])]]]);
```

  - Run `node scripts/gen-projects-fixtures.mjs --check`. Expected **before** 4.1: it fails, on the core disagreeing with the new expectations. **After** 4.1, run `node scripts/gen-projects-fixtures.mjs` to write the fixtures, then `--check` passes.
  - The `st(...)` cases at lines 215 to 225 feed a stored `inApp: true` directly; they stay valid and unchanged.
- [ ] **4.3 The Swift port.** In `NotchBuddy/Sources/App/ProjectsRegistry.swift`:
  - Find (line 256):

```swift
        let stepped = !fromApp && ((waitIn as? String).map { !ProjectsRules.jsTrim($0).isEmpty } ?? false)
```

replace with

```swift
        let stepped = (waitIn as? String).map { !ProjectsRules.jsTrim($0).isEmpty } ?? false
```

  - Find (line 261):

```swift
                       waitIn: fromApp ? "" : ProjectsRules.cutTo(ProjectsRules.hostText(waitIn), waitInMax), stepped: stepped)
```

replace with

```swift
                       waitIn: ProjectsRules.cutTo(ProjectsRules.hostText(waitIn), waitInMax), stepped: stepped)
```

  - Find (line 359):

```swift
            s.pending.append(PJPending(by: by, kind: ev.kind, at: at, inApp: s.fromApp || ev.stepped, waitIn: ev.waitIn))
```

replace with

```swift
            s.pending.append(PJPending(by: by, kind: ev.kind, at: at, inApp: ev.stepped, waitIn: ev.waitIn))
```

  - Update the doc comment at line 323 the same way as 4.1.
- [ ] **4.4 The hand-written tests.**
  - `tests/ProjectsModelTests.swift`:
    - Find (line 213):

```swift
        CT.section("a Claude App approval counts once and is in the app")
```

replace with

```swift
        CT.section("a stepped-back Claude App approval counts once and is in the app (B8: only a stepped-back one is)")
```

    - At line 217 add `, waitIn: "Claude App"` to that one `m3.feed(payload: payload("PermissionRequest", "app1", …))` call. Its find text is that full line, exactly once.
    - Find (line 343):

```swift
        CT.check("a Claude App approval ends in 1 s",
```

replace with

```swift
        CT.check("a Claude App approval on a card ends with the card's wait (B8)",
```

and in the two lines after it change both `t - 599_000` to `t - 119_000`. Its expected `1000` stays.
  - `windows/scripts/projects-tests/clock.test.mjs`, find (line 61):

```js
  assert.equal(nextDelay(app, T + P.APP_WAIT_MS - 5000), 5000, "a wait in the Claude App ends at 10 min");
```

replace with

```js
  assert.equal(nextDelay(app, T + 120_000 - 5000), 5000, "a Claude App approval on a notch card ends at 120 s, the card's wait (B8)");
```

  - `windows/scripts/projects-tests/model.test.mjs`:
    - Find (line 29):

```js
test("a Claude App request answered ask is waiting, labelled, counted, and ends by itself after 10 min", () => {
```

replace with

```js
test("a stepped-back Claude App request is waiting, labelled, counted, and ends by itself after 10 min", () => {
```

    - In line 31, `m.hook({ … nm_agent: "claude-desktop", … });`, add the second argument `"Claude App"`: `m.hook({ … }, "Claude App");`.
  - `windows/scripts/projects-tests/state.test.mjs:28` stays: a card wait still counts 1 at once.
- [ ] **4.5 The Mac scenario.** In `tests/fixtures/mac/projects-scenarios.json`:
  - Find (line 52):

```json
        {"say": "The app asks for a permission: amber, counted once, in the app.", "at": 2000, "wait_ms": 1000,
```

replace with

```json
        {"say": "The app asks for a permission while it is in front, so the notch steps back: amber, counted once, in the app.", "at": 2000, "wait_ms": 1000, "waitIn": "Claude App",
```

  - Change the `about` at line 44 to: "A session in the Claude App asks for an approval while the app is in front (a stepped-back wait): it counts once, is in the app (Waiting in Claude App) and ends at its next PreToolUse."
- [ ] **4.6 The doc.** In `docs/PROJECTS-CONTRACT.md`, rewrite the sentences at lines 44, 56, 108, 120, 154 and 199 that say a Claude App event or wait is in-app by itself. Say instead that an ask is in-app only when stepped back (a non-blank `waitIn`), a Claude App session's included; a Claude App ask on a notch card is a card wait (B8, 2026-11-05).
- [ ] **4.7 The TypeScript copy and the runs.**
  - `node scripts/gen-projects-ts.mjs`.
  - Then each must pass: `node scripts/gen-projects-fixtures.mjs --check`, `bash scripts/test-projects-contract.sh`, `bash scripts/test-projects-registry.sh`, `bash scripts/test-projects-model.sh`, `bash scripts/test-projects-scenarios-core.sh`, `bash scripts/test-projects-wiring.sh`, `bash scripts/test-projects-leak.sh`, `bash scripts/test-fake-projects-events.sh`, and `cd windows && npm run check:projects`.
  - `node scripts/print-projects-tables.mjs | grep -i "claude app"` should show the new wording.
- [ ] **4.8 Review.** `nm-reviewer`: the contract diff, the regenerated fixtures' diff stat, and the green runs.

## Task 5: Windows and Linux: Claude App requests get the permission card

**Files:**
- Modify: `windows/src/island/hooks.ts`, `windows/src/core/state.ts`, `windows/src/island/island.ts`, `windows/scripts/cat-tests/claude-app-host.test.mjs`, `windows/scripts/cat-tests/focus-wiring.test.mjs`, `windows/hook/src/main.rs` (a test only).
- Create: `windows/scripts/cat-tests/b8-cards.test.mjs`.

- [ ] **5.1 Pins and the drift pin first.**
  - In `windows/scripts/cat-tests/claude-app-host.test.mjs`, find (line 43, exactly once):

```js
  assert.match(hooks, /case "PermissionRequest": \{[\s\S]*?if \(isExternalAgent \|\| fromClaudeApp\) \{\s*if \(payload\.request_id\) void Bridge\.approvalDecline\(payload\.request_id\);/, "declined at once, no card");
```

replace with

```js
  assert.match(hooks, /case "PermissionRequest": \{[\s\S]*?if \(isExternalAgent\) \{\s*if \(payload\.request_id\) void Bridge\.approvalDecline\(payload\.request_id\);/, "a tagged agent's request is declined at once, no card");
  assert.doesNotMatch(hooks, /isExternalAgent \|\| fromClaudeApp/, "a Claude app session's request gets its card (B8)");
```

  - In `windows/scripts/cat-tests/focus-wiring.test.mjs`, find (line 109, exactly once):

```js
  const externalAt = hooks.indexOf("if (isExternalAgent || fromClaudeApp) {", at);
```

replace with

```js
  const externalAt = hooks.indexOf("if (isExternalAgent) {", at);
```

  - Create `windows/scripts/cat-tests/b8-cards.test.mjs`:

```js
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";

// B8: a Claude Code session from the Claude desktop app gets the notch's permission card on every platform. hooks.ts needs a browser, so it is pinned by source;
// the Mac's rule is read from HookOrigin.swift so the two apps cannot drift apart (Mac-primary).
const read = (rel) => fs.readFileSync(new URL(`../../${rel}`, import.meta.url), "utf8");
const hooks = read("src/island/hooks.ts");
const swift = read("../NotchBuddy/Sources/App/HookOrigin.swift");

test("the Mac declines only a tagged agent's request at once (HookOrigin.answersAskAtOnce)", () => {
  const body = swift.slice(swift.indexOf("static func answersAskAtOnce("), swift.indexOf("static func requestHost("));
  assert.ok(body.length > 0, "the function is in HookOrigin.swift");
  assert.match(body, /if case \.external = route \{ return true \}\s*return false/);
  assert.doesNotMatch(body, /isDesktop/, "a Claude app session is not declined on the Mac");
});

test("Windows and Linux decline only a tagged agent's request, and an AskUserQuestion request, at once", () => {
  const at = hooks.indexOf('case "PermissionRequest": {');
  const block = hooks.slice(at, hooks.indexOf("const requestId = payload.request_id", at));
  assert.match(block, /if \(isExternalAgent\) \{\s*if \(payload\.request_id\) void Bridge\.approvalDecline\(payload\.request_id\);\s*break;/);
  assert.match(block, /if \(payload\.tool_name === "AskUserQuestion"\) \{\s*if \(payload\.request_id\) void Bridge\.approvalDecline\(payload\.request_id\);\s*break;/);
  assert.doesNotMatch(block, /fromClaudeApp/);
});

test("a click is recorded under the Sidekick's own key for a Claude app session", () => {
  assert.match(hooks, /\.\.\.\(fromClaudeApp \? \{ ledgerAgent: "agent_claude-desktop" \} : \{\}\),/);
  assert.match(read("src/island/island.ts"), /Hub\.sk\?\.approvalAnswered\(req\.ledgerAgent \?\? req\.pillId, req\.sessionId\);/);
  assert.match(swift, /static func ledgerAgent\(rawAgent: String\) -> String\? \{ isDesktop\(rawAgent: rawAgent\) \? desktopPill : nil \}/, "the Mac files it the same way");
});
```

  - Run `cd windows && npm run check:cat 2>&1 | tail -8`. Expected: FAIL, in `b8-cards`, `claude-app-host` and `focus-wiring`.
- [ ] **5.2 The page.** In `windows/src/island/hooks.ts`, find (lines 422 to 429):

```ts
      // External agents do not get an approval card — showing one would look like
      // a Claude Code request. Decline immediately so the agent re-asks in its
      // terminal. Approval support for other agents will come with Codex support.
      // A session from the Claude app is declined the same way: its approvals stay in that app.
      if (isExternalAgent || fromClaudeApp) {
        if (payload.request_id) void Bridge.approvalDecline(payload.request_id);
        break;
      }
```

replace with

```ts
      // A tagged agent's hook cannot take a decision from the notch (Gemini CLI and Antigravity fire on every tool call): decline at once, so it asks in its own app.
      // A session from the Claude app is Claude Code: it gets its card like any other (B8; the relay prints the decision for it as for Claude Code).
      if (isExternalAgent) {
        if (payload.request_id) void Bridge.approvalDecline(payload.request_id);
        break;
      }
      // AskUserQuestion is no permission to grant, and there is no question card here (no --ask hook): hand it back, as the Mac does (B8).
      if (payload.tool_name === "AskUserQuestion") {
        if (payload.request_id) void Bridge.approvalDecline(payload.request_id);
        break;
      }
```

Then find (line 452, exactly once):

```ts
        ...(why ? { target: why.target, risk: why.risk, line: why.line } : {}),
```

replace with

```ts
        ...(why ? { target: why.target, risk: why.risk, line: why.line } : {}),
        // The Sidekick's ledger files a Claude app session under its tag's pill (sidekick-core agentIdOf): the click is recorded there (B8).
        ...(fromClaudeApp ? { ledgerAgent: "agent_claude-desktop" } : {}),
```

- [ ] **5.3 The state type.** In `windows/src/core/state.ts`, find (line 64, exactly once):

```ts
  line?: string;
```

replace with

```ts
  line?: string;
  /** The pill the Sidekick's ledger files this request's session under, when it is not `pillId` (a Claude app session: `agent_claude-desktop`). The Mac's `ApprovalInfo.ledgerAgent`. */
  ledgerAgent?: string;
```

- [ ] **5.4 The click.** In `windows/src/island/island.ts`, find (line 292, exactly once):

```ts
        Hub.sk?.approvalAnswered(req.pillId, req.sessionId);
```

replace with

```ts
        Hub.sk?.approvalAnswered(req.ledgerAgent ?? req.pillId, req.sessionId);
```

- [ ] **5.5 The relay already answers it: a Rust test.** In `windows/hook/src/main.rs`, find (line 296 to 297, exactly once):

```rust
    #[test]
    fn long_strings_are_cut_on_a_char_boundary() {
```

replace with

```rust
    #[test]
    fn a_claude_desktop_request_gets_the_islands_decision_in_claude_codes_shape() {
        // B8: a Claude Code session from the Claude app is answered from the card like any Claude Code session; nothing in the relay changes for it.
        let allow = r#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#;
        assert_eq!(stdout_for(Some("allow"), agents::CLAUDE_DESKTOP, "PermissionRequest").as_deref(), Some(allow));
        assert!(stdout_for(Some("deny"), agents::CLAUDE_DESKTOP, "PermissionRequest").unwrap().contains(r#""behavior":"deny""#));
        // No decision (declined, timed out, app closed): nothing at all, so the Claude app shows its own prompt.
        assert_eq!(stdout_for(None, agents::CLAUDE_DESKTOP, "PermissionRequest"), None);
    }

    #[test]
    fn long_strings_are_cut_on_a_char_boundary() {
```

- [ ] **5.6 Verify.**
  - `cd windows && npm run check:cat 2>&1 | tail -5` → `fail 0`. Then `npm run check:projects` and `npm run check:sidekick`, and `npx tsc --noEmit -p .` (or the repo's usual type check; see `package.json`).
  - Rust: `windows/scripts/cargo-linux.sh test -p notchmeow-hook --target-dir /repo/windows/target/b8 2>&1 | tail -5` → the new test passes with the rest.
- [ ] **5.7 Review.** `nm-reviewer`. The reviewer checks that:
  - the external-agent decline is unchanged for every other tag;
  - no path sends `approvalDecision` without a click (`island.ts` `decide` is the only caller);
  - the one-card rule at `hooks.ts:435` is untouched.

## Task 6: Windows and Linux: a card the relay no longer waits for goes (F5 port, plus the relay hang-up)

**Why.** Rust stops waiting in three ways:
- the 800 ms ack was missed;
- the 108 s ran out;
- the page declined.

And the relay can hang up: it exits when the agent took the answer in its own app (a Claude App session answered in the app, now common with B8), or when its own 110 s run out. In every case, before this task, the page's card stayed up and clickable until its own 110 s, a click went nowhere, and the one-card rule declined every other request meanwhile. Upstream `9ccf755` (#857) covers the first three with an `approval-expired` event. The hang-up is NotchMeow's addition, and the Mac's twin of it is the fd read source at `HookServer.swift:738-745`.

**Files:** modify `windows/src-tauri/src/pipe.rs` and `windows/src/island/hooks.ts`; create `windows/scripts/cat-tests/b8-expired.test.mjs`.
**Model:** Sonnet 5.5, high (`nm-implementer-deep`), trigger 1: the `select!` below races the decision channel against a read of the relay's connection. Check tokio's `select!` and cancellation docs with context7 first (library name and question only).

- [ ] **6.1 Rust, test first.** At the end of `windows/src-tauri/src/pipe.rs` add:

```rust
#[cfg(test)]
mod tests {
    use super::*;
    use tokio::io::AsyncWriteExt;

    #[tokio::test]
    async fn the_relay_hanging_up_is_seen() {
        let (mut ours, theirs) = tokio::io::duplex(64);
        drop(theirs);
        tokio::time::timeout(Duration::from_secs(1), relay_gone(&mut ours)).await.expect("a closed relay is seen at once");
    }

    #[tokio::test]
    async fn a_relay_that_waits_quietly_is_not_gone() {
        let (mut ours, _theirs) = tokio::io::duplex(64);
        assert!(tokio::time::timeout(Duration::from_millis(100), relay_gone(&mut ours)).await.is_err(), "a quiet relay is still waiting");
    }

    #[tokio::test]
    async fn stray_bytes_do_not_end_the_wait_but_a_hang_up_after_them_does() {
        let (mut ours, mut theirs) = tokio::io::duplex(64);
        theirs.write_all(b"x").await.unwrap();
        assert!(tokio::time::timeout(Duration::from_millis(100), relay_gone(&mut ours)).await.is_err());
        drop(theirs);
        tokio::time::timeout(Duration::from_secs(1), relay_gone(&mut ours)).await.expect("then the hang-up is seen");
    }

    #[tokio::test]
    async fn a_decision_still_wins_and_a_decline_is_no_decision() {
        let (tx, mut rx) = mpsc::channel::<Reply>(4);
        tx.send(Reply::Ack).await.unwrap();
        tx.send(Reply::Decision("allow".into())).await.unwrap();
        assert_eq!(wait_for_decision("t1", &mut rx).await.as_deref(), Some("allow"));
        let (tx, mut rx) = mpsc::channel::<Reply>(4);
        tx.send(Reply::Decline).await.unwrap();
        assert_eq!(wait_for_decision("t2", &mut rx).await, None);
    }
}
```

Run: `windows/scripts/cargo-linux.sh test -p notchmeow --lib pipe:: --target-dir /repo/windows/target/b8 2>&1 | tail -5`. Expected: FAIL, `cannot find function relay_gone`. (`wait_for_decision` and `relay_gone`'s caller log through `crate::log::line`, which only captures in memory under `#[cfg(test)]`, `log.rs:10-15`: nothing is written.)

- [ ] **6.2 Rust, the code.** In `pipe.rs`, find (lines 215 to 224, exactly once):

```rust
    let decision = wait_for_decision(&id, &mut rx).await;
    app.state::<Pending>().0.lock().unwrap().remove(&id);

    // No decision: say nothing at all. notchmeow-hook then writes nothing to stdout
    // and Claude Code asks in the terminal, exactly as if NotchMeow were closed.
    if let Some(d) = decision {
        let _ = pipe.write_all(format!("{d}\n").as_bytes()).await;
        let _ = pipe.flush().await;
    }
    pipe.finish();
}
```

replace with

```rust
    // The relay may hang up while we wait: it exits when the agent took the answer in its own app, or at its own 110 s. Then nobody is waiting for us.
    let decision = tokio::select! {
        d = wait_for_decision(&id, &mut rx) => d,
        () = relay_gone(&mut pipe) => {
            log::line(format!("hook id={id} relay hung up — card taken down"));
            None
        }
    };
    app.state::<Pending>().0.lock().unwrap().remove(&id);

    // No decision: say nothing at all. notchmeow-hook then writes nothing to stdout
    // and Claude Code asks in the terminal, exactly as if NotchMeow were closed.
    // The island is told, so a card still up for this request goes instead of holding the view with nobody to answer (B8; upstream F5, #857).
    match decision {
        Some(d) => {
            let _ = pipe.write_all(format!("{d}\n").as_bytes()).await;
            let _ = pipe.flush().await;
        }
        None => {
            let _ = app.emit_to(WINDOW_LABEL, "approval-expired", &id);
        }
    }
    pipe.finish();
}

/// Resolves when the relay closes its end of the connection, or the read fails. The relay sends one line and then only waits, so any stray byte is ignored.
async fn relay_gone<R: AsyncRead + Unpin>(relay: &mut R) {
    let mut byte = [0u8; 1];
    loop {
        match relay.read(&mut byte).await {
            Ok(0) | Err(_) => return,
            Ok(_) => continue,
        }
    }
}
```

  - **Points for the implementer to check, not guess:**
    - `select!` drops the losing future. Dropping `wait_for_decision` loses nothing: `rx` stays in `handle`, and the `Pending` entry is removed right after. Dropping `relay_gone` loses at most one stray byte.
    - A click after the hang-up finds no `Pending` entry and is logged as "no pending request" (`send`, `pipe.rs:263-275`). It is never written anywhere.
    - On Windows, a `NamedPipeServer` read after the client process exits returns `Ok(0)` or `Err(BrokenPipe)`; both end the wait.
    - The relay (`hook/src/main.rs` `talk`) never half-closes its write side before reading, so the hang-up is not seen early.
- [ ] **6.3 The page, test first.** Create `windows/scripts/cat-tests/b8-expired.test.mjs`:

```js
import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";

// B8 / upstream F5 (#857): Rust tells the page when it stopped waiting for a request with no decision (the ack missed, its 108 s, a decline, or the relay hung up).
// A card still up for that very request goes, as the 110 s timer would take it; another request's card stays. hooks.ts needs a browser, so it is pinned by source.
const read = (rel) => fs.readFileSync(new URL(`../../${rel}`, import.meta.url), "utf8");
const hooks = read("src/island/hooks.ts");
const pipe = read("src-tauri/src/pipe.rs");

test("Rust emits approval-expired with the request id whenever it gives up without a decision", () => {
  assert.match(pipe, /None => \{\s*let _ = app\.emit_to\(WINDOW_LABEL, "approval-expired", &id\);/);
  assert.match(pipe, /\(\) = relay_gone\(&mut pipe\) =>/);
});

test("the page drops the card only for its own request, and through the one path the timer uses", () => {
  const at = hooks.indexOf('void onEvent<string>("approval-expired"');
  assert.ok(at > 0, "the page listens");
  const body = hooks.slice(at, hooks.indexOf("});", at));
  assert.match(body, /if \(State\.pendingApproval\?\.requestId !== requestId\) return;/);
  assert.match(body, /dropPendingCard\(island\);/);
  assert.match(hooks, /pendingTimeout = window\.setTimeout\(\(\) => dropPendingCard\(island\), 110_000\);/);
  assert.doesNotMatch(body, /approvalDecision|approvalAck/, "an expiry never answers anything");
});
```

Run `cd windows && node --experimental-strip-types --test scripts/cat-tests/b8-expired.test.mjs`. Expected: FAIL.

- [ ] **6.4 The page, the code.** In `windows/src/island/hooks.ts`:
  - Find (line 84, exactly once):

```ts
  void onEvent<HookPayload>("hook", (payload) => takeHook(island, payload));
}
```

replace with

```ts
  void onEvent<HookPayload>("hook", (payload) => takeHook(island, payload));
  // Rust stopped waiting for a request with no decision (the ack missed, its 108 s, a decline, or the relay hung up because the agent took the answer in its own app):
  // a card still up for that request would be lying (B8; upstream F5, #857).
  void onEvent<string>("approval-expired", (requestId) => {
    if (State.pendingApproval?.requestId !== requestId) return;
    dropPendingCard(island);
  });
}

/** The waiting card goes with no decision: its 110 s ran out, or Rust stopped waiting for it (`approval-expired`). Its pill goes back to working. */
function dropPendingCard(island: Island) {
  if (pendingTimeout != null) window.clearTimeout(pendingTimeout);
  pendingTimeout = null;
  if (!State.pendingApproval) return;
  State.subagentApprovalOver(State.pendingApproval);
  State.pendingApproval = null;
  State.isPinned = false;
  island.dropPin();
  State.updateTask(CLAUDE_ID, "working");
  State.setPillBadge(CLAUDE_ID, null);
  if (State.view === "approval") island.setView(State.defaultView());
  resurfaceChatApproval(island);
  State.notify();
}
```

  - Find (lines 473 to 485, exactly once):

```ts
      pendingTimeout = window.setTimeout(() => {
        pendingTimeout = null;
        if (!State.pendingApproval) return;
        State.subagentApprovalOver(State.pendingApproval);
        State.pendingApproval = null;
        State.isPinned = false;
        island.dropPin();
        State.updateTask(CLAUDE_ID, "working");
        State.setPillBadge(CLAUDE_ID, null);
        if (State.view === "approval") island.setView(State.defaultView());
        resurfaceChatApproval(island);
        State.notify();
      }, 110_000);
```

replace with

```ts
      pendingTimeout = window.setTimeout(() => dropPendingCard(island), 110_000);
```

  - A chat's own card (`chatApprovals`) keeps its own 110 s timer. Its expiry is not in B8: a chat run's hook is ended by the chat itself (`releaseChatApprovals`).
- [ ] **6.5 Verify.**
  - `windows/scripts/cargo-linux.sh test -p notchmeow --lib pipe:: --target-dir /repo/windows/target/b8` → 4 passed.
  - `windows/scripts/cargo-linux.sh test --workspace --target-dir /repo/windows/target/b8 2>&1 | tail -5` → no failure.
  - `windows/scripts/cargo-linux.sh clippy -p notchmeow --target-dir /repo/windows/target/b8 -- -D warnings`, if the repo's CI runs clippy (check `.github/workflows/windows-tests.yml`).
  - `cd windows && npm run check:cat` → `fail 0`.
  - The Windows named-pipe path is owed to CI: nothing runs on Windows here.
- [ ] **6.6 Review.** `nm-reviewer`. The reviewer checks that:
  - no path writes a decision after the hang-up;
  - the `Pending` entry is always removed;
  - the page ignores another request's expiry;
  - `dropPendingCard` does what the old timer body did, line for line.

## Task 7: Docs

**Files:** `CLAUDE.md`, `docs/AGENTS.md`, `windows/README.md`, `docs/INTEGRATIONS.md`.

- [ ] In `CLAUDE.md` (line 79, the U1 bullet), find (exactly once):

```
their host is the Claude app and their permission requests stay in that app
```

replace with

```
their host is the Claude app and, since B8 (`docs/superpowers/plans/2026-11-05-b8-cards-for-every-agent.md`), their permission requests and questions get the notch's cards like any Claude Code session's (only a tagged agent's are answered "ask": `HookOrigin.answersAskAtOnce`)
```

- [ ] In `docs/AGENTS.md`, find (line 104, exactly once):

```
and their permission requests stay in the Claude app (NotchMeow answers `ask`, so the app shows its own prompt).
```

replace with

```
and their permission requests (and on the Mac their questions) get the notch's cards like any Claude Code session's (B8). While the Claude app is in front, focus awareness steps back and the app's own prompt answers. Gemini CLI, Antigravity and other tagged agents keep stepping back: their hooks fire on every tool call, so there is no request to put on a card.
```

- [ ] In `windows/README.md`, add one bullet next to line 311 ("The Open of a Claude Code session from the Claude app"): Claude App sessions get the permission card like any Claude Code session (B8). The card goes as soon as Rust stops waiting for its request, or the relay hangs up because the answer was given in the app (`approval-expired`, upstream F5).
- [ ] In `docs/INTEGRATIONS.md` (French, in the `PermissionRequest` section near line 45), add one line: « Les sessions Claude Code de l'app Claude (`claude-desktop`) ont leurs cartes comme les autres (B8) ; Gemini CLI, Antigravity et les autres agents tagués répondent toujours `ask`. »
- [ ] Review: `nm-reviewer` on wording only (no `antislop` runs: the owner has not asked).

## Task 8: Whole-branch review

- [ ] `nm-reviewer-deep` (Sonnet 5.5, high) on `git diff main...HEAD`, with `security-review`. The reviewer checks:
  - **No allow without a click.** No path answers allow, always or an answer without a click: the Mac's `sendApprovalDecision`/`sendQuestionAnswers` callers, the Windows `decide` handler and `approvalDecision` callers.
  - **Untrusted fields stay data.** The `claude-desktop` tag comes only from the exact entrypoint value or the payload; a payload's `nm_agent` is untrusted data in both relays and both apps, and it only chooses between "card" and "ask", never allow.
  - **Gemini, Antigravity and other tags are unchanged.**
  - **The Projects contract change is consistent across the three ports**, and the fixtures are regenerated, not hand-edited.
  - **Nothing logs a path, prompt or command:** `nbLog` lines unchanged, and the Rust log lines are fixed sentences plus an id.
  - **F5 has no window where a stale card can send a decision to a different request.**
- [ ] Beside it, as the repo does for final reviews: the silent-failure and test-gap agents on the diff, and `antislop-code` on the diff (addendum).
- [ ] Fix rounds go back to the task's implementer and `nm-reviewer`. Then the controller pings the main session with the report: what ran, what is owed (Windows named pipe in CI; Checkpoint 1's results), and the ledger.

## Done means

- **Mac.** A Claude App session's permission request and question get the notch's cards when the app is not in front, and step back when it is. Its notes name "Claude App", its pill's tap opens the app, and its question link reads "Reply in Claude App".
- **Windows/Linux.** Its permission request gets the card. A card Rust no longer waits for goes at once.
- **Unchanged.** Gemini CLI, Antigravity and every other tagged agent step back as before. Codex, Cursor, VS Code and terminal sessions are unchanged.
- **Projects** counts a carded Claude App ask as a card wait and a stepped-back one as in-app.
- **Tests.** Every script named in Tasks 1 to 6 passes, both Mac builds succeed, `npm run check:cat`, `check:projects` and `check:sidekick` pass, and the Rust workspace tests pass in Docker.
- **Checkpoint 1** is recorded with the owner's results.

## Not in B8 (follow-ups)

- **B1 with F11:** the FIFO queue for permission requests and questions (Sonnet 5.5, trigger 1), its own plan.
- **A Windows/Linux question card and `--ask` hook** (decision 7).
- **The question card's click guard (Mac).** `QuestionView` has no 600 ms guard today (`ApprovalClickGuard` is `ApprovalView`'s only), for terminal sessions as for Claude App ones. Adding one would change a shipped view's behaviour, so it needs the owner's word.
- **Windows parity for `HookOrigin.pendingVerdict`.** On Windows, a session's resolving event does not yet take a card down; Task 6 covers the relay's own end.
- **A per-agent focus-awareness switch** (decision 3).

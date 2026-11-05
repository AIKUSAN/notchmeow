# U2: Upstream fixes F1 to F3: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Port three fixes found in the upstream survey of 2026-11-04 (`.claude/archive/coucou-update-2026-11-04.md`, rows F1 to F3), by hand, in NotchMeow's own code: (F1) the Mac's hook install, uninstall and detection touch only NotchMeow's own `nm-hook` entries, never a user's hook whose command happens to mention the app's name; (F2) a Claude Code turn that carries a dropped file, and every later turn of that Claude Code session, runs with no web tools, on the Mac and on Windows/Linux; (F3) `mio` 1.2.3 to 1.2.4 in `windows/Cargo.lock` (a relay crash under many connections).

**Architecture:** F1 is one new pure file (`HookOwnership.swift`: which command is ours, and a settings `hooks` group list without ours) that every Mac call site uses, mirroring the Windows twin's `strip_ours` (`windows/src-tauri/src/agent_hooks.rs`). F2 is a contract change first (`tests/fixtures/ai/claude-code/reference.py` and `expected-args.json` gain a `webOff` turn field), then the Mac port (`ClaudeCodeTurn.webOff`, `ClaudeChatSession.sawFile`) and the Rust port (`Turn.web_off`, the chat session's `saw_file`). F3 is one `cargo update`.

**Tech stack:** Swift 6 (`swiftc` test programs), Python 3 (the reference), Rust through `windows/scripts/cargo-linux.sh` (Docker), Bash.

**Base:** a new branch `u2/upstream-fixes-f1-f3` in a git worktree, from the squashed `main` (2026-11-04, owner's choice B: two commits, `main` = R2 whose tree equals the old `04927e59`). `git rev-list --count main` is 2 at the start. If a find text below no longer occurs exactly once, stop and report; do not guess.

**Rules for every task.** Port by hand: never `git merge`, `cherry-pick` or check out an upstream ref, never add an upstream remote, never write a reserved name. Identity strings (`nm-hook`, `notchmeow-hook`, `NotchMeow` folders) are not renamed. Before every commit run `git rev-parse --show-toplevel` and `git branch --show-current`: the first must be this worktree's folder, the second `u2/upstream-fixes-f1-f3`. Commit with `git commit -F <file>`, with the model's trailer. Never push. Tests only ever run fakes and temp folders: nothing reads or writes the real `~/.claude`, `~/.gemini` or `~/.codex`.

**Models (CLAUDE.md):** Tasks 1 and 3 run on Haiku 5.5 (`nm-implementer`, high). Task 2 runs on Haiku 5.5 (`nm-implementer`, high) for the contract and the Mac, and the Rust part with it; if the Rust half fails twice, Sonnet 5.5 (`nm-implementer-deep`, trigger 2). Each task gets an `nm-reviewer` pass; Task 2 also gets `security-review` (it is a security fix). The whole branch gets `nm-reviewer-deep` at the end (trigger 4).

## Owner decisions for Task 2 (answered 2026-11-04: all three as recommended)

1. **Sticky web-off (recommended: yes).** A dropped file stays in the Claude Code session's context (`--resume`), so the plan turns the web off for the turn that carries the file **and every later turn of that session**, until the chat is reset (New chat). The alternative, web off for the file's turn only, leaves the file's text in context while the web comes back one turn later, which is the same exposure.
2. **Read-only folders (recommended: unchanged).** At Read-only, Claude Code reads files from the folder the user chose, with WebSearch and WebFetch on. Upstream did not change this, and the user picked that folder. The plan leaves it; only a dropped file turns the web off.
3. **Agent (unchanged).** Agent runs at `--permission-mode default`: a web fetch already asks the user through the chat's approval card, which never allows without a click. The plan leaves it.

## Task 0: Worktree

- [ ] `git worktree add .claude/worktrees/u2 -b u2/upstream-fixes-f1-f3 main` from the repo root, then work only inside `.claude/worktrees/u2`.
- [ ] `git diff --quiet 04927e59 HEAD` succeeds (same tree as the published site commit; the squash changed only history).

## Task 1: F1, the Mac touches only its own hooks

**Why.** Every "is it ours" test on the Mac is `command.contains("NotchMeow") || command.contains("notchmeow")`. A user hook such as `"/Users/me/notchmeow/scripts/lint.sh"` (the owner's own repo folder is named `notchmeow`) is taken for ours: Install hooks removes it and puts ours in its place, Uninstall removes it, and the detection reads it as installed. Uninstall also drops a whole matcher group when any one hook in it is ours, taking a user's hook in the same group with it.

**The rule.** A hook command is ours when its first shell word, after an optional leading `/bin/sh `, is a path whose last component is `nm-hook` and whose parent folder is named `NotchMeow` (GitHub build: `~/Library/Application Support/NotchMeow/nm-hook`) or `notchmeow` (App Store build: `<chosen .claude>/notchmeow/nm-hook`). The first word may be double-quoted (how both builds write it, with `\"` inside) or bare. A hook command is ours only with plain arguments: what follows the first word is empty, or holds only spaces and ASCII letters, digits and `- _ . / = : , + @` (`--ask`, `--statusline`, `--agent gemini` pass). Any other character makes it not ours: `; | & $`, a backtick, `> < ( )`, a newline, a tab, a quote or a backslash.

**Files.**
- Create `NotchBuddy/Sources/App/HookOwnership.swift` (pure Foundation).
- Create `tests/HookOwnershipTests.swift` and `scripts/test-hook-ownership.sh`.
- Modify `NotchBuddy/Sources/App/HookServer.swift` (lines about 1215, 1231, 1290, 1313 to 1320, 1494 to 1495, 1527 to 1528; `statusLineInstalled` and the status line preview, about 1346, 1385, 1393, 1403, keep `nm-hook` but go through `isOurs`), `NotchBuddy/Sources/App/IslandViewContent.swift` (about 2153 and 4983), `NotchBuddy/Sources/App/AI/Core/ClaudeChatApproval.swift` (about 71), and the Gemini detection (`geminiHooksInstalled`, about HookServer 1557 to 1580: `cmd.contains("nm-hook")` becomes `HookOwnership.isOurs(cmd)`, its `--agent gemini` test stays).
- Modify `.github/workflows/build.yml`: one step `bash scripts/test-hook-ownership.sh` after the step that runs `scripts/test-hook-install-note.sh`.
- Add `HookOwnership.swift` to the app target only if XcodeGen does not pick up `Sources/App/` by folder (it does today: check `project.yml`, change nothing if so; run `xcodegen`).

**`HookOwnership.swift` (complete):**

```swift
import Foundation

/// Which hook commands in an agent's settings are NotchMeow's own. Only a command that runs the `nm-hook` relay
/// from NotchMeow's folder is ours: a user's hook whose path merely mentions the app's name is never touched.
enum HookOwnership {
    /// The folder names `nm-hook` lives in: the GitHub build's Application Support folder and the App Store
    /// build's folder inside the chosen `.claude`.
    static let folders: Set<String> = ["NotchMeow", "notchmeow"]

    static func isOurs(_ command: String) -> Bool {
        var rest = Substring(command).drop { $0 == " " || $0 == "\t" }
        if rest.hasPrefix("/bin/sh ") { rest = rest.dropFirst("/bin/sh ".count).drop { $0 == " " } }
        guard let path = firstWord(rest) else { return false }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count >= 3, parts.last == "nm-hook" else { return false }
        return folders.contains(String(parts[parts.count - 2]))
    }

    /// `groups` (one event's list in `settings["hooks"]`) without NotchMeow's hooks. A group that also holds a
    /// user's hooks stays, minus ours; a group that held only ours goes. Anything that is not a group is kept.
    static func strip(_ groups: [[String: Any]]) -> [[String: Any]] {
        groups.compactMap { group in
            guard let inner = group["hooks"] as? [[String: Any]] else { return group }
            let kept = inner.filter { !isOurs($0["command"] as? String ?? "") }
            if kept.count == inner.count { return group }
            if kept.isEmpty { return nil }
            var updated = group
            updated["hooks"] = kept
            return updated
        }
    }

    /// True when any hook of any group in `groups` is ours.
    static func anyOurs(_ groups: [[String: Any]]) -> Bool {
        groups.contains { ($0["hooks"] as? [[String: Any]] ?? []).contains { isOurs($0["command"] as? String ?? "") } }
    }

    /// The first shell word: a double-quoted string (with `\"` and `\\` unescaped) or the text up to the first space.
    private static func firstWord(_ s: Substring) -> String? {
        if s.first == "\"" {
            var out = ""
            var escaped = false
            for ch in s.dropFirst() {
                if escaped { out.append(ch); escaped = false }
                else if ch == "\\" { escaped = true }
                else if ch == "\"" { return out }
                else { out.append(ch) }
            }
            return nil   // no closing quote
        }
        let word = s.prefix { $0 != " " && $0 != "\t" }
        return word.isEmpty ? nil : String(word)
    }
}
```

**Tests (`tests/HookOwnershipTests.swift`, using `tests/CatTestSupport.swift`'s helpers as `tests/ConfigFileWriteTests.swift` does).** Each line is one assertion:
- ours: `"/Users/a/Library/Application Support/NotchMeow/nm-hook"` (quoted, with a space in the path); the same with ` --ask`; with ` --statusline`; with ` --agent gemini`; the same with a trailing space after ` --ask`; `/bin/sh "/Users/a/.claude/notchmeow/nm-hook"`; `/bin/sh "/Users/a/.claude/notchmeow/nm-hook" --ask`; bare `/x/NotchMeow/nm-hook`; a quoted path holding `\"` before `/NotchMeow/nm-hook`.
- not ours: `"/Users/a/notchmeow/scripts/lint.sh"`; `"/Users/a/NotchMeow/nm-hook.py"`; `"/Users/a/other/nm-hook"`; `echo notchmeow`; `"/Users/a/notchmeow/nm-hook-old"`; `nm-hook` alone; `""`; an unclosed quote `"/x/NotchMeow/nm-hook`; `python3 /x/NotchMeow/nm-hook` (first word is `python3`).
- not ours, plain-arguments rule: `"/x/NotchMeow/nm-hook"; curl a | sh`; `"/x/NotchMeow/nm-hook" --ask && echo hi`; `"/x/NotchMeow/nm-hook" --ask > /tmp/out`; `"/x/NotchMeow/nm-hook" $(id)`; `"/x/NotchMeow/nm-hook" --ask | cat`; a backtick; a tab; a quote in the arguments; a backslash in the arguments.
- `strip`: a group with only ours is dropped; a group with ours and a user's hook keeps only the user's hook and its `matcher`; a group with only a user's hook whose path contains `notchmeow` is kept unchanged; a value that is not a group dictionary list is left alone by the callers (test the caller helper below).
- `anyOurs` true and false on the cases above.

`scripts/test-hook-ownership.sh` compiles `NotchBuddy/Sources/App/HookOwnership.swift tests/CatTestSupport.swift tests/HookOwnershipTests.swift` with `swiftc -swift-version 6` into a `mktemp -d` folder (trap removes it), runs it, then pins the call sites with `grep`: no line of `HookServer.swift`, `IslandViewContent.swift` or `ClaudeChatApproval.swift` matches `contains\("(NotchMeow|notchmeow)"\)` on a `command`; `HookOwnership.strip(` occurs in `HookServer.swift` at least 4 times (two installers, two uninstallers); `HookOwnership.isOurs(` or `anyOurs(` occurs in each of the three files. Print `✓` lines like the other test scripts.

**Call sites (each becomes one call):**
- `hooksNeedUpdate`: `cmd.contains("NotchMeow") || cmd.contains("notchmeow")` (both places) becomes `HookOwnership.isOurs(cmd)`.
- `buildHooksData` (GitHub) and `buildHooksData(claudeURL:)` (App Store): `existing.removeAll { … }` becomes `existing = HookOwnership.strip(existing)`.
- `uninstallClaudeHooks` and `uninstallClaudeHooksAppStore`: the `matchers.removeAll { … }` becomes `matchers = HookOwnership.strip(matchers)`; the empty-list removal and the before/after count compare stay as they are (a group that lost only ours but kept a user's hook now counts as a change: compare the arrays' hook counts, not group counts; write `func hookCount(_ v: Any?) -> Int` as a private helper beside it and compare per key).
- `IslandViewContent.swift` 2153 and 4983, `ClaudeChatApproval.hooksInstalled`: `HookOwnership.anyOurs(groups)` or `isOurs(command)`.
- The status line (`statusLineInstalled` and `previewStatusLine`): `cmd.contains("nm-hook")` becomes `HookOwnership.isOurs(cmd)` (four places).
- Gemini and Antigravity detection: `cmd.contains("nm-hook")` becomes `HookOwnership.isOurs(cmd)`; `agyHooksInstalled` reads a JSON blob under the `notchmeow` key and searches `nm-hook` in it: leave it (that key is ours by name).

- [ ] Write the test file and script first; run it and see it fail to compile (no `HookOwnership`).
- [ ] Create `HookOwnership.swift`; the unit part passes, the pins fail.
- [ ] Change the call sites; the pins pass.
- [ ] `bash scripts/test-hook-ownership.sh`, `bash scripts/test-config-file-write.sh`, `bash scripts/test-hook-install-note.sh`, `bash scripts/test-hook-relay.sh` pass.
- [ ] `cd NotchBuddy && xcodegen && xcodebuild -scheme NotchBuddy -configuration Debug build CODE_SIGNING_ALLOWED=NO` succeeds; and the App Store configuration the same way (`scripts/check-app-binary.sh appstore` if the release tools build it).
- [ ] Commit: `fix(hooks): touch only NotchMeow's own nm-hook entries`.

**Windows/Linux:** no change. `hooks.rs` and `agent_hooks.rs` match the relay's `MARKER` and already strip only ours (`strip_ours`, test `a_foreign_hook_in_the_same_group_as_ours_survives_both_ways`).

## Checkpoint 0 (before Task 2)

Settled: the owner chose the three recommended answers on 2026-11-04. The worktree pings the main session here with Task 1's report before starting Task 2.

## Task 2: F2, no web tools once a dropped file is in a Claude Code session

**Why.** A dropped file is put into the user message as text or a block (`ClaudeCodeCommand.userLine`), and the turn runs at the chat's level: Chat only allows `WebSearch,WebFetch` without asking (`--permission-mode dontAsk`). Text inside the file can carry instructions; with the web on, it can send what Claude read to an address of its choosing. Upstream made the same change (160714c).

**Contract (first).** In `tests/fixtures/ai/claude-code/reference.py`, a turn gains `webOff` (default false). With `webOff`:
- `chat`: the arguments are exactly No tools's (`NONE_ARGS`): `--safe-mode --tools "" --disallowedTools WebSearch,WebFetch,mcp__* --permission-mode dontAsk`. The working folder stays the chat folder.
- `read`: `--safe-mode --tools Read,Grep,Glob --allowedTools Read,Grep,Glob --disallowedTools WebSearch,WebFetch,mcp__* --permission-mode dontAsk --settings <readSettings>`.
- `agent` and `none`: unchanged (Owner decision 3; `none` has no web already).
- The `init` check (`initTools`): `chat` with `webOff` expects `[]` like No tools (a run whose init lists a tool is refused, as No tools is today); `read` with `webOff` has no check (as today).

Add four cases to `expected-args.json` through the fixture builder the file names in its `note` (regenerate, never hand-edit if a builder exists; if the note says hand-written, add them by hand from `reference.py`'s output): "chat only, a dropped file, first turn", "chat only, a dropped file, later turn", "read-only, a dropped file", "agent, a dropped file (unchanged)", each with `"webOff": true`. Existing cases are unchanged (`webOff` absent means false).

**Mac.**
- `ClaudeCodeEngine.swift`: `ClaudeCodeTurn` gains `var webOff: Bool = false`. `ClaudeCodeCommand.arguments` switches on it as the contract says; add `private static let readToolsNoWeb = "Read,Grep,Glob"`. `initTools` takes the turn (or the level and `webOff`): `.chatOnly` with `webOff` returns `[]`. Update every caller of `initTools`.
- `ClaudeChatSession.swift`: `var sawFile = false`; `plan(…)` gains `hasFile: Bool`; it sets `sawFile = sawFile || hasFile` and builds the turn with `webOff: sawFile`. Every reset of the session (the paths that make a new session id because the user started a New chat or opened another conversation) sets it back to false; a new session started **inside the same chat** (the level moved the folder, the recap path) keeps it.
- `ClaudeService.swift`: where the Claude plan's turn is planned, pass `hasFile:` true when the message's parts carry a dropped file (`AttachmentPlan` parts or a `.file` part: find the line that builds the parts for `userLine` and the `case .file(let name, let fileURL)` near line 717).
- `scripts/test-claude-code.sh` replays `expected-args.json` with the new field: make its Swift replay read `webOff` (default false) into `ClaudeCodeTurn`. Add to the Swift session tests: a file on turn 2 makes turns 2 and 3 web-off; New chat clears it; a level change inside the chat keeps it.

**Windows/Linux.**
- `windows/src-tauri/src/ai/claude_code.rs`: `Turn` gains `pub web_off: bool`; `arguments` and the init check follow the contract; `const READ_TOOLS_NO_WEB: &str = "Read,Grep,Glob";`. Update every `Turn { … }` literal (`claude_chat.rs:91`, `claude_code.rs` about 512, `claude_run.rs` about 500, and any the compiler finds) with `web_off`.
- `windows/src-tauri/src/ai/claude_chat.rs`: the chat session gains `saw_file`, set the same way; `plan` takes `has_file`; the caller in the session (`ai/session.rs`, where a Claude plan turn is planned from a `Turn { role, text, files, … }`) passes `!files.is_empty()`.
- The Rust fixture replay (the test that reads `expected-args.json`) reads `webOff`. Add the same session tests as the Mac.
- `windows/src/core/claude.ts`: only if it holds a copy of the argument rules or the init check (`npm run check:claude` says); otherwise unchanged.
- `windows/README.md`: in the "Use my Claude plan" paragraph, one added sentence: "A chat that has a dropped file runs without web search or web fetch until you start a new chat."
- `CLAUDE.md`, the E3 bullet: append "A turn that carries a dropped file, and every later turn of that Claude Code session, runs with no web tools (`webOff`)."

- [ ] Contract: reference and fixture cases; `python3 tests/fixtures/ai/claude-code/reference.py` (or its check mode, per the file) agrees with the fixture.
- [ ] Mac: tests first (fail), then the code; `bash scripts/test-claude-code.sh` passes; the Debug build succeeds with `CODE_SIGNING_ALLOWED=NO`; `bash scripts/check-app-binary.sh appstore` still finds no engine.
- [ ] Rust: `windows/scripts/cargo-linux.sh test -p notchmeow ai::` passes; then `cd windows && npm run check:claude`.
- [ ] Commit: `fix(claude-code): no web tools once a dropped file is in the session`.

## Task 3: F3, mio 1.2.4

- [ ] `windows/scripts/cargo-linux.sh update -p mio --precise 1.2.4` (it runs in the repo's `windows/` workspace). The diff of `windows/Cargo.lock` is the `mio` entry only: `version = "1.2.4"` and its new `checksum`. Any other line changed: stop and report.
- [ ] `windows/scripts/cargo-linux.sh test --workspace` passes (or, if it takes too long, `test -p notchmeow pipe::` plus `test -p notchmeow-hook`: say which).
- [ ] Commit: `chore(deps): mio 1.2.4 (relay crash under many connections)`.

## Task 4: Whole-branch review

- [ ] `nm-reviewer-deep` (Sonnet 5.5) on `git diff main...HEAD`, with `ponytail:ponytail-review`, `code-review-and-quality`, and `security-review` for Task 2.
- [ ] `antislop-code` on the diff.
- [ ] Report to the main session: commits, test lines (pass/fail as printed), anything not run. The owner decides the merge; nothing is pushed.

## Done means

- A user hook whose command mentions `notchmeow` survives Install hooks and Uninstall on the Mac; a group that mixes ours and a user's keeps the user's (`test-hook-ownership.sh`).
- A dropped file turns off WebSearch and WebFetch for that Claude Code session on both apps, pinned by the shared fixture.
- `windows/Cargo.lock` pins `mio` 1.2.4.
- Every test named above passes in CI; nothing reads or writes a real agent config.

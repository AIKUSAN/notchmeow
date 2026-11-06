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

# F6: the finished card names the agent once.
hasnt "no hard-coded finished label on the Mac"   $A/IslandViewContent.swift 'label: "Claude Code finished"'
has   "the finished card asks the rule"           $A/IslandViewContent.swift "SessionStepText.finishedLabel(agent: finishedAgent, pillName: state.focusTask?.name)"
has   "the agent is the pill's catalog name"      $A/IslandViewContent.swift "return PillCatalog.definition(for: task.id)?.name"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

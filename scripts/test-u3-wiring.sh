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
has   "the first failed accept of a streak is logged"       $A/HookServer.swift 'NSLog("HookServer: accept failed, retrying (errno \(code))")'
has   "a successful accept starts a new streak"             $A/HookServer.swift "            streak.reset()"

# F6: the finished card names the agent once.
hasnt "no hard-coded finished label on the Mac"   $A/IslandViewContent.swift 'label: "Claude Code finished"'
has   "the finished card asks the rule"           $A/IslandViewContent.swift "SessionStepText.finishedLabel(agent: finishedAgent, pillName: state.focusTask?.name)"
has   "the agent is the pill's catalog name"      $A/IslandViewContent.swift "return PillCatalog.definition(for: task.id)?.name"

# F7: a finish or an error in the app in front is quiet (Stop and StopFailure only; FocusAware's one read of the frontmost app).
lines "Stop and StopFailure each ask FocusAware"        $A/HookServer.swift "let endInFront = FocusAwareApp.endInFront(event: name, payload: payload, route: route)" 2
has   "the finish sound waits for the check"           $A/HookServer.swift 'if !endInFront { SoundEngine.shared.play("finish") }'
has   "the error sound waits for the check"            $A/HookServer.swift 'if !endInFront { SoundEngine.shared.play("error") }'
lines "neither card opens in front"                    $A/HookServer.swift "if focused && !endInFront {" 2
lines "the frontmost app is read in one place"         $A/FocusAwareApp.swift "NSWorkspace.shared.frontmostApplication" 1
hasnt "the pure rule reads nothing of the system"      $A/FocusAware.swift "NSWorkspace"

# F13: the island's text fields take no Writing Tools; the chat's pop-out window keeps it.
has   "the one helper"                                  $A/IslandViewContent.swift "writingToolsBehavior(inWindow ? .automatic : .disabled)"
lines "Question, Mail body, Mail fields, chat field"    $A/IslandViewContent.swift ".islandWritingTools(" 4
has   "the chat field keeps it in the window"           $A/IslandViewContent.swift ".islandWritingTools(inWindow: inWindow)"
has   "the conversation list knows where it is"         $A/IslandViewContent.swift "ConversationListPane(state: state, inWindow: inWindow)"
has   "the rename field too"                            $A/CompanionViews.swift ".islandWritingTools(inWindow: inWindow)"
lines "no other place sets the behaviour"               $A/IslandViewContent.swift "writingToolsBehavior(" 1

# F17: the service pollers ask the pure sums.
has   "Stripe adds up one currency"                     $A/StripePoller.swift "guard let balance = ServiceTotals.stripeBalance(json) else { return }"
hasnt "no sum across currencies"                        $A/StripePoller.swift 'allBuckets.compactMap { $0["amount"] as? Int }'
has   "GitHub reads the next page"                      $A/GithubPoller.swift "ServiceTotals.githubNextPage(after: page, pageCount: repos.count, totalRepos: totalRepos)"
has   "n8n remembers the first run"                     $A/N8nPoller.swift "ServiceTotals.n8nAnnounces(previous: self.lastExecutionId, id: id)"
has   "Windows: Stripe's one currency"                  windows/src-tauri/src/integrations.rs "stripe_balance(&json)"
has   "Windows: GitHub's pages"                         windows/src-tauri/src/integrations.rs "for page in 1..=github_pages(total_repos) {"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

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
  assert.match(read("src/island/island.ts"), /settleRequest\(this, req\.requestId, "answered"\);/);
  assert.match(hooks, /case "ledgerAnswered":\s*if \(left\) Hub\.sk\?\.approvalAnswered\(left\.ledgerAgent \?\? left\.pillId, left\.sessionId\);/);
  assert.match(swift, /static func ledgerAgent\(rawAgent: String\) -> String\? \{ isDesktop\(rawAgent: rawAgent\) \? desktopPill : nil \}/, "the Mac files it the same way");
});

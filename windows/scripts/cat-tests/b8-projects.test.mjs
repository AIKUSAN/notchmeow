import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import { cardlessClaudeAppHost } from "../../src/core/openagent.ts";
import { ProjectsModel } from "../../src/projects/model.ts";

// B8 fix, item 1: a Claude App request that gets no card feeds Projects as "Waiting in Claude App" (the in-app 10-minute wait), not as a card's wait. The rule is one
// pure helper, and hooks.ts calls it at the feed; hooks.ts needs a browser, so the call is pinned by source.

const T = 1_700_000_000_000;
const ask = { hook_event_name: "PermissionRequest", session_id: "s", cwd: "C:/dev/app", nm_agent: "claude-desktop", tool_name: "AskUserQuestion", request_id: "r1" };
const bash = { ...ask, tool_name: "Bash", request_id: "r2" };
const IN = { projectCats: {}, mainCat: "shrimpy", activePills: ["integration_claude"], open: false, focusId: "integration_claude", twoCats: false };

test("a Claude App AskUserQuestion request gets no card, so its wait is the Claude App's", () => {
  assert.equal(cardlessClaudeAppHost(ask, null), "Claude App");
});

test("a Claude App request while a card is pending for another request gets no card either", () => {
  assert.equal(cardlessClaudeAppHost(bash, "r1"), "Claude App");
});

test("a Claude App request that does get a card names no host here", () => {
  assert.equal(cardlessClaudeAppHost(bash, null), undefined);
  assert.equal(cardlessClaudeAppHost({ ...bash, request_id: "r1" }, "r1"), undefined, "the pending card's own request is not refused");
});

test("every other session's request, and every other event, is no Claude App wait", () => {
  assert.equal(cardlessClaudeAppHost({ ...ask, nm_agent: "" }, null), undefined, "a terminal's question keeps the card wait");
  assert.equal(cardlessClaudeAppHost({ ...ask, nm_agent: "gemini" }, null), undefined);
  assert.equal(cardlessClaudeAppHost({ ...bash, nm_agent: "" }, "r1"), undefined, "a terminal's request, even with a card pending");
  assert.equal(cardlessClaudeAppHost({ ...ask, hook_event_name: "PreToolUse" }, null), undefined, "only a permission request");
});

test("the card-less Claude App request is an in-app wait in Projects: it outlasts the card's 130 s and ends at 10 min", () => {
  const w = { t: T };
  const m = new ProjectsModel({ home: "/home/dev", now: () => w.t });
  m.hook(ask, cardlessClaudeAppHost(ask, null));
  const v = m.frame(IN).view;
  assert.equal(v.waiting, 1);
  assert.deepEqual([v.projects[0].sessions[0].note, v.projects[0].sessions[0].host], ["Waiting in Claude App", "claude-app"]);
  w.t += 130_000;
  assert.equal(m.frame(IN).view.waiting, 1, "past a card's 130 s the in-app wait still holds");
  w.t += 470_000;
  assert.equal(m.frame(IN).view.waiting, 0, "and it ends at 10 min");
});

test("hooks.ts feeds Projects with the step-back's host, else the card-less Claude App word, once and in code", () => {
  const hooks = fs.readFileSync(new URL("../../src/island/hooks.ts", import.meta.url), "utf8");
  assert.equal(hooks.split("State.projects.hook(payload, stepBack?.host ?? cardlessClaudeAppHost(payload, State.pendingApproval?.requestId ?? null));").length - 1, 1);
  assert.match(hooks, /import \{[^}]*cardlessClaudeAppHost[^}]*\} from "\.\.\/core\/openagent\.ts";/);
});

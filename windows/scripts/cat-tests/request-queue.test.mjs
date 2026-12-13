import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import { TAURI_REQUEST_CONFIG, RequestQueue, pendingVerdict } from "../../src/core/requestqueue.ts";

// One test per case of the shared contract: tests/fixtures/requests/queue-cases.json (reference.py decides when they disagree).
const doc = JSON.parse(fs.readFileSync(new URL("../../../tests/fixtures/requests/queue-cases.json", import.meta.url), "utf8"));
const hooks = fs.readFileSync(new URL("../../src/island/hooks.ts", import.meta.url), "utf8");
const hookOrigin = fs.readFileSync(new URL("../../../NotchBuddy/Sources/App/HookOrigin.swift", import.meta.url), "utf8");

// The fixture's entries carry session and pill; the TypeScript entries carry sessionId and pillId.
const entryOf = (e) => ({ id: e.id, seq: e.seq, kind: e.kind, sessionId: e.session, pillId: e.pill, tool: e.tool, inputKey: e.inputKey, at: e.at });
const frontId = (q) => (q.front ? q.front.id : null);
const orderOf = (q) => q.entries.map((e) => e.id);

// Runs one step and returns every value its expect may name (the same keys reference.py returns).
function run(q, step) {
  if (step.op === "cardOnScreen") return { onScreen: RequestQueue.cardOnScreen(step.front, step.expanded, step.view) };
  if (step.op === "countsAsWait") return { counts: q.countsAsWait(step.kind), front: frontId(q), order: orderOf(q) };
  let out;
  if (step.op === "admit") {
    const r = q.admit(entryOf(step.entry));
    out = { admitted: r.admitted, effects: r.effects };
  } else if (step.op === "leave") {
    out = { effects: q.leave(step.ids, step.reason) };
  } else if (step.op === "event") {
    out = q.event(step.name, step.session, step.pill, step.tool, step.inputKey);
  } else if (step.op === "prune") {
    const r = q.prune(step.now);
    out = { removed: r.removed, effects: r.effects };
  } else {
    throw new Error(`unknown op ${step.op}`);
  }
  return { ...out, front: frontId(q), order: orderOf(q) };
}

for (const c of doc.cases) {
  test(`queue case: ${c.name}`, () => {
    const q = new RequestQueue(c.config);
    c.steps.forEach((step, i) => {
      const got = run(q, step);
      for (const [key, want] of Object.entries(step.expect)) {
        assert.deepEqual(got[key], want, `${c.name} step ${i} (${step.op}) ${key}`);
      }
    });
  });
}

test("the Windows and Linux lifetimes and cap are the fixture's", () => {
  assert.deepEqual(TAURI_REQUEST_CONFIG.lifetimeMs, doc.constants.lifetimeMs.tauri);
  assert.equal(TAURI_REQUEST_CONFIG.maxPerKind, doc.constants.maxPerKind);
  assert.equal(TAURI_REQUEST_CONFIG.lifetimeMs.approval, 110_000);
});

test("the approval lifetime is the one the Windows and Linux pending card uses", () => {
  // The queue's own deadline is the configured lifetime, not a number of its own.
  assert.match(hooks, /requestTimeouts\.set\(requestId, window\.setTimeout\(\(\) => settleRequest\(island, requestId, "timedOut"\), TAURI_REQUEST_CONFIG\.lifetimeMs\.approval\)\);/);
});

test("pendingVerdict is HookOrigin.pendingVerdict's body", () => {
  assert.match(hookOrigin, /if !sameSession \{ return \.passes \}/);
  assert.match(hookOrigin, /case "Stop", "StopFailure", "UserPromptSubmit", "SessionEnd", "Interrupt": return \.resolves/);
  assert.match(hookOrigin, /case "PostToolUse", "PostToolUseFailure": return sameTool && sameInput \? \.resolves : \.holds/);

  assert.equal(pendingVerdict("Stop", false, true, true), "passes");
  assert.equal(pendingVerdict("PostToolUse", false, true, true), "passes");
  for (const name of ["Stop", "StopFailure", "UserPromptSubmit", "SessionEnd", "Interrupt"]) {
    assert.equal(pendingVerdict(name, true, false, false), "resolves", name);
  }
  for (const name of ["PostToolUse", "PostToolUseFailure"]) {
    assert.equal(pendingVerdict(name, true, true, true), "resolves", name);
    assert.equal(pendingVerdict(name, true, false, true), "holds", name);
    assert.equal(pendingVerdict(name, true, true, false), "holds", name);
  }
  assert.equal(pendingVerdict("PreToolUse", true, true, true), "holds");
});

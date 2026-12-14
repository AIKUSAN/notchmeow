import test from "node:test";
import assert from "node:assert/strict";
import { registerHooks } from "node:module";
import { code } from "../projects-tests/util.mjs";

// B1 + F11 on the page: hooks.ts is the only writer of the request queue. The first half drives the real hooks.ts with a recorder island, a recording Bridge and
// hand-turned timers; the second half pins, by source (comments blanked), what a behaviour cannot reach: the listener, the click path and the views.

// The page imports some files without ".ts" (Vite resolves them); Node needs the name.
registerHooks({
  resolve(spec, context, next) {
    try { return next(spec, context); } catch (err) { if (!spec.startsWith(".")) throw err; return next(`${spec}.ts`, context); }
  },
});
const timers = new Map();
let timerId = 0;
globalThis.window = {
  setTimeout: (fn, ms) => { timers.set(++timerId, { fn, ms, at: clock }); return timerId; },
  clearTimeout: (id) => { timers.delete(id); },
};
// Stop's 5.2 s return to idle takes the global timers (stoptimers.ts): turned by hand here too, so no real timer outlives a test.
const { setTimeout: realSet, clearTimeout: realClear } = globalThis;
globalThis.setTimeout = (fn, ms, ...rest) => (ms === 5200 ? window.setTimeout(fn, ms) : realSet(fn, ms, ...rest));
globalThis.clearTimeout = (id) => (typeof id === "number" ? window.clearTimeout(id) : realClear(id));
let clock = 1_000_000;
Date.now = () => clock;

const { handBackQueued, handleHook, requestBookkeeping, settleRequest, takeHook } = await import("../../src/island/hooks.ts");
const { State } = await import("../../src/core/state.ts");
const { Bridge } = await import("../../src/core/bridge.ts");
const { Sound } = await import("../../src/core/sound.ts");
const { Hub } = await import("../../src/sidekick/hub.ts");
const { TAURI_REQUEST_CONFIG } = await import("../../src/core/requestqueue.ts");

const sent = [], fed = [], answered = [];
Bridge.approvalAck = async (id) => { sent.push(`ack ${id}`); };
Bridge.approvalDecline = async (id) => { sent.push(`decline ${id}`); };
Bridge.approvalDecision = async (id, d) => { sent.push(`decision ${id} ${d}`); };
Sound.play = () => {};
Hub.sk = { hook() {}, explain: () => null, approvalAnswered: (agent, session) => answered.push(`${agent} ${session}`) };

const island = {
  pinned: false,
  reveals: 0,
  noteActivity() {}, agentActivity() {}, emote() {}, reveal() { this.reveals += 1; },
  alert(view) { State.view = view; State.mode = "expanded"; this.pinned = State.isPinned; },
  setView(view) { State.view = view; State.mode = "expanded"; },
  holdOpen() { this.pinned = true; },
  dropPin() { this.pinned = false; },
};

const CLAUDE = "integration_claude";
const pill = () => State.tasks.find((t) => t.id === CLAUDE);
const card = () => State.pendingApproval?.requestId ?? null;
const queued = () => State.requests.entries.map((e) => e.id);
const armed = () => [...timers.values()].filter((t) => t.ms === TAURI_REQUEST_CONFIG.lifetimeMs.approval).length;
const hook = (payload) => handleHook(island, payload);
const ask = (id, session, project, extra = {}) =>
  hook({ hook_event_name: "PermissionRequest", request_id: id, session_id: session, cwd: `/w/${project}`, tool_name: "Bash", tool_input: { command: `echo ${id}` }, ...extra });

const realFeed = State.projects.hook.bind(State.projects);
State.projects.hook = (payload, waitIn) => { fed.push(payload.request_id ?? payload.hook_event_name); realFeed(payload, waitIn); };

function reset() {
  for (const id of [...(State.requests?.entries ?? [])].map((e) => e.id)) settleRequest(island, id, "handedOff");
  State.chatApprovals.removeAll();
  State.paused = false;
  State.pendingApproval = null;
  State.tasks = [];
  State.loadIntegrationTasks();
  State.focusId = CLAUDE;
  State.view = "overview";
  State.mode = "compact";
  State.isPinned = false;
  island.pinned = false;
  timers.clear();
  sent.length = fed.length = answered.length = 0;
  clock += 10_000_000;
}

test("a second request waits behind the first: acked at once, no decline, the card and its pill's name stay the first's", () => {
  reset();
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta");
  ask("r3", "s3", "gamma");
  assert.deepEqual(sent, ["ack r1", "ack r2", "ack r3"]);
  assert.deepEqual(queued(), ["r1", "r2", "r3"]);
  assert.equal(card(), "r1");
  assert.equal(pill().name, "alpha");
  assert.equal(pill().sessionCwd, "/w/alpha");
  assert.equal(pill().pillBadge, "approval");
  assert.equal(armed(), 3, "one timer per request, of the queue's configured lifetime");
});

test("an answer brings the next card: its own name, on screen and held, and the ledger hears of the click", () => {
  reset();
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta");
  settleRequest(island, "r1", "answered");
  assert.equal(card(), "r2");
  assert.equal(pill().name, "beta");
  assert.equal(State.view, "approval");
  assert.equal(pill().state, "approval");
  assert.deepEqual([State.isPinned, island.pinned], [true, true]);
  assert.deepEqual(answered, [`${CLAUDE} s1`]);
  assert.equal(armed(), 1, "the answered request's timer is gone");
});

test("a Claude app request's click is recorded under the Sidekick's own key for it", () => {
  reset();
  ask("r1", "s1", "alpha", { nm_agent: "claude-desktop" });
  settleRequest(island, "r1", "answered");
  assert.deepEqual(answered, ["agent_claude-desktop s1"]);
});

test("another session's events leave the shown card's name and folder alone", () => {
  reset();
  ask("r1", "s1", "alpha");
  for (const event of ["SessionStart", "UserPromptSubmit", "PreToolUse"]) hook({ hook_event_name: event, session_id: "s9", cwd: "/w/other", tool_name: "Bash" });
  assert.equal(pill().name, "alpha");
  assert.equal(pill().sessionCwd, "/w/alpha");
});

test("a queued arrival writes no state over the pill", () => {
  reset();
  ask("r1", "s1", "alpha");
  hook({ hook_event_name: "Stop", session_id: "s9", cwd: "/w/other" });
  assert.equal(pill().state, "finished");
  ask("r2", "s2", "beta");
  assert.equal(pill().state, "finished");
});

test("a card that comes to the front on a folded island opens it and holds it", () => {
  reset();
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta");
  State.mode = "compact"; State.isPinned = false; island.pinned = false;
  settleRequest(island, "r1", "answered");
  assert.deepEqual([State.mode, State.view, State.isPinned, island.pinned], ["expanded", "approval", true, true]);
});

test("the next card cancels a fold timer that was already running, so the island never folds over it", async () => {
  reset();
  // The real alert, setView and holdOpen on a real fold state machine; only the drawing is left out.
  const { Island } = await import("../../src/island/island.ts");
  const { IslandStateMachine } = await import("../../src/island/fsm.ts");
  const real = Object.assign(Object.create(Island.prototype), { fsm: new IslandStateMachine(), animateGeometry() {} });
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta");
  // Open and not pinned in the fold machine, the pointer gone: its fold timer runs.
  State.mode = "expanded";
  real.fsm.forceHome();
  real.fsm.mouseLeft();
  const fold = () => [...timers.values()].filter((t) => t.ms === real.fsm.homeToPetitDelay * 1000);
  assert.equal(fold().length, 1, "the fold timer is armed");
  settleRequest(real, "r1", "answered");
  assert.equal(card(), "r2");
  for (const t of fold()) t.fn();
  assert.deepEqual([real.fsm.state, State.view], ["home", "approval"]);
});

test("a queued request's own timer removes it and decides nothing", () => {
  reset();
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta", { agent_id: "kit" });
  const over = [];
  State.subagentApprovalOver = (c) => over.push(c?.agentId);
  const second = [...timers.values()].filter((t) => t.ms === TAURI_REQUEST_CONFIG.lifetimeMs.approval)[1];
  sent.length = 0;
  second.fn();
  delete State.subagentApprovalOver;
  assert.deepEqual(queued(), ["r1"]);
  assert.equal(card(), "r1");
  assert.deepEqual(over, ["kit"], "its kitten stops waiting");
  assert.deepEqual(sent, []);
  assert.deepEqual(answered, []);
  assert.deepEqual([...State.approvalCards.keys()], ["r1"]);
});

test("the last card leaving gives the pill back, releases the pin and leaves the approval view", () => {
  reset();
  ask("r1", "s1", "alpha");
  settleRequest(island, "r1", "handedOff");
  assert.equal(card(), null);
  assert.equal(pill().state, "working");
  assert.equal(pill().pillBadge, null);
  assert.deepEqual([State.view, State.isPinned, island.pinned], ["overview", false, false]);
});

test("a chat card queued behind the user's card comes back and keeps the island held", () => {
  reset();
  State.claudeSessions.add("chat1");
  ask("r1", "s1", "alpha");
  ask("c1", "chat1", "alpha");
  settleRequest(island, "r1", "answered");
  assert.deepEqual([State.view, State.isPinned, island.pinned], ["prompt", true, true]);
  State.claudeSessions.delete("chat1");
});

test("SessionEnd declines only that session's requests, and the pill stays while another session waits", () => {
  reset();
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta");
  sent.length = 0;
  hook({ hook_event_name: "SessionEnd", session_id: "s1", cwd: "/w/alpha" });
  assert.deepEqual(sent, ["decline r1"]);
  assert.equal(card(), "r2");
  assert.equal(pill().name, "beta");
  assert.equal(pill().state, "approval");
  assert.equal(armed(), 1);
  hook({ hook_event_name: "SessionEnd", session_id: "s2", cwd: "/w/beta" });
  assert.deepEqual(sent, ["decline r1", "decline r2"]);
  assert.equal(card(), null);
  assert.equal(pill().state, "idle");
  assert.equal(pill().name, "Claude Code");
});

test("a full queue declines the newest and Projects never hears of it; an expired request makes room first", () => {
  reset();
  const ids = Array.from({ length: TAURI_REQUEST_CONFIG.maxPerKind }, (_, i) => `q${i}`);
  for (const id of ids) ask(id, `s-${id}`, "alpha");
  sent.length = fed.length = 0;
  ask("over", "s-over", "alpha");
  assert.deepEqual(sent, ["decline over"]);
  assert.deepEqual(fed, []);
  assert.equal(queued().length, ids.length);
  // The timers have not fired (a machine that slept): the next arrival drops what has expired before it counts.
  clock += TAURI_REQUEST_CONFIG.lifetimeMs.approval;
  sent.length = 0;
  ask("late", "s-late", "beta");
  assert.deepEqual(sent, ["ack late"]);
  assert.deepEqual(fed, ["late"]);
  assert.deepEqual(queued(), ["late"]);
  assert.equal(card(), "late");
  assert.equal(pill().name, "beta");
  assert.equal(armed(), 1, "the expired requests' timers are cleared");
  assert.deepEqual([...State.approvalCards.keys()], ["late"]);
});

test("the same request id twice is one entry and one timer", () => {
  reset();
  ask("r1", "s1", "alpha");
  ask("r1", "s1", "alpha");
  assert.deepEqual(queued(), ["r1"]);
  assert.equal(armed(), 1);
});

test("pause hands back every request waiting behind the shown card, so none of their cards can pop the paused island open", () => {
  reset();
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta", { agent_id: "kit" });
  ask("r3", "s3", "gamma");
  const over = [];
  State.subagentApprovalOver = (c) => over.push(c?.agentId);
  sent.length = 0;
  State.paused = true;
  State.mode = "hidden"; State.view = "overview";
  handBackQueued(island);
  delete State.subagentApprovalOver;
  assert.deepEqual(sent, ["decline r2", "decline r3"]);
  assert.deepEqual(queued(), ["r1"], "the shown card waits on as before");
  assert.deepEqual([...State.approvalCards.keys()], ["r1"]);
  assert.equal(armed(), 1, "their timers are cleared");
  assert.deepEqual(over, ["kit", undefined], "their kittens stop waiting");
  assert.deepEqual([card(), pill().name, pill().state, pill().pillBadge], ["r1", "alpha", "approval", "approval"]);
  assert.deepEqual([State.mode, State.view], ["hidden", "overview"], "pausing opens nothing");
  // Rust gives up on the shown card: there is no next one to show.
  settleRequest(island, "r1", "handedOff");
  assert.equal(card(), null);
  assert.notEqual(State.view, "approval");
  State.paused = false;
});

const stopFrom = (name, session) => hook({ hook_event_name: name, session_id: session, cwd: "/w/beta" });

test("another session's Stop or StopFailure leaves a waiting approval card on screen (the Mac blocks other alerts while a request waits)", () => {
  for (const name of ["Stop", "StopFailure"]) {
    reset();
    ask("r1", "s1", "alpha");
    assert.deepEqual([State.mode, State.view], ["expanded", "approval"], name);
    stopFrom(name, "s2");
    assert.deepEqual([State.mode, State.view, card()], ["expanded", "approval", "r1"], name);
  }
});

test("a folded island is not force-expanded by another session's Stop while a request waits, and a hidden one only reveals", () => {
  reset();
  ask("r1", "s1", "alpha");
  State.mode = "compact"; State.view = "approval"; island.reveals = 0;
  stopFrom("Stop", "s2");
  assert.deepEqual([State.mode, State.view, card(), island.reveals], ["compact", "approval", "r1", 0]);
  State.mode = "hidden"; island.reveals = 0;
  stopFrom("Stop", "s2");
  assert.deepEqual([State.mode, State.view, card(), island.reveals], ["hidden", "approval", "r1", 1]);
});

test("with no request waiting, another session's Stop opens the island on its finish, as before", () => {
  reset();
  State.mode = "expanded"; State.view = "overview";
  stopFrom("Stop", "s2");
  assert.deepEqual([State.mode, State.view], ["expanded", "finished"]);
  reset();
  State.mode = "compact"; State.view = "overview";
  stopFrom("Stop", "s2");
  assert.deepEqual([State.mode, State.view], ["expanded", "finished"]);
});

test("a queued request's deadline counts from its arrival: promoted at 100 s, it still expires at 110 s", () => {
  reset();
  const t0 = clock;
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta");
  clock = t0 + 100_000;
  settleRequest(island, "r1", "answered");
  assert.equal(card(), "r2");
  const due = [...timers.values()].filter((t) => t.ms === TAURI_REQUEST_CONFIG.lifetimeMs.approval);
  assert.deepEqual(due.map((t) => t.at + t.ms), [t0 + 110_000], "one timer, armed at arrival");
  due[0].fn();
  assert.deepEqual(queued(), [], "and it is the one that expires the request");
});

test("the past-the-cap rule, row by row: a request is handed back only on a full queue and only when no other row holds", () => {
  const full = () => {
    for (let i = 0; i < TAURI_REQUEST_CONFIG.maxPerKind; i++) ask(`q${i}`, `s-q${i}`, "alpha");
    sent.length = fed.length = 0;
  };
  const request = { hook_event_name: "PermissionRequest", request_id: "x", session_id: "s-x", cwd: "/w/beta", tool_name: "Bash", tool_input: { command: "echo x" } };
  const stepMark = { sessionId: "s-x", pillId: CLAUDE, host: "VS Code", kind: "permission", words: "VS Code", at: clock };
  const rows = [
    { row: "a Claude Code request on a full queue is handed back", full: true, payload: request, expect: [] },
    { row: "a Claude Code request on a queue with room is a wait", full: false, payload: request, expect: ["x"] },
    { row: "a Claude app request on a full queue is handed back", full: true, payload: { ...request, nm_agent: "claude-desktop" }, expect: [] },
    { row: "a tagged agent's request on a full queue still counts as a wait", full: true, payload: { ...request, nm_agent: "gemini" }, expect: ["x"] },
    { row: "AskUserQuestion on a full queue still counts as a wait", full: true, payload: { ...request, tool_name: "AskUserQuestion" }, expect: ["x"] },
    { row: "a request the app stepped back still counts as a wait", full: true, payload: request, stepBack: stepMark, expect: ["x"] },
    { row: "a Stop on a full queue is never handed back", full: true, payload: { hook_event_name: "Stop", session_id: "s-x", cwd: "/w/beta" }, expect: ["Stop"] },
  ];
  for (const r of rows) {
    reset();
    if (r.full) full();
    handleHook(island, r.payload, r.stepBack);
    assert.deepEqual(fed, r.expect, r.row);
  }
});

test("a request that leaves takes its timer and its project with it", () => {
  reset();
  const base = requestBookkeeping();
  ask("r1", "s1", "alpha");
  ask("r2", "s2", "beta");
  assert.deepEqual(requestBookkeeping(), { timers: base.timers + 2, projects: base.projects + 2 });
  settleRequest(island, "r1", "answered");
  assert.deepEqual(requestBookkeeping(), { timers: base.timers + 1, projects: base.projects + 1 });
  settleRequest(island, "r2", "timedOut");
  assert.deepEqual(requestBookkeeping(), base);
});

test("the order is the order of receipt, not of the foreground read's end", async () => {
  reset();
  takeHook(island, { hook_event_name: "PermissionRequest", request_id: "first", session_id: "s1", cwd: "/w/alpha", tool_name: "Bash" });
  ask("second", "s2", "beta");
  await new Promise((r) => setImmediate(r));
  assert.deepEqual(queued(), ["first", "second"]);
});

// ── Source pins ───────────────────────────────────────────────────────────────

const hooks = code("island/hooks.ts"), island_ts = code("island/island.ts"), views = code("views/views.ts"), main = code("main.ts");
const between = (text, from, to) => {
  const a = text.indexOf(from);
  assert.ok(a >= 0, `missing: ${from}`);
  const b = text.indexOf(to, a + from.length);
  assert.ok(b > a, `missing after ${from}: ${to}`);
  return text.slice(a, b);
};
const count = (text, part) => text.split(part).length - 1;
const permission = () => between(hooks, 'case "PermissionRequest": {', "    default:");

test("no single-card decline, and no single timeout", () => {
  assert.doesNotMatch(hooks, /State\.pendingApproval\.requestId !== requestId/);
  assert.doesNotMatch(hooks, /pendingTimeout/);
  assert.match(hooks, /const requestTimeouts = new Map<string, number>\(\);/);
});

test("receipt order is stamped before the await", () => {
  const take = between(hooks, "export function takeHook(", "export function handleHook(");
  assert.equal(count(take, "const seq = nextSeq();"), 1);
  assert.ok(take.indexOf("const seq = nextSeq();") < take.indexOf("void stepBackOrNone({"));
  assert.match(take, /handleHook\(island, payload, mark \?\? undefined, seq\);/);
});

test("every admitted request is acked at enqueue, shown or queued", () => {
  const body = permission();
  assert.equal(count(body, "void Bridge.approvalAck(requestId);"), 1);
  const ack = body.indexOf("void Bridge.approvalAck(requestId);");
  assert.ok(body.indexOf("State.requests.admit({") < ack && ack < body.indexOf('effect.do === "show"'));
});

test("a full queue declines the newest", () => {
  assert.match(permission(), /if \(!State\.requests\.admits\("approval"\)\) \{\s*if \(requestId\) void Bridge\.approvalDecline\(requestId\);\s*break;\s*\}/);
});

test("an expiry settles any queued request and answers nothing", () => {
  const body = between(hooks, 'void onEvent<string>("approval-expired"', "  });");
  assert.match(body, /expiredApprovals\.remember\(requestId\);\s*if \(State\.requests\.contains\(requestId\)\) settleRequest\(island, requestId, "handedOff"\);/);
  assert.doesNotMatch(body, /approvalDecision|approvalAck|approvalDecline/);
});

test("the mirror has one writer", () => {
  assert.equal(count(hooks, "State.pendingApproval ="), 1);
  assert.equal(count(between(hooks, "function syncRequests()", "\n}"), "State.pendingApproval ="), 1);
  assert.doesNotMatch(island_ts, /State\.pendingApproval =/);
});

test("a request handed back past the cap is no Projects wait, judged after the expired ones are gone", () => {
  assert.equal(count(hooks, "const handedBackPastCap ="), 1);
  assert.match(hooks, /const handedBackPastCap =[^;]*!State\.requests\.countsAsWait\("approval"\);/);
  const feed = "if (!handedBackPastCap) State.projects.hook(payload, stepBack?.host ?? cardlessClaudeAppHost(payload, null));";
  assert.equal(count(hooks, feed), 1);
  assert.ok(hooks.indexOf(feed) < hooks.indexOf("const name = payload.hook_event_name"));
  assert.ok(hooks.indexOf('if (payload.hook_event_name === "PermissionRequest") pruneRequests(island);') < hooks.indexOf("const handedBackPastCap ="));
});

test("the decide path settles, and releases no pin after settling: the settle does, and a chat card it brings back keeps its own", () => {
  const decide = between(island_ts, "decide: (d) => {", "toggleSound: () => {");
  assert.match(decide, /const req = State\.pendingApproval;/);
  assert.match(decide, /void Bridge\.approvalDecision\(req\.requestId, d\);\s*settleRequest\(this, req\.requestId, "answered"\);/);
  assert.doesNotMatch(decide, /fsm\.pinned|resurfaceChatApproval|setView/);
});

test("the approval card is named for the shown request's pill, never the focused one", () => {
  const view = between(views, "function buildApproval(", "function buildQuestion(");
  assert.match(view, /const head = agentWho\(State\.tasks\.find\(\(t\) => t\.id === State\.pendingApproval\?\.pillId\) \?\? null, "needs permission"\);/);
  assert.doesNotMatch(view, /focusTask/);
});

test("the guard hears when the card is off screen: another view, or the island folded", () => {
  const view = between(views, "function buildApproval(", "function buildQuestion(");
  assert.match(view, /leave\(\) \{\s*if \(guard\.shown\(null, performance\.now\(\)\)\) dropFocus\(\);\s*\},/);
  assert.match(view, /if \(guard\.blocks\(State\.pendingApproval\?\.requestId \?\? null, performance\.now\(\)\)\) return;\s*actions\.decide\(d\);/);
  assert.match(island_ts, /if \(on\) view\.sync\(\);\s*if \(!on \|\| !expanded\) view\.leave\?\.\(\);/);
});

test("the past-the-cap rule is the whole expression: the expired clause is no listener the tests can reach, so it is pinned here", () => {
  assert.match(hooks, /const handedBackPastCap = payload\.hook_event_name === "PermissionRequest" && !stepBack && \(isClaudeDesktopTag\(payload\.nm_agent\) \|\| validateAgent\(payload\.nm_agent\) === null\)\s*&& payload\.tool_name !== "AskUserQuestion" && !\(payload\.request_id && expiredApprovals\.has\(payload\.request_id\)\) && !State\.requests\.countsAsWait\("approval"\);/);
});

test("the surface guard mirrors the Mac: no other alert takes the island while a request waits", () => {
  const body = between(hooks, "const surface = (view", "\n  };");
  assert.match(body, /const requestWaits = !State\.requests\.isEmpty;/);
  assert.match(body, /if \(isAlert && !requestWaits\) island\.setView\(view\);/);
  assert.match(body, /else if \(isAlert && !requestWaits\) \{\s*island\.alert\(view\);\s*\} else if \(State\.mode === "hidden"\) \{\s*island\.reveal\(\);/);
});

test("pausing, and only pausing, hands the waiting requests back", () => {
  const setPaused = between(main, "const setPaused = (on: boolean) => {", "\n  };");
  assert.match(setPaused, /State\.paused = on;\s*void Bridge\.setPaused\(on\);\s*if \(on\) handBackQueued\(island\);/);
  assert.equal(count(main, "State.paused = "), 1, "the one place the island pauses");
});

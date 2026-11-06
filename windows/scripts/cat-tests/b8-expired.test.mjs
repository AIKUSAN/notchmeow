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
  assert.match(pipe, /\(\) = relay_gone\(pipe\) =>/);
  assert.match(pipe, /let decision = decide_or_hang_up\(&id, &mut pipe, &mut rx\)\.await;/);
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

test("the relay never half-closes before it reads its answer (relay_gone relies on it)", () => {
  assert.doesNotMatch(read("hook/src/main.rs"), /shutdown\(/);
});

// B8 fix round, item 2: an expiry that arrives before the card is built (takeHook awaits the foreground read, Rust gives up at 800 ms) is remembered.
test("the page keeps the ids of expired requests, and the listener remembers an expiry that matches no card", () => {
  assert.match(hooks, /import \{ ExpiredIds \} from "\.\.\/core\/expiredids\.ts";/);
  assert.match(hooks, /const expiredApprovals = new ExpiredIds\(\);/);
  const at = hooks.indexOf('void onEvent<string>("approval-expired"');
  const body = hooks.slice(at, hooks.indexOf("});", at));
  const remember = body.indexOf("expiredApprovals.remember(requestId);");
  assert.ok(remember > 0, "the listener remembers the id");
  assert.ok(remember < body.indexOf("if (State.pendingApproval?.requestId !== requestId) return;"), "it is remembered before the match can return");
});

test("the matching expiry still drops the card through dropPendingCard, after the match check", () => {
  const at = hooks.indexOf('void onEvent<string>("approval-expired"');
  const body = hooks.slice(at, hooks.indexOf("});", at));
  const match = body.indexOf("if (State.pendingApproval?.requestId !== requestId) return;");
  assert.ok(match > 0 && body.indexOf("dropPendingCard(island);") > match, "a match drops the card");
});

test("the PermissionRequest case skips the card of a remembered expired request, first, and never declines it", () => {
  const caseAt = hooks.indexOf('case "PermissionRequest": {');
  assert.ok(caseAt > 0, "the case exists");
  const check = hooks.indexOf("expiredApprovals.has(", caseAt);
  assert.ok(check > caseAt, "the case checks the memory");
  assert.ok(check < hooks.indexOf("if (stepBack) {", caseAt), "before the step-back branch");
  assert.ok(check < hooks.indexOf("State.pendingApproval = {", caseAt), "before the card is built");
  const guard = hooks.slice(check, hooks.indexOf("break;", check) + "break;".length);
  assert.match(guard, /expiredApprovals\.has\(payload\.request_id\)\)\s*break;/);
  assert.doesNotMatch(guard, /approvalDecline/, "Rust already finished the request; a decline would only log 'no pending request'");
});

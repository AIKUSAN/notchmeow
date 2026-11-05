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

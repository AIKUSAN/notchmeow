import test from "node:test";
import assert from "node:assert/strict";
import { ExpiredIds, EXPIRED_IDS_CAP } from "../../src/core/expiredids.ts";

// B8 fix round, item 2 (Windows F5 edge): the page remembers the approval request ids Rust already gave up on, so an `approval-expired`
// that arrives before the card is built still keeps that card off the island. Ids are `pid-counter` strings that never repeat, so a cap is enough.

test("the cap is 16", () => {
  assert.equal(EXPIRED_IDS_CAP, 16);
});

test("an id remembered is found, an unknown id is not", () => {
  const seen = new ExpiredIds();
  seen.remember("1234-1");
  assert.equal(seen.has("1234-1"), true);
  assert.equal(seen.has("1234-2"), false);
});

test("after 17 distinct ids the first is forgotten and the 16 newest remain", () => {
  const seen = new ExpiredIds();
  for (let i = 1; i <= 17; i++) seen.remember(`9-${i}`);
  assert.equal(seen.has("9-1"), false, "the oldest is forgotten");
  for (let i = 2; i <= 17; i++) assert.equal(seen.has(`9-${i}`), true, `9-${i} is kept`);
});

test("remembering the same id twice does not evict the others early", () => {
  const seen = new ExpiredIds();
  for (let i = 1; i <= 16; i++) seen.remember(`9-${i}`);
  seen.remember("9-16");
  seen.remember("9-16");
  for (let i = 1; i <= 16; i++) assert.equal(seen.has(`9-${i}`), true, `9-${i} is still kept`);
});

test("an empty or non-string id is ignored and never found", () => {
  const seen = new ExpiredIds();
  seen.remember("");
  seen.remember(undefined);
  seen.remember(null);
  seen.remember(42);
  assert.equal(seen.has(""), false);
  assert.equal(seen.has(undefined), false);
  assert.equal(seen.has(null), false);
  assert.equal(seen.has(42), false);
});

test("a bad id does not occupy a slot", () => {
  const seen = new ExpiredIds();
  for (let i = 1; i <= 16; i++) seen.remember(`9-${i}`);
  seen.remember("");
  seen.remember(undefined);
  for (let i = 1; i <= 16; i++) assert.equal(seen.has(`9-${i}`), true, `9-${i} is still kept`);
});

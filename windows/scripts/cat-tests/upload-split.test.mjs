import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import { UploadSeq, USC } from "../../src/upload/sequence.ts";

// The Ask half while the right half of the drop view shows (the Mac's UploadSequenceEngine split layout, the same numbers): the cat starts at x 80
// and is kept to x 270, and the drop text starts at x 120. The sequence reads the clock through now(), which the test drives.
const source = (rel) => fs.readFileSync(new URL(`../../src/${rel}`, import.meta.url), "utf8");
const macSource = fs.readFileSync(new URL("../../../NotchBuddy/Sources/App/UploadSequenceEngine.swift", import.meta.url), "utf8");

let clock = 0;
UploadSeq.now = () => clock;

function settle(split) {
  const base = 100;
  clock = base;
  UploadSeq.enterZone(600, 280);
  let peak = 0, last = 0;
  for (let k = 1; k <= 180; k++) {
    clock = base + k / 60;
    last = UploadSeq.frame(split).x;
    peak = Math.max(peak, last);
  }
  UploadSeq.deactivate();
  return { peak, last };
}

test("with the right half showing, the cat settles at the split clamp (x 270) and its body stays left of the centre line", () => {
  const { peak, last } = settle(true);
  assert.ok(Math.abs(last - USC.FOLLOW_MAX_SPLIT) < 0.5, `settled at ${last}`);
  assert.ok(peak + USC.D_BOX / 2 < 320, `peak ${peak}`);
});

test("without it the cat follows the pointer to 580 as before", () => {
  assert.ok(Math.abs(settle(false).last - USC.FOLLOW_MAX) < 0.5);
});

test("the cat starts at the split rest (x 80) with the drop text lit, and at the usual rest (x 140) without it", () => {
  clock = 100;
  UploadSeq.enterZone(600, 280);
  const start = UploadSeq.frame(true);
  assert.ok(Math.abs(start.x - USC.REST_X_SPLIT) < 0.5, `started at ${start.x}`);
  assert.equal(start.textAlpha, 1);
  UploadSeq.deactivate();
  clock = 100;
  UploadSeq.enterZone(600, 280);
  assert.ok(Math.abs(UploadSeq.frame(false).x - USC.REST_X) < 0.5);
  UploadSeq.deactivate();
});

test("the split numbers are the Mac's", () => {
  assert.equal(USC.REST_X_SPLIT, 80);
  assert.equal(USC.FOLLOW_MAX_SPLIT, 270);
  assert.equal(USC.TEXT_X_SPLIT, 120);
  assert.match(macSource, /REST_X_SPLIT: Double = 80\b/);
  assert.match(macSource, /FOLLOW_MAX_SPLIT: Double = 270\b/);
  assert.match(macSource, /TEXT_X_SPLIT: Double = 120\b/);
});

test("the canvas draws its text from the split x, and the island passes the layer's own condition each frame", () => {
  assert.match(source("upload/canvas.ts"), /const textX = f\.split \? USC\.TEXT_X_SPLIT : USC\.TEXT_X;/);
  assert.match(source("island/island.ts"), /this\.uploadCanvas\.draw\(UploadSeq\.frame\(State\.fileDragOver\), nowMs \/ 1000\);/);
});

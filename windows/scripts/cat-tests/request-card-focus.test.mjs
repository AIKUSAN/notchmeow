import test from "node:test";
import assert from "node:assert/strict";
import { registerHooks } from "node:module";

// B1 fix round 1: the two approval buttons are built once, so the next card takes their place under them. A button that still has the keyboard focus would answer it on
// Enter or Space with no click. This drives the real approval view over a few lines of DOM: focus, blur, and a key press as the browser's click on the focused button.

registerHooks({
  resolve(spec, context, next) {
    try { return next(spec, context); } catch (err) { if (!spec.startsWith(".")) throw err; return next(`${spec}.ts`, context); }
  },
});

class Node {
  constructor(tag) { this.tag = tag; this.children = []; this.attrs = {}; this.listeners = {}; this.style = { setProperty() {} }; this.className = ""; this.textContent = ""; }
  get firstChild() { return this.children[0] ?? null; }
  append(...nodes) { this.children.push(...nodes); }
  removeChild(node) { this.children.splice(this.children.indexOf(node), 1); }
  setAttribute(k, v) { this.attrs[k] = v; }
  addEventListener(type, fn) { this.listeners[type] = fn; }
  focus() { document.activeElement = this; }
  blur() { if (document.activeElement === this) document.activeElement = null; }
  click() { this.listeners.click?.(); }
  all(tag) { return this.children.flatMap((c) => [...(c.tag === tag ? [c] : []), ...c.all(tag)]); }
}
globalThis.document = { activeElement: null, createElement: (t) => new Node(t), createElementNS: (_, t) => new Node(t), createTextNode: (t) => new Node(t) };
globalThis.window = { setTimeout: () => 1, clearTimeout: () => {} };
let now = 1000;
performance.now = () => now;

const { buildApproval } = await import("../../src/views/views.ts");
const { State } = await import("../../src/core/state.ts");

/** Enter or Space: the browser clicks the button that has the focus. */
const press = () => document.activeElement?.click();

test("a focused Allow or Deny never answers a card the focus was not put on; Tab and Enter on the card on screen still do", () => {
  const decided = [];
  const view = buildApproval({ decide: (d) => decided.push(`${d} ${State.pendingApproval.requestId}`) });
  const show = (requestId) => {
    State.pendingApproval = { requestId, sessionId: "s", pillId: "integration_claude", tool: "Bash", command: "ls" };
    view.sync();
  };
  show("r1");
  const [deny, allow] = view.el.all("button");
  for (const b of [deny, allow]) {
    assert.equal("tabindex" in b.attrs || "disabled" in b.attrs, false, "both stay in the tab order");
  }

  allow.focus(); now += 700; press();
  assert.deepEqual(decided, ["allow r1"]);

  // The next card takes its place under the focused button.
  show("r2");
  now += 700; press(); press();
  assert.deepEqual(decided, ["allow r1"], "Enter or Space, held or not, answers nothing");
  assert.equal(document.activeElement, null, "a new card drops the focus");

  // Tab to a button on the card being looked at: it works, and a redraw of the same card keeps the focus.
  allow.focus(); view.sync();
  assert.equal(document.activeElement, allow);
  press();
  assert.deepEqual(decided, ["allow r1", "allow r2"]);

  // Deny holds focus no better than Allow.
  deny.focus(); show("r3");
  assert.equal(document.activeElement, null);

  // Still inside the 600 ms, nothing answers, a Tab to the button included.
  allow.focus(); press(); now += 599; press();
  assert.equal(decided.length, 2);
  now += 1; press();
  assert.equal(decided.at(-1), "allow r3");

  // The card leaves the screen (another view, the island folded).
  view.leave();
  assert.equal(document.activeElement, null, "a card off screen drops the focus");
  // A Tab can still reach a button of a view that is only transparent: the guard is shut there, and the card coming back drops the focus.
  allow.focus(); now += 5000; press();
  assert.equal(decided.length, 3);
  view.sync();
  assert.equal(document.activeElement, null, "a card coming back drops the focus");
});

test("a press that started on one card's button never answers the next card, and blocks no more than that one click", () => {
  const decided = [];
  const view = buildApproval({ decide: (d) => decided.push(`${d} ${State.pendingApproval.requestId}`) });
  const show = (requestId) => {
    State.pendingApproval = { requestId, sessionId: "s", pillId: "integration_claude", tool: "Bash", command: "ls" };
    view.sync();
    now += 700;
  };
  const down = (b) => b.listeners.pointerdown?.();
  show("a1");
  const [deny, allow] = view.el.all("button");

  // Held on card a1 until card b1 is in front and armed, then released.
  down(allow); show("b1"); allow.click();
  assert.deepEqual(decided, [], "Allow");
  down(deny); show("b2"); deny.click();
  assert.deepEqual(decided, [], "Deny");

  // A fresh press and release on the card being looked at works.
  down(allow); allow.click();
  assert.deepEqual(decided, ["allow b2"]);

  // Enter or Space has no pointerdown.
  show("c1"); allow.focus(); press();
  assert.deepEqual(decided, ["allow b2", "allow c1"]);

  // Dragged away (no click): the next click after a card change is dropped, the one after it answers.
  down(allow); show("d1"); allow.click(); allow.click();
  assert.deepEqual(decided, ["allow b2", "allow c1", "allow d1"]);

  // The press means the card drawn when it began, even if the queue's front had already moved and the card was not redrawn yet.
  State.pendingApproval = { requestId: "e1", sessionId: "s", pillId: "integration_claude", tool: "Bash", command: "rm" };
  down(allow); view.sync(); now += 700; allow.click();
  assert.equal(decided.length, 3);
});

test("a press that lands inside the 600 ms answers nothing, even released after them", () => {
  const decided = [];
  const view = buildApproval({ decide: (d) => decided.push(`${d} ${State.pendingApproval.requestId}`) });
  State.pendingApproval = { requestId: "f1", sessionId: "s", pillId: "integration_claude", tool: "Bash", command: "ls" };
  view.sync();
  const [deny, allow] = view.el.all("button");
  for (const b of [allow, deny]) {
    State.pendingApproval.requestId += "x"; view.sync();
    now += 599; b.listeners.pointerdown(); now += 200; b.click();
    assert.deepEqual(decided, []);
  }
  now += 700; allow.listeners.pointerdown(); allow.click();
  assert.deepEqual(decided, ["allow f1xx"], "a press on the armed card answers");
});

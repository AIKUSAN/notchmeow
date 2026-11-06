import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import { finishedLabel } from "../../src/core/steps.ts";

// U3 (upstream fixes, round 3) on Windows and Linux: the finished card's words, and pins that hold the Rust and TypeScript twins to the Mac's.
const read = (rel) => fs.readFileSync(new URL(`../../${rel}`, import.meta.url), "utf8");
const repo = (rel) => fs.readFileSync(new URL(`../../../${rel}`, import.meta.url), "utf8");

test("the finished card names the agent once: the Mac's cases (SessionStepTextTests)", () => {
  assert.equal(finishedLabel("Claude Code", "my-app"), "Claude Code finished");
  assert.equal(finishedLabel("Claude Code", "Claude Code"), "finished");
  assert.equal(finishedLabel("Cursor", "my-app"), "Cursor finished");
  assert.equal(finishedLabel("Gemini CLI", "Gemini CLI"), "finished");
  assert.equal(finishedLabel("Deepseek", "deepseek"), "finished");
  assert.equal(finishedLabel(null, "deepseek"), "finished");
  assert.equal(finishedLabel("", "my-app"), "finished");
  assert.equal(finishedLabel("Claude Code", null), "Claude Code finished");
  assert.equal(finishedLabel("Gemini CLI", "gemini"), "Gemini CLI finished");
});

test("the finished card asks the rule on both apps, and the Mac's rule says the same words", () => {
  const views = read("src/views/views.ts");
  assert.ok(!views.includes('"Claude Code finished"'), "no hard-coded label in views.ts");
  assert.ok(views.includes("who.append(agentWho(t, finishedLabel(agent, t?.name ?? null)));"));
  const swift = repo("NotchBuddy/Sources/App/SessionStepText.swift");
  assert.ok(swift.includes('return "\\(agent) finished"'));
  assert.ok(swift.includes('agent.lowercased() != pillName?.lowercased() else { return "finished" }'));
});

test("Windows GitHub: a failed page returns without a total, and the loop asks the pure step", () => {
  const rust = read("src-tauri/src/integrations.rs");
  assert.ok(rust.includes("match github_page_step(stars, list.as_deref()) {"));
  assert.ok(rust.includes("GithubPageStep::Failed => return,"));
});

test("GitHub's page size and cap are the Mac's on Windows and Linux (ServiceTotals)", () => {
  const swift = repo("NotchBuddy/Sources/App/ServiceTotals.swift");
  const rust = read("src-tauri/src/integrations.rs");
  assert.match(swift, /static let githubPageSize = 100\b/);
  assert.match(swift, /static let githubMaxPages = 50\b/);
  assert.match(rust, /const GITHUB_PAGE_SIZE: usize = 100;/);
  assert.match(rust, /const GITHUB_MAX_PAGES: i64 = 50;/);
});

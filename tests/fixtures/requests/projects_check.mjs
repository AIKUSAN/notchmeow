// Pins "Projects counts sessions, from arrival" (docs/REQUESTS-CONTRACT.md): a queued request needs no change in Projects.
// Three permission requests arrive at t = 0 (two in s1, one in s2); the waiting count is the number of sessions
// with a live ask, and each ask lives 120 s (approval) from its arrival, not from the moment it reaches the front.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const P = createRequire(import.meta.url)('../../../shared/projects-core.js');
const feed = (registry, at, payload) => P.registryApply(registry, P.projectEventFrom(payload, at));
const permission = (session, tool) => ({ hook_event_name: 'PermissionRequest', session_id: session, cwd: '/w/p', tool_name: tool });

let registry = P.emptyRegistry('/Users/sam');
registry = feed(registry, 0, permission('s1', 'Bash'));
registry = feed(registry, 0, permission('s1', 'Write'));
registry = feed(registry, 0, permission('s2', 'Bash'));

assert.equal(P.projectsView(registry, 119999, {}).waiting, 2, 'two sessions wait at 119999 ms');
assert.equal(P.projectsView(registry, 120000, {}).waiting, 0, 'both asks lapse at 120000 ms');
console.log('ok projects counts sessions from arrival (2 at 119999 ms, 0 at 120000 ms)');

#!/usr/bin/env python3
"""The request queue rules (B1 + F11), the reference the Mac and Windows/Linux ports replay (standard library only).

Run it to replay queue-cases.json: it prints `ok <name>` per case and exits 1 on the first mismatch, naming the case, the step and both values.
If an app and a case disagree, this file decides. The rule is written out in docs/REQUESTS-CONTRACT.md.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

# HookOrigin.pendingVerdict (NotchBuddy/Sources/App/HookOrigin.swift, lines 144-151), transcribed.
RESOLVING_EVENTS = ("Stop", "StopFailure", "UserPromptSubmit", "SessionEnd", "Interrupt")
TOOL_EVENTS = ("PostToolUse", "PostToolUseFailure")


def pending_verdict(event, same_session, same_tool, same_input):
    if not same_session:
        return "passes"
    if event in TOOL_EVENTS:
        return "resolves" if same_tool and same_input else "holds"
    if event in RESOLVING_EVENTS:
        return "resolves"
    return "holds"


class RequestQueue:
    def __init__(self, config):
        self.max_per_kind = config["maxPerKind"]
        self.lifetime = dict(config["lifetimeMs"])
        self.questions_first = config["questionsFirst"]
        self.entries = []  # kept sorted by (seq, id)

    # ── queries ────────────────────────────────────────────────────────────
    def front(self):
        if not self.entries:
            return None
        if self.questions_first:
            for e in self.entries:
                if e["kind"] == "question":
                    return e["id"]
        return self.entries[0]["id"]

    def order(self):
        return [e["id"] for e in self.entries]

    def waiting(self, pill, kind=None):
        return any(e["pill"] == pill and (kind is None or e["kind"] == kind) for e in self.entries)

    def admits(self, kind):
        return sum(1 for e in self.entries if e["kind"] == kind) < self.max_per_kind

    def counts_as_wait(self, kind):
        return self.admits(kind)

    @staticmethod
    def card_on_screen(front, expanded, view):
        return bool(expanded) and front is not None and view == front

    # ── changes ────────────────────────────────────────────────────────────
    def admit(self, entry):
        if not self.admits(entry["kind"]):
            return {"admitted": False, "effects": [{"do": "handBack", "id": entry["id"]}]}
        before = self.front()
        self.entries.append(dict(entry))
        self.entries.sort(key=lambda e: (e["seq"], e["id"]))
        after = self.front()
        if after != before:
            effects = [{"do": "show", "id": after}]
        else:
            effects = [{"do": "badge", "pill": entry["pill"]}]
        return {"admitted": True, "effects": effects}

    def leave(self, ids, reason):
        _, effects = self._remove(ids, reason)
        return {"effects": effects}

    def event(self, name, session, pill, tool, input_key):
        resolving = []
        for e in self.entries:
            if e["pill"] == pill and e["session"] == session:
                verdict = pending_verdict(
                    name, True, e["tool"] == tool, e["kind"] == "question" or e["inputKey"] == input_key)
                if verdict == "resolves":
                    resolving.append(e["id"])
        removed, effects = self._remove(resolving, "handedOff")
        hold = not removed and any(
            e["kind"] == "approval" and e["pill"] == pill and e["session"] == session for e in self.entries)
        return {
            "resolved": [e["id"] for e in removed],
            "hold": hold,
            "pillHeld": self.waiting(pill),
            "effects": effects,
        }

    def prune(self, now):
        expired = [e["id"] for e in self.entries if now - e["at"] >= self.lifetime[e["kind"]]]
        removed, effects = self._remove(expired, "timedOut")
        return {"removed": [e["id"] for e in removed], "effects": effects}

    def _remove(self, ids, reason):
        old = self.front()
        wanted = set(ids)
        removed = [e for e in self.entries if e["id"] in wanted]
        if not removed:
            return removed, []
        gone = {e["id"] for e in removed}
        self.entries = [e for e in self.entries if e["id"] not in gone]
        effects = []
        released = set()
        for e in removed:
            p = e["pill"]
            if p not in released and not self.waiting(p):
                released.add(p)
                effects.append({"do": "releasePill", "pill": p})
        if (reason == "answered" and len(removed) == 1 and removed[0]["kind"] == "approval"
                and not any(e["kind"] == "approval" and e["session"] == removed[0]["session"] for e in self.entries)):
            effects.append({"do": "ledgerAnswered", "session": removed[0]["session"]})
        if old is not None and old in gone:
            old_entry = next(e for e in removed if e["id"] == old)
            new_front = self.front()
            if new_front is not None:
                effects.append({"do": "show", "id": new_front})
            elif old_entry["kind"] == "question" or reason == "answered":
                effects.append({"do": "overview"})
            elif reason == "handedOff":
                effects.append({"do": "noteHandled", "pill": old_entry["pill"]})
            else:
                effects.append({"do": "noteStillWaiting", "pill": old_entry["pill"]})
        return removed, effects


def run_step(q, step):
    """Applies one step to the queue and returns every value its expect may name."""
    op = step["op"]
    if op == "cardOnScreen":
        return {"onScreen": RequestQueue.card_on_screen(step["front"], step["expanded"], step["view"])}
    if op == "admit":
        out = q.admit(step["entry"])
    elif op == "leave":
        out = q.leave(step["ids"], step["reason"])
    elif op == "event":
        out = q.event(step["name"], step["session"], step["pill"], step["tool"], step["inputKey"])
    elif op == "prune":
        out = q.prune(step["now"])
    elif op == "countsAsWait":
        return {"counts": q.counts_as_wait(step["kind"]), "front": q.front(), "order": q.order()}
    else:
        raise ValueError(f"unknown op {op!r}")
    out["front"] = q.front()
    out["order"] = q.order()
    return out


def main():
    with open(os.path.join(HERE, "queue-cases.json"), encoding="utf-8") as f:
        doc = json.load(f)
    if doc.get("version") != 1:
        print(f"FAIL: queue-cases.json version is {doc.get('version')!r}, want 1")
        return 1
    for case in doc["cases"]:
        q = RequestQueue(case["config"])
        for i, step in enumerate(case["steps"]):
            got = run_step(q, step)
            for key, want in step["expect"].items():
                have = got.get(key, "<missing>")
                if have != want:
                    print(f"FAIL {case['name']} step {i} ({step['op']}) {key}: "
                          f"got {json.dumps(have, sort_keys=True)}, want {json.dumps(want, sort_keys=True)}")
                    return 1
        print(f"ok {case['name']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

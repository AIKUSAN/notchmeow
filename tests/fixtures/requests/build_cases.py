#!/usr/bin/env python3
"""Writes queue-cases.json (standard library only).

Each step carries its expectations written out here by hand (`hand`). The builder runs reference.py on the
steps and asserts every hand expectation; the JSON gets the reference's answers for the hand keys, plus `front`
and `order` on every queue step. So a reference bug fails the build here, and a case edited by hand fails reference.py.
    python3 tests/fixtures/requests/build_cases.py          # rewrite queue-cases.json
    python3 tests/fixtures/requests/build_cases.py --check  # exit 1 if the file drifted from this script
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from reference import RequestQueue, run_step  # noqa: E402

PILL = "integration_claude"
OTHER = "agent_codex"
CONSTANTS = {
    "maxPerKind": 16,
    "lifetimeMs": {"mac": {"approval": 115000, "question": 120000},
                   "tauri": {"approval": 110000, "question": 120000}},
}
MAC = {"maxPerKind": 16, "lifetimeMs": {"approval": 115000, "question": 120000}, "questionsFirst": True}
TAURI = {"maxPerKind": 16, "lifetimeMs": {"approval": 110000, "question": 120000}, "questionsFirst": True}


# ── entries ──────────────────────────────────────────────────────────────────
def A(i, seq, session, at=0, key=None, pill=PILL, tool="Bash"):
    return {"id": i, "seq": seq, "kind": "approval", "session": session, "pill": pill, "tool": tool,
            "inputKey": key if key is not None else "k" + i, "at": at}


def Q(i, seq, session, at=0, pill=PILL):
    return {"id": i, "seq": seq, "kind": "question", "session": session, "pill": pill,
            "tool": "AskUserQuestion", "inputKey": "", "at": at}


# ── steps: the op's parameters plus its hand-written expectations ────────────
def admit(entry, **hand):
    return {"op": "admit", "entry": entry, "hand": hand}


def leave(ids, reason, **hand):
    return {"op": "leave", "ids": ids, "reason": reason, "hand": hand}


def event(name, session, tool, key, pill=PILL, **hand):
    return {"op": "event", "name": name, "session": session, "pill": pill, "tool": tool, "inputKey": key,
            "hand": hand}


def prune(now, **hand):
    return {"op": "prune", "now": now, "hand": hand}


def card(front, expanded, view, **hand):
    return {"op": "cardOnScreen", "front": front, "expanded": expanded, "view": view, "hand": hand}


def wait(kind, **hand):
    return {"op": "countsAsWait", "kind": kind, "hand": hand}


# ── effects ──────────────────────────────────────────────────────────────────
def show(i):
    return {"do": "show", "id": i}


def badge(pill):
    return {"do": "badge", "pill": pill}


def hand_back(i):
    return {"do": "handBack", "id": i}


def release(pill=PILL):
    return {"do": "releasePill", "pill": pill}


def ledger(session):
    return {"do": "ledgerAnswered", "session": session}


OVERVIEW = {"do": "overview"}


def handled(pill=PILL):
    return {"do": "noteHandled", "pill": pill}


def still_waiting(pill=PILL):
    return {"do": "noteStillWaiting", "pill": pill}


def approvals(n):
    return [A("a%d" % i, i, "s1") for i in range(1, n + 1)]


def cases():
    out = []

    def case(name, config, *steps):
        out.append((name, config, list(steps)))

    case("fifo-two-approvals", MAC,
         admit(A("a1", 1, "s1"), admitted=True, front="a1", order=["a1"], effects=[show("a1")]),
         admit(A("a2", 2, "s2"), admitted=True, front="a1", order=["a1", "a2"], effects=[badge(PILL)]),
         leave(["a1"], "answered", front="a2", order=["a2"], effects=[ledger("s1"), show("a2")]))

    case("answer-last-goes-overview", MAC,
         admit(A("a1", 1, "s1"), admitted=True, front="a1", effects=[show("a1")]),
         leave(["a1"], "answered", front=None, order=[], effects=[release(), ledger("s1"), OVERVIEW]))

    case("same-session-pair-answer-first", MAC,
         admit(A("a1", 1, "s1", key="k1"), front="a1", effects=[show("a1")]),
         admit(A("a2", 2, "s1", key="k2"), front="a1", effects=[badge(PILL)]),
         leave(["a1"], "answered", front="a2", order=["a2"], effects=[show("a2")]),
         leave(["a2"], "answered", front=None, order=[], effects=[release(), ledger("s1"), OVERVIEW]))

    case("question-pushes-approval-aside", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         admit(Q("q1", 2, "s2", at=1000), admitted=True, front="q1", order=["a1", "q1"], effects=[show("q1")]))

    case("approval-returns-after-question", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         admit(Q("q1", 2, "s2", at=1000), front="q1", effects=[show("q1")]),
         leave(["q1"], "answered", front="a1", order=["a1"], effects=[show("a1")]))

    case("question-stays-put", MAC,
         admit(Q("q1", 1, "s1"), front="q1", effects=[show("q1")]),
         admit(A("a2", 2, "s2"), front="q1", order=["q1", "a2"], effects=[badge(PILL)]),
         admit(Q("q2", 3, "s3"), front="q1", order=["q1", "a2", "q2"], effects=[badge(PILL)]))

    case("strict-order-without-questionsFirst", dict(MAC, questionsFirst=False),
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         admit(Q("q1", 2, "s2"), front="a1", order=["a1", "q1"], effects=[badge(PILL)]))

    case("late-receipt-sorts-first", MAC,
         admit(A("a2", 2, "s2"), front="a2", order=["a2"], effects=[show("a2")]),
         admit(A("a1", 1, "s1"), front="a1", order=["a1", "a2"], effects=[show("a1")]))

    case("queued-hangup-is-silent", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         admit(A("a2", 2, "s2"), front="a1", effects=[badge(PILL)]),
         leave(["a2"], "handedOff", front="a1", order=["a1"], effects=[]))

    case("front-hangup-shows-next", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         admit(A("a2", 2, "s2"), front="a1", effects=[badge(PILL)]),
         leave(["a1"], "handedOff", front="a2", order=["a2"], effects=[show("a2")]))

    case("front-hangup-last-notes-handled", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         leave(["a1"], "handedOff", front=None, order=[], effects=[release(), handled()]))

    case("front-timeout-last-notes-waiting", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         prune(115000, removed=["a1"], front=None, order=[], effects=[release(), still_waiting()]))

    case("queued-expiry-is-silent", MAC,
         admit(Q("q1", 1, "s2", at=50000), front="q1", effects=[show("q1")]),
         admit(A("a1", 2, "s1", at=0), front="q1", order=["q1", "a1"], effects=[badge(PILL)]),
         prune(115000, removed=["a1"], front="q1", order=["q1"], effects=[]))

    case("front-expiry-shows-next", MAC,
         admit(A("a1", 1, "s1", at=0), front="a1", effects=[show("a1")]),
         admit(A("a2", 2, "s2", at=50000), front="a1", effects=[badge(PILL)]),
         prune(115000, removed=["a1"], front="a2", order=["a2"], effects=[show("a2")]))

    case("prune-boundary", MAC,
         admit(A("a1", 1, "s1", at=0), front="a1", effects=[show("a1")]),
         prune(114999, removed=[], front="a1", order=["a1"], effects=[]),
         prune(115000, removed=["a1"], front=None, order=[], effects=[release(), still_waiting()]))

    case("question-leaves-to-overview", MAC,
         admit(Q("q1", 1, "s1"), front="q1", effects=[show("q1")]),
         leave(["q1"], "answered", front=None, order=[], effects=[release(), OVERVIEW]),
         admit(Q("q1", 2, "s1"), front="q1", effects=[show("q1")]),
         leave(["q1"], "handedOff", front=None, order=[], effects=[release(), OVERVIEW]),
         admit(Q("q1", 3, "s1", at=0), front="q1", effects=[show("q1")]),
         prune(120000, removed=["q1"], front=None, order=[], effects=[release(), OVERVIEW]))

    steps = []
    for entry in approvals(16):
        first = entry["seq"] == 1
        steps.append(admit(entry, admitted=True, front="a1", order=[e["id"] for e in approvals(entry["seq"])],
                           effects=[show("a1")] if first else [badge(PILL)]))
    case("cap-hands-back-newest", MAC, *steps,
         admit(A("a17", 17, "s1"), admitted=False, front="a1", order=["a%d" % i for i in range(1, 17)],
               effects=[hand_back("a17")]),
         admit(Q("q1", 18, "s2"), admitted=True, front="q1", order=["a%d" % i for i in range(1, 17)] + ["q1"],
               effects=[show("q1")]))

    steps = [admit(e, admitted=True) for e in approvals(16)]
    everyone = ["a%d" % i for i in range(1, 17)]
    case("cap-hand-back-is-no-projects-wait", MAC, *steps,
         wait("approval", counts=False, front="a1", order=everyone),
         wait("question", counts=True, front="a1", order=everyone),
         leave(["a1"], "answered", front="a2", order=everyone[1:]),
         wait("approval", counts=True, front="a2", order=everyone[1:]))

    case("empty-queue-counts", MAC,
         wait("approval", counts=True, front=None, order=[]),
         wait("question", counts=True, front=None, order=[]))

    case("event-resolves-matching-only", MAC,
         admit(A("a1", 1, "s1", key="k1"), front="a1", effects=[show("a1")]),
         admit(A("a2", 2, "s1", key="k2"), front="a1", effects=[badge(PILL)]),
         event("PostToolUse", "s1", "Bash", "k2", resolved=["a2"], hold=False, pillHeld=True,
               front="a1", order=["a1"], effects=[]))

    case("event-holds-same-session", MAC,
         admit(A("a1", 1, "s1", key="k1"), front="a1", effects=[show("a1")]),
         event("PreToolUse", "s1", "Bash", "k1", resolved=[], hold=True, pillHeld=True,
               front="a1", order=["a1"], effects=[]))

    case("event-other-session-passes", MAC,
         admit(A("a1", 1, "s1", key="k1"), front="a1", effects=[show("a1")]),
         event("PostToolUse", "s2", "Bash", "k1", resolved=[], hold=False, pillHeld=True,
               front="a1", order=["a1"], effects=[]))

    case("session-end-clears-session", MAC,
         admit(A("a1", 1, "s1", key="k1"), front="a1", effects=[show("a1")]),
         admit(A("a2", 2, "s1", key="k2"), front="a1", effects=[badge(PILL)]),
         admit(A("a3", 3, "s2", key="k3"), front="a1", effects=[badge(PILL)]),
         event("SessionEnd", "s1", "Bash", "", resolved=["a1", "a2"], hold=False, pillHeld=True,
               front="a3", order=["a3"], effects=[show("a3")]))

    case("stop-resolves-question", MAC,
         admit(Q("q1", 1, "s1"), front="q1", effects=[show("q1")]),
         event("Stop", "s1", "AskUserQuestion", "", resolved=["q1"], hold=False, pillHeld=False,
               front=None, order=[], effects=[release(), OVERVIEW]))

    case("event-other-pill-untouched", MAC,
         admit(A("a1", 1, "s1", key="k1"), front="a1", effects=[show("a1")]),
         event("Stop", "s1", "Bash", "k1", pill=OTHER, resolved=[], hold=False, pillHeld=False,
               front="a1", order=["a1"], effects=[]))

    case("card-on-screen", MAC,
         card("approval", True, "approval", onScreen=True),
         card("approval", True, "shelf", onScreen=False),
         card("question", False, "question", onScreen=False),
         card(None, True, "approval", onScreen=False))

    case("tauri-approval-expiry-110s", TAURI,
         admit(A("a1", 1, "s1", at=0), front="a1", effects=[show("a1")]),
         prune(109999, removed=[], front="a1", order=["a1"], effects=[]),
         prune(110000, removed=["a1"], front=None, order=[], effects=[release(), still_waiting()]))

    case("unknown-id-is-ignored", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         leave(["zz"], "answered", front="a1", order=["a1"], effects=[]))

    case("event-question-never-holds", MAC,
         admit(Q("q1", 1, "s1"), front="q1", effects=[show("q1")]),
         event("PreToolUse", "s1", "AskUserQuestion", "", resolved=[], hold=False, pillHeld=True,
               front="q1", order=["q1"], effects=[]))

    case("ties-by-id", MAC,
         admit(A("b", 5, "s1"), front="b", effects=[show("b")]),
         admit(A("a", 5, "s2"), front="a", order=["a", "b"], effects=[show("a")]))

    case("session-end-one-release-per-pill", MAC,
         admit(A("a1", 1, "s1"), front="a1", effects=[show("a1")]),
         admit(A("a2", 2, "s1"), front="a1", effects=[badge(PILL)]),
         event("SessionEnd", "s1", "Bash", "", resolved=["a1", "a2"], hold=False, pillHeld=False,
               front=None, order=[], effects=[release(), handled()]))

    return out


def build():
    for config in (MAC, TAURI):
        assert config["maxPerKind"] == CONSTANTS["maxPerKind"]
    assert MAC["lifetimeMs"] == CONSTANTS["lifetimeMs"]["mac"]
    assert TAURI["lifetimeMs"] == CONSTANTS["lifetimeMs"]["tauri"]
    built = []
    for name, config, steps in cases():
        q = RequestQueue(config)
        out_steps = []
        for i, step in enumerate(steps):
            params = {k: v for k, v in step.items() if k != "hand"}
            got = run_step(q, params)
            for key, want in step["hand"].items():
                if got.get(key, "<missing>") != want:
                    raise SystemExit(f"hand expectation failed in {name} step {i} ({params['op']}): "
                                     f"{key} is {got.get(key, '<missing>')!r}, hand-written {want!r}")
            keys = list(step["hand"].keys())
            if params["op"] != "cardOnScreen":
                keys += [k for k in ("front", "order") if k not in keys]
            out_steps.append(dict(params, expect={k: got[k] for k in keys}))
        built.append({"name": name, "config": config, "steps": out_steps})
    return {"version": 1, "constants": CONSTANTS, "cases": built}


def render(doc):
    return json.dumps(doc, indent=1, sort_keys=True) + "\n"


def main():
    text = render(build())
    path = os.path.join(HERE, "queue-cases.json")
    if "--check" in sys.argv:
        have = open(path, encoding="utf-8").read() if os.path.exists(path) else None
        if have != text:
            print("✗ queue-cases.json drifted from build_cases.py")
            return 1
        print("✓ queue-cases.json matches build_cases.py")
        return 0
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print(f"wrote queue-cases.json ({len(text)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

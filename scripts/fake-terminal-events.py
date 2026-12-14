#!/usr/bin/env python3
"""Sends the hook events of a Claude Code session in a terminal through NotchMeow's socket, the way the nm-hook relay does, so a running Debug build shows it.

  python3 scripts/fake-terminal-events.py                              Apple Terminal: a session, a prompt, one step, a stop
  python3 scripts/fake-terminal-events.py --term-program iTerm.app --bundle-id com.googlecode.iterm2
  python3 scripts/fake-terminal-events.py --approval                   also a permission request, held open until you answer the card in the island
  python3 scripts/fake-terminal-events.py --question                   also an AskUserQuestion with two answers, held open until you pick one
  python3 scripts/fake-terminal-events.py --parallel 3                 three permission requests from three sessions at once, each held open
  python3 scripts/fake-terminal-events.py --parallel 2 --question      two permission requests and the question, from three sessions, all held open together
  python3 scripts/fake-terminal-events.py --print                      print the payloads instead of sending them
  python3 scripts/fake-terminal-events.py --sock /path/nm.sock         another socket (the App Store build's is ~/Library/Containers/<id>/Data/nm.sock)

This is for the owner's check on a real build, and it never runs `claude`: the tests send it to a socket of their own (scripts/test-fake-terminal-events.sh) and never to the app.
Each event is one connection, newline-delimited JSON, as the relay sends it.
"""
import argparse, json, os, socket, sys, time
from concurrent.futures import ThreadPoolExecutor

DEFAULT_SOCK = os.path.expanduser("~/Library/Application Support/NotchMeow/nm.sock")
# the shape HookServer.swift's AskQuestion.parse reads from tool_input
QUESTION = {"questions": [{"question": "NM-FAKE: which colour?", "header": "Colour", "multiSelect": False,
                           "options": [{"label": "Red", "description": "warm"}, {"label": "Blue", "description": "cool"}]}]}


def session(term_program, bundle_id, session_id="fake-term-1"):
    return {"session_id": session_id, "cwd": "/tmp/notchmeow-fake-terminal", "term_program": term_program, "bundle_id": bundle_id}


def events(term_program, bundle_id, approval, question=False, parallel=None):
    common = session(term_program, bundle_id)
    steps = [
        ("the session starts: the Claude Code pill appears", {"hook_event_name": "SessionStart", "source": "startup"}),
        ("a prompt: the cat thinks", {"hook_event_name": "UserPromptSubmit", "prompt": "NM-FAKE: say hello"}),
        ("a step: the cat works, the step row reads Runs · echo NM-FAKE step", {"hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": "echo NM-FAKE step"}}),
        ("the step is done", {"hook_event_name": "PostToolUse", "tool_name": "Bash", "tool_input": {"command": "echo NM-FAKE step"}}),
    ]
    question_event = {"hook_event_name": "PreToolUse", "tool_name": "AskUserQuestion", "tool_input": QUESTION, "nm_kind": "ask_user_question"}
    if approval:
        steps.append(("a permission request: the card opens and the app waits for your click", {"hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": "echo NM-FAKE-APPROVAL"}}))
    if question and parallel is None:
        steps.append(("an AskUserQuestion: the card opens with two answers and the app waits for your pick", question_event))
    if parallel is not None:
        # a list is one group: its payloads are sent together, each on its own connection, and answered together; with --question the question is its last member
        group = [{"hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": f"echo NM-FAKE-PARALLEL-{i}"}} for i in range(1, parallel + 1)]
        if question:
            group.append(question_event)
        steps.append((f"{parallel} permission requests{' and an AskUserQuestion' if question else ''} from {len(group)} sessions at once: the island holds them all", group))
    steps.append(("the turn ends", {"hook_event_name": "Stop", "last_assistant_message": "NM-FAKE done."}))
    out = []
    for say, event in steps:
        if isinstance(event, list):
            out.append((say, [{**session(term_program, bundle_id, f"fake-term-{i}"), **e} for i, e in enumerate(event, 1)]))
        else:
            out.append((say, {**common, **event}))
    return out


def send_all(sock_path, group, permission_timeout, gap):
    # one thread per connection, so a group's requests are all open at once; they are submitted gap seconds apart, in order, and a failed one raises here
    with ThreadPoolExecutor(max_workers=len(group)) as pool:
        futures = []
        for i, payload in enumerate(group):
            if i:
                time.sleep(gap)
            futures.append(pool.submit(send, sock_path, payload, permission_timeout))
        return [f.result() for f in futures]


class NotReached(OSError):
    """the connect failed: nothing listens on the socket"""


def send(sock_path, payload, permission_timeout):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    held = payload.get("hook_event_name") == "PermissionRequest" or payload.get("nm_kind") == "ask_user_question"
    s.settimeout(permission_timeout if held else 5)
    try:
        try:
            s.connect(sock_path)
        except OSError as e:
            raise NotReached(str(e)) from e
        s.sendall((json.dumps(payload) + "\n").encode())
        reply = b""
        while not reply.endswith(b"\n"):
            chunk = s.recv(4096)
            if not chunk:
                break
            reply += chunk
        return reply.decode().strip()
    finally:
        s.close()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--term-program", default="Apple_Terminal")
    ap.add_argument("--bundle-id", default="com.apple.Terminal")
    ap.add_argument("--approval", action="store_true")
    ap.add_argument("--question", action="store_true", help="also an AskUserQuestion, held open until you pick an answer; with --parallel it joins the group")
    ap.add_argument("--parallel", type=int, default=None, metavar="N", help="N permission requests from N sessions, all open at once")
    ap.add_argument("--sock", default=DEFAULT_SOCK)
    ap.add_argument("--print", dest="dry", action="store_true", help="print the payloads, send nothing")
    ap.add_argument("--speed", type=float, default=1.0, help="2 waits half as long between events")
    ap.add_argument("--permission-timeout", type=float, default=120.0)
    a = ap.parse_args()
    if a.speed <= 0:
        ap.error("--speed must be more than 0 (2 waits half as long, 0.5 twice as long)")
    if a.parallel is not None and a.parallel < 1:
        ap.error("--parallel must be 1 or more")
    for say, group in events(a.term_program, a.bundle_id, a.approval, a.question, a.parallel):
        print("-", say, flush=True)
        group = group if isinstance(group, list) else [group]
        if a.dry:
            for payload in group:
                print("  " + json.dumps(payload, sort_keys=True))
            continue
        try:
            replies = send_all(a.sock, group, a.permission_timeout, 0.3 / a.speed)
        except NotReached as e:
            print(f"  could not reach {a.sock}: {e}", file=sys.stderr)
            return 1
        except OSError as e:
            print(f"  no reply from {a.sock}: {e}", file=sys.stderr)
            return 1
        for reply in replies:
            print("  ->", reply or "(closed)", flush=True)
        time.sleep(1.5 / a.speed)
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env bash
# The owner's fake terminal session (scripts/fake-terminal-events.py) is sent to a socket of this test's own, never the app's, and what that socket received is checked:
# the events in order, every one carrying the terminal's TERM_PROGRAM and bundle ID, the permission request only with --approval. The question (--question) and three requests held open at
# once (--parallel 3, against a socket that answers none until all three are open) are checked too, and so is --parallel 2 --question: the question joins the group, so the
# two requests and the question are open together. Nothing here launches or touches NotchMeow.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-fake-terminal.XXXXXX")"
SOCK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/nmt.XXXXXX")"
[ "${#SOCK_DIR}" -le 80 ] || { rm -rf "$SOCK_DIR"; SOCK_DIR="$(mktemp -d /tmp/nmt.XXXXXX)"; }   # a socket path holds 103 bytes
SERVER=""
HOLD_SERVER=""
LONE_SERVER=""
GROUP_SERVER=""
SILENT_SERVER=""
trap 'for p in "$SERVER" "$HOLD_SERVER" "$LONE_SERVER" "$GROUP_SERVER" "$SILENT_SERVER"; do [ -z "$p" ] || { kill "$p" 2>/dev/null; wait "$p" 2>/dev/null; } || true; done; rm -rf "$TEST_DIR" "$SOCK_DIR"' EXIT

python3 tests/kitten_socket_server.py "$SOCK_DIR/s" "$SOCK_DIR/received.jsonl" &
SERVER=$!
for _ in $(seq 1 50); do [ -S "$SOCK_DIR/s" ] && break; sleep 0.1; done
[ -S "$SOCK_DIR/s" ] || { echo "the test socket did not come up"; exit 1; }

fail=0
check() { if [ "$2" = "$3" ]; then echo "  ✓ $1"; else echo "  ✗ $1"; echo "    got:      $2"; echo "    expected: $3"; fail=1; fi; }
names() { python3 -I -c 'import json,sys; print(" ".join(json.loads(l)["hook_event_name"] for l in open(sys.argv[1])))' "$1"; }
field() { python3 -I -c 'import json,sys; print(" ".join(sorted({json.loads(l)[sys.argv[2]] for l in open(sys.argv[1])})))' "$1" "$2"; }

echo "the default session: Apple Terminal"
: > "$SOCK_DIR/received.jsonl"
python3 scripts/fake-terminal-events.py --sock "$SOCK_DIR/s" --speed 100000 > /dev/null
check "the events, in order" "$(names "$SOCK_DIR/received.jsonl")" "SessionStart UserPromptSubmit PreToolUse PostToolUse Stop"
check "every one says Apple_Terminal" "$(field "$SOCK_DIR/received.jsonl" term_program)" "Apple_Terminal"
check "and com.apple.Terminal" "$(field "$SOCK_DIR/received.jsonl" bundle_id)" "com.apple.Terminal"
check "and is no tagged agent" "$(python3 -I -c 'import json,sys; print(sum("nm_agent" in json.loads(l) for l in open(sys.argv[1])))' "$SOCK_DIR/received.jsonl")" "0"

echo "iTerm, with an approval"
: > "$SOCK_DIR/received.jsonl"
python3 scripts/fake-terminal-events.py --sock "$SOCK_DIR/s" --speed 100000 --term-program iTerm.app --bundle-id com.googlecode.iterm2 --approval > /dev/null
check "the permission request is there, before the stop" "$(names "$SOCK_DIR/received.jsonl")" "SessionStart UserPromptSubmit PreToolUse PostToolUse PermissionRequest Stop"
check "every one says iTerm.app" "$(field "$SOCK_DIR/received.jsonl" term_program)" "iTerm.app"

echo "an AskUserQuestion, with two answers"
: > "$SOCK_DIR/received.jsonl"
set +e
python3 scripts/fake-terminal-events.py --sock "$SOCK_DIR/s" --speed 100000 --question > /dev/null 2>&1
check "exit code 0" "$?" "0"
set -e
check "the question is there, before the stop" "$(names "$SOCK_DIR/received.jsonl")" "SessionStart UserPromptSubmit PreToolUse PostToolUse PreToolUse Stop"
check "one ask_user_question, for AskUserQuestion, with two options" "$(python3 -I -c 'import json,sys; q=[r for r in map(json.loads, open(sys.argv[1])) if r.get("nm_kind")=="ask_user_question"]; print(len(q), q[0]["tool_name"], len(q[0]["tool_input"]["questions"][0]["options"]))' "$SOCK_DIR/received.jsonl")" "1 AskUserQuestion 2"

echo "three permission requests from three sessions, at once"
HOLD_SOCK="$SOCK_DIR/h"
python3 tests/kitten_socket_server.py "$HOLD_SOCK" "$SOCK_DIR/hold.jsonl" 3 &
HOLD_SERVER=$!
for _ in $(seq 1 50); do [ -S "$HOLD_SOCK" ] && break; sleep 0.1; done
[ -S "$HOLD_SOCK" ] || { echo "the hold socket did not come up"; exit 1; }
set +e
python3 scripts/fake-terminal-events.py --sock "$HOLD_SOCK" --speed 100000 --parallel 3 --permission-timeout 5 > "$SOCK_DIR/parallel.out" 2>&1
check "exit code 0: each of the three was answered before its timeout" "$?" "0"
set -e
check "three permission requests, from three sessions" "$(python3 -I -c 'import json,sys; p=[r for r in map(json.loads, open(sys.argv[1])) if r["hook_event_name"]=="PermissionRequest"]; print(len(p), len({r["session_id"] for r in p}))' "$SOCK_DIR/hold.jsonl")" "3 3"
check "each was answered: allow" "$(grep -c 'permissionDecision":"allow"' "$SOCK_DIR/parallel.out" || true)" "3"

echo "--parallel 2 --question: two permission requests and the question, from three sessions, all open at once"
GROUP_SOCK="$SOCK_DIR/g"
python3 tests/kitten_socket_server.py "$GROUP_SOCK" "$SOCK_DIR/group.jsonl" 3 &
GROUP_SERVER=$!
for _ in $(seq 1 50); do [ -S "$GROUP_SOCK" ] && break; sleep 0.1; done
[ -S "$GROUP_SOCK" ] || { echo "the group socket did not come up"; exit 1; }
set +e
python3 scripts/fake-terminal-events.py --sock "$GROUP_SOCK" --speed 100000 --parallel 2 --question --permission-timeout 5 > "$SOCK_DIR/group.out" 2>&1
check "exit code 0: all three were answered before their timeout" "$?" "0"
set -e
check "two permission requests and one ask_user_question, from three different sessions" "$(python3 -I -c 'import json,sys; r=[x for x in map(json.loads, open(sys.argv[1])) if x["hook_event_name"]=="PermissionRequest" or x.get("nm_kind")=="ask_user_question"]; print(sum(x["hook_event_name"]=="PermissionRequest" for x in r), sum(x.get("nm_kind")=="ask_user_question" for x in r), len({x["session_id"] for x in r}))' "$SOCK_DIR/group.jsonl")" "2 1 3"
check "two replies are allow" "$(grep -c 'permissionDecision":"allow"' "$SOCK_DIR/group.out" || true)" "2"
kill "$GROUP_SERVER" 2>/dev/null; wait "$GROUP_SERVER" 2>/dev/null || true; GROUP_SERVER=""
check "--print --parallel 2 --question: the question comes after both requests" "$(python3 scripts/fake-terminal-events.py --print --parallel 2 --question > "$SOCK_DIR/print.out" && python3 -I -c 'import sys; ls=open(sys.argv[1]).read().splitlines(); q=[i for i,l in enumerate(ls) if "ask_user_question" in l]; p=[i for i,l in enumerate(ls) if "NM-FAKE-PARALLEL-" in l]; print(len(q), len(p), bool(q and p and q[0] > max(p)))' "$SOCK_DIR/print.out")" "1 2 True"

echo "a lone permission request is not answered once the server's hold expires"
LONE_SOCK="$SOCK_DIR/l"
python3 tests/kitten_socket_server.py "$LONE_SOCK" "$SOCK_DIR/lone.jsonl" 2 &
LONE_SERVER=$!
for _ in $(seq 1 50); do [ -S "$LONE_SOCK" ] && break; sleep 0.1; done
[ -S "$LONE_SOCK" ] || { echo "the lone socket did not come up"; exit 1; }
set +e
python3 scripts/fake-terminal-events.py --sock "$LONE_SOCK" --speed 100000 --approval --permission-timeout 30 > "$SOCK_DIR/lone.out" 2>&1
check "exit code 0 (no reply is printed, not raised)" "$?" "0"
set -e
check "no allow was sent to the lone request" "$(grep -c 'permissionDecision":"allow"' "$SOCK_DIR/lone.out" || true)" "0"
kill "$LONE_SERVER" 2>/dev/null; wait "$LONE_SERVER" 2>/dev/null || true; LONE_SERVER=""

echo "--parallel 1 sends one permission request, and the default sends none"
check "--parallel 1: the one request is printed" "$(python3 scripts/fake-terminal-events.py --print --parallel 1 | grep -c 'NM-FAKE-PARALLEL-1' || true)" "1"
check "no --parallel: no permission request is printed" "$(python3 scripts/fake-terminal-events.py --print | grep -c 'NM-FAKE-PARALLEL' || true)" "0"
set +e
python3 scripts/fake-terminal-events.py --print --parallel 0 > /dev/null 2>&1
check "--parallel 0 is refused: exit code 2" "$?" "2"
set -e

echo "a sent request with no reply says so, and is not 'could not reach'"
SILENT_SOCK="$SOCK_DIR/q"
python3 -I -c 'import socket,sys,time; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(1); time.sleep(30)' "$SILENT_SOCK" &
SILENT_SERVER=$!
for _ in $(seq 1 50); do [ -S "$SILENT_SOCK" ] && break; sleep 0.1; done
[ -S "$SILENT_SOCK" ] || { echo "the silent socket did not come up"; exit 1; }
set +e
python3 scripts/fake-terminal-events.py --sock "$SILENT_SOCK" --speed 100000 --permission-timeout 1 > "$SOCK_DIR/silent.out" 2>&1
check "exit code 1" "$?" "1"
set -e
check "the message says no reply" "$(grep -c 'no reply from' "$SOCK_DIR/silent.out" || true)" "1"
check "and not could not reach" "$(grep -c 'could not reach' "$SOCK_DIR/silent.out" || true)" "0"
kill "$SILENT_SERVER" 2>/dev/null; wait "$SILENT_SERVER" 2>/dev/null || true; SILENT_SERVER=""

echo "--print sends nothing"
: > "$SOCK_DIR/received.jsonl"
python3 scripts/fake-terminal-events.py --print --sock "$SOCK_DIR/s" > /dev/null
check "no connection was made" "$(wc -l < "$SOCK_DIR/received.jsonl" | tr -d ' ')" "0"

echo "an unreachable socket is an error, not a hang"
set +e
python3 scripts/fake-terminal-events.py --sock "$SOCK_DIR/nothing" --speed 100000 > /dev/null 2>&1
check "exit code 1" "$?" "1"
set -e

echo "a speed of 0 or less is refused"
set +e
python3 scripts/fake-terminal-events.py --print --speed 0 > /dev/null 2>&1
check "exit code 2" "$?" "2"
python3 scripts/fake-terminal-events.py --print --speed -1 > /dev/null 2>&1
check "a negative speed too: exit code 2" "$?" "2"
set -e

[ "$fail" = 0 ] && echo && echo "All tests passed." || { echo; echo "tests failed."; exit 1; }

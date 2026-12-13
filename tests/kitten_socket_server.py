#!/usr/bin/env python3
"""A stand-in for NotchMeow's socket, for the kitten tests: records every JSON line it is sent, in order, one per connection, and answers like the app does
(`{"ok":true}`, and for a PermissionRequest an immediate allow, as if the card had been answered). Usage: kitten_socket_server.py SOCKET RECEIVED.jsonl [HOLD]
HOLD (optional, for the fake terminal tests): a PermissionRequest or an ask_user_question is answered only once HOLD of them are open at the same time, so a sender that sends them one at a time gets no answer."""
import json, os, socket, sys, threading

path, out = sys.argv[1], sys.argv[2]
hold = int(sys.argv[3]) if len(sys.argv) > 3 else 0
if os.path.exists(path):
    os.unlink(path)
srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
srv.bind(path)
srv.listen(16)
open(out, "w").close()
lock = threading.Condition()
open_held = 0

def handle(conn):
    global open_held
    with conn:
        raw = b""
        while not raw.endswith(b"\n"):
            chunk = conn.recv(4096)
            if not chunk:
                break
            raw += chunk
        try:
            payload = json.loads(raw)
        except ValueError:
            payload = {}
        with lock:
            with open(out, "a") as f:
                f.write(json.dumps(payload, sort_keys=True) + "\n")
        held = payload.get("hook_event_name") == "PermissionRequest" or payload.get("nm_kind") == "ask_user_question"
        if hold and held:
            with lock:
                open_held += 1
                lock.notify_all()
                if not lock.wait_for(lambda: open_held >= hold, timeout=10):
                    return  # the hold expired: no answer, the connection closes
        reply = '{"permissionDecision":"allow"}' if payload.get("hook_event_name") == "PermissionRequest" else '{"ok":true}'
        try:
            conn.sendall((reply + "\n").encode())
        except OSError:
            pass  # the sender gave up first

while True:
    conn, _ = srv.accept()
    threading.Thread(target=handle, args=(conn,), daemon=True).start()

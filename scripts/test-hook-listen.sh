#!/usr/bin/env bash
# The relay listener's rule after a failed accept (HookListen.swift, upstream #853). Its call site in HookServer is pinned by scripts/test-u3-wiring.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-hook-listen.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs
swiftc -swift-version 6 NotchBuddy/Sources/App/HookListen.swift tests/CatTestSupport.swift tests/HookListenTests.swift -o "$TEST_DIR/hook-listen-tests"
"$TEST_DIR/hook-listen-tests"

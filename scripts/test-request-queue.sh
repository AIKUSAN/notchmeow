#!/usr/bin/env bash
# The request queue on the Mac (B1 + F11): RequestQueue against tests/fixtures/requests/queue-cases.json, and the constants the cases cannot write.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-request-queue.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/RequestQueue.swift \
    NotchBuddy/Sources/App/HookOrigin.swift \
    tests/CatTestSupport.swift tests/RequestQueueTests.swift \
    -o "$TEST_DIR/request-queue-tests"
"$TEST_DIR/request-queue-tests"

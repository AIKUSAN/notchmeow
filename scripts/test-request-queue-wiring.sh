#!/usr/bin/env bash
# The request queue, wiring (B1 + F11): HookServer queues every permission request and question, and the readers of the card mirrors follow the queue, pinned as source text.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-request-queue-wiring.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    tests/CatTestSupport.swift tests/SourceScan.swift tests/RequestQueueWiringTests.swift \
    -o "$TEST_DIR/request-queue-wiring-tests"
"$TEST_DIR/request-queue-wiring-tests"

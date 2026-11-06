#!/usr/bin/env bash
# The service pills' sums (ServiceTotals.swift: Stripe's one currency, GitHub's pages, n8n's first run). The pollers' calls are pinned by scripts/test-u3-wiring.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-service-totals.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs
swiftc -swift-version 6 NotchBuddy/Sources/App/ServiceTotals.swift tests/CatTestSupport.swift tests/ServiceTotalsTests.swift -o "$TEST_DIR/service-totals-tests"
"$TEST_DIR/service-totals-tests"

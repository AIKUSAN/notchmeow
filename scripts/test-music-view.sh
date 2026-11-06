#!/usr/bin/env bash
# The Music view's rules (MusicViewRules.swift, option D): the note's looks, its colour, leaving the view, the card's places, the idle line and the peek on play.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-music-view.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/MusicFollow.swift NotchBuddy/Sources/App/MusicViewRules.swift \
    tests/CatTestSupport.swift tests/MusicViewTests.swift \
    -o "$TEST_DIR/music-view-tests"
"$TEST_DIR/music-view-tests"

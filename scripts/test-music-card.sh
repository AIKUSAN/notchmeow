#!/usr/bin/env bash
# The music card's rules (MusicCard.swift, option C): the accent, repeat, the clock, the card's state, the words, seek and volume, the scripts, the cover's address and cache.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-music-card.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/MusicFollow.swift NotchBuddy/Sources/App/MusicCard.swift \
    tests/CatTestSupport.swift tests/MusicCardTests.swift \
    -o "$TEST_DIR/music-card-tests"
"$TEST_DIR/music-card-tests"

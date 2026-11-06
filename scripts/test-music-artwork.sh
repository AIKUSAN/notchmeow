#!/usr/bin/env bash
# The music card's covers (MusicArtworkLoader, option C): the decoder makes a small thumbnail and refuses empty, broken and oversized bytes,
# and an address off Spotify's image servers is refused before any request. Nothing here touches the network.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-music-artwork.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"   # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/MusicFollow.swift NotchBuddy/Sources/App/MusicCard.swift NotchBuddy/Sources/App/MusicArtworkLoader.swift \
    tests/CatTestSupport.swift tests/MusicArtworkTests.swift \
    -o "$TEST_DIR/music-artwork-tests"
"$TEST_DIR/music-artwork-tests"

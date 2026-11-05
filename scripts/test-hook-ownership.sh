#!/usr/bin/env bash
# HookOwnership: which hook commands are NotchMeow's own (the pure rule, replayed in tests/HookOwnershipTests.swift), and pins on the Mac's call sites: none of the three files tests a
# hook command for the app's name or for nm-hook by hand any more, and each one goes through HookOwnership. Nothing reads or writes the real ~/.claude, ~/.gemini or ~/.codex.
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmeow-hook-ownership.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
export NM_LOG_DIR="$TEST_DIR/logs"                 # tests never write to ~/Library/Logs

swiftc -swift-version 6 \
    NotchBuddy/Sources/App/HookOwnership.swift \
    tests/CatTestSupport.swift tests/HookOwnershipTests.swift \
    -o "$TEST_DIR/hook-ownership-tests"
"$TEST_DIR/hook-ownership-tests"

# Call-site pins: the three files that decide "is it ours" on a hook command.
SITES=(
    NotchBuddy/Sources/App/HookServer.swift
    NotchBuddy/Sources/App/IslandViewContent.swift
    NotchBuddy/Sources/App/AI/Core/ClaudeChatApproval.swift
)
fail=0
echo "call-site pins"
for f in "${SITES[@]}"; do
    if grep -En 'contains\("(NotchMeow|notchmeow)"\)' "$f" | grep -Eq '(command|cmd)'; then
        echo "  ✗ $f still tests a hook command for the app's name"; fail=1
    else
        echo "  ✓ $f tests no hook command for the app's name"
    fi
    if grep -En '(command|cmd)\??\.contains\("nm-hook"\)' "$f" >/dev/null; then
        echo "  ✗ $f still tests a hook command for nm-hook"; fail=1
    else
        echo "  ✓ $f tests no hook command for nm-hook"
    fi
    if grep -Eq 'HookOwnership\.(isOurs|anyOurs)\(' "$f"; then
        echo "  ✓ $f goes through HookOwnership.isOurs or anyOurs"
    else
        echo "  ✗ $f does not call HookOwnership.isOurs or anyOurs"; fail=1
    fi
done
strips=$(grep -o 'HookOwnership\.strip(' NotchBuddy/Sources/App/HookServer.swift | wc -l | tr -d ' ' || true)   # zero matches: grep exits 1, and pipefail would abort the script silently
if [ "$strips" -eq 5 ]; then
    echo "  ✓ HookServer.swift calls HookOwnership.strip $strips times (installers and uninstallers, Gemini and Codex included)"
else
    echo "  ✗ HookServer.swift calls HookOwnership.strip $strips times, expected exactly 5"; fail=1
fi

if [ "$fail" -ne 0 ]; then
    echo "call-site pins failed"
    exit 1
fi
echo "All HookOwnership pins passed."

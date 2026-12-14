#!/usr/bin/env bash
# Runs the request queue contract (B1 + F11): the Python reference replays tests/fixtures/requests/queue-cases.json,
# a no-drift check of that file against build_cases.py, and the projects check against shared/projects-core.js.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 tests/fixtures/requests/reference.py
python3 tests/fixtures/requests/build_cases.py --check
node tests/fixtures/requests/projects_check.mjs

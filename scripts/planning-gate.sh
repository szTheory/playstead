#!/bin/sh
# Planning-document checks. They need the private .planning checkout, so they
# run locally (and fail without it); CI cannot and does not run them.
set -eu

cd "$(dirname "$0")/.."

[ -f .planning/PROJECT.md ] || {
  printf 'planning-gate: FAIL: no .planning checkout; run sh scripts/planning.sh mount\n' >&2
  exit 1
}

bash scripts/check-uat-tally.sh
python3 scripts/check-phase-summary-coverage.py \
  --root .planning/phases/04.7-optional-game-artwork-and-metadata-sync
node playstead-server/scripts/ci/validate-metadata-protocol-decision.js
python3 playstead-mac/scripts/ci/validate-phase-3-uat-evidence.py \
  --uat .planning/phases/03-mac-offline-play-vertical-slice/03-UAT.md \
  --roadmap .planning/ROADMAP.md
python3 -m unittest discover -s playstead-mac/scripts/ci/tests -p 'test_save_p1_probe.py' -q
printf 'planning-gate: all planning checks passed\n'

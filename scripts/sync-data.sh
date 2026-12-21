#!/usr/bin/env bash
set -euo pipefail

# Syncs base JSON datasets from the web landmarks-app repo (if present)
# and pulls the latest descriptions, visitor fields, and creator bios from Google Sheets.
# Usage: ./scripts/sync-data.sh [path-to-landmarks-app]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SOURCE_REPO="${1:-$(cd "$REPO_ROOT/.." && pwd)/landmarks-app}"
DEST_DIR="$REPO_ROOT/RiversideLandmarks/Resources"

mkdir -p "$DEST_DIR"

if [[ -d "$SOURCE_REPO/src/data" ]]; then
  cp "$SOURCE_REPO/src/data/landmarks.json" "$DEST_DIR/landmarks.json"
  cp "$SOURCE_REPO/src/data/creators.json" "$DEST_DIR/creators.json"
  echo "Copied base landmarks.json and creators.json from $SOURCE_REPO/src/data"
else
  echo "Note: $SOURCE_REPO/src/data not found; updating existing bundled JSON directly from Google Sheets."
fi

python3 "$SCRIPT_DIR/sync_osm_landmarks.py"
python3 "$SCRIPT_DIR/sync_wikidata_districts.py"
python3 "$SCRIPT_DIR/sync_wikidata_objects.py"
python3 "$SCRIPT_DIR/sync_sheets.py"

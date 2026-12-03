#!/usr/bin/env bash
set -euo pipefail

# Syncs bundled JSON datasets from the web landmarks-app repository into this iOS app.
# Usage: ./scripts/sync-data.sh [path-to-landmarks-app]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SOURCE_REPO="${1:-$(cd "$REPO_ROOT/.." && pwd)/landmarks-app}"
DEST_DIR="$REPO_ROOT/RiversideLandmarks/Resources"

if [[ ! -d "$SOURCE_REPO/src/data" ]]; then
  echo "Error: Could not find source data directory at: $SOURCE_REPO/src/data" >&2
  echo "Usage: $0 /path/to/landmarks-app" >&2
  exit 1
fi

mkdir -p "$DEST_DIR"
cp "$SOURCE_REPO/src/data/landmarks.json" "$DEST_DIR/landmarks.json"
cp "$SOURCE_REPO/src/data/creators.json" "$DEST_DIR/creators.json"

python3 - "$DEST_DIR/landmarks.json" "$DEST_DIR/creators.json" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    landmarks = json.load(f)
with open(sys.argv[2]) as f:
    creators = json.load(f)
print(f"Synced {len(landmarks)} landmarks and {len(creators)} creators into RiversideLandmarks/Resources/")
PY

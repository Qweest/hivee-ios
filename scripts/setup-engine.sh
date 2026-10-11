#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
  echo "Engine setup requires an Apple Silicon Mac." >&2
  exit 1
fi
exec python3 "$repo_root/scripts/setup-prebuilt-libraries.py" "$repo_root" "$@"

#!/usr/bin/env bash
# Thin wrapper: full release (verify → github-sync → github-tag → marketplace-push → GitHub Release + .difypkg).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec bash "${SCRIPT_DIR}/docker-dify.sh" publish-release "$@"

#!/usr/bin/env bash
# Clone official Dify (pinned tag) next to the Memara monorepo, prepare docker/.env, and docker compose up -d.
# Self-hosted stack lives outside this package; see SELF_HOSTED_DIFY.md.
#
# Usage (from anywhere):
#   bash packages/memara-dify-plugin/scripts/bootstrap-self-hosted-dify.sh
#
# Environment:
#   DIFY_SELF_HOST_DIR  Absolute path for the Dify clone (default: <parent-of-monorepo>/dify, e.g. ../dify beside memara)
#   DIFY_TAG            Git tag to deploy (default: 1.10.1)
#   DIFY_CLONE_URL      Git remote (default: https://github.com/langgenius/dify.git)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MONOREPO_ROOT="$(cd "${PACKAGE_ROOT}/../.." && pwd)"
DEFAULT_DIFY_DIR="$(cd "${MONOREPO_ROOT}/.." && pwd)/dify"

DIFY_DIR="${DIFY_SELF_HOST_DIR:-$DEFAULT_DIFY_DIR}"
DIFY_TAG="${DIFY_TAG:-1.10.1}"
DIFY_CLONE_URL="${DIFY_CLONE_URL:-https://github.com/langgenius/dify.git}"

log() { echo "[bootstrap-self-hosted-dify] $*"; }

if ! command -v docker >/dev/null 2>&1; then
	echo "Docker is required." >&2
	exit 1
fi
if docker compose version >/dev/null 2>&1; then
	DC=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
	DC=(docker-compose)
else
	echo "Docker Compose v2 (docker compose) or v1 (docker-compose) is required." >&2
	exit 1
fi

if [ ! -d "${DIFY_DIR}/.git" ]; then
	log "Cloning ${DIFY_CLONE_URL} (tag ${DIFY_TAG}) → ${DIFY_DIR}"
	mkdir -p "$(dirname "${DIFY_DIR}")"
	git clone --branch "${DIFY_TAG}" --depth 1 "${DIFY_CLONE_URL}" "${DIFY_DIR}"
else
	log "Using existing clone at ${DIFY_DIR} (skip clone). Remove the directory to clone fresh."
fi

DOCKER_DIR="${DIFY_DIR}/docker"
if [ ! -d "${DOCKER_DIR}" ]; then
	echo "Expected ${DOCKER_DIR} after clone; check DIFY_TAG." >&2
	exit 1
fi

cd "${DOCKER_DIR}"
if [ ! -f .env ]; then
	cp .env.example .env
	log "Created docker/.env from .env.example — edit secrets (e.g. SECRET_KEY) before any internet-facing deploy."
else
	log "docker/.env already exists (not overwriting)."
fi

log "Starting stack from ${DOCKER_DIR} ..."
"${DC[@]}" up -d

log "Compose started. Check status: (cd \"${DOCKER_DIR}\" && ${DC[*]} ps)"
log "First-time setup: http://localhost/install  then  http://localhost"
log "plugin_daemon is typically on host port 5003 (verify with compose ps)."

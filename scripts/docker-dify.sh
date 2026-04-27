#!/usr/bin/env bash
# Memara Dify plugin — Docker helper (packaging + fork sync + marketplace staging).
# Usage: ./scripts/docker-dify.sh [command]
#
# Secrets: create `.env.github` in this package root (one-line PAT). Never commit it.
# Optional: DIFY_CLI_ARCH=linux-arm64 when building the image on arm64 without amd64 emulation.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
COMPOSE_FILE="${PACKAGE_ROOT}/docker-compose.dify.yml"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"; }
warn() { echo -e "${YELLOW}[WARNING] $1${NC}"; }
error() { echo -e "${RED}[ERROR] $1${NC}"; exit 1; }

check_docker() {
	if command -v docker-compose &>/dev/null; then
		return 0
	fi
	if docker compose version &>/dev/null; then
		return 0
	fi
	error "Docker Compose is required (docker-compose or 'docker compose')."
}

dc() {
	if command -v docker-compose &>/dev/null; then
		docker-compose -f "${COMPOSE_FILE}" "$@"
	else
		docker compose -f "${COMPOSE_FILE}" "$@"
	fi
}

ensure_dev_running() {
	if ! dc exec -T memara-dify-dev true 2>/dev/null; then
		log "Starting memara-dify-dev (first build may take a while)..."
		dc up -d --build memara-dify-dev
	fi
}

read_manifest_field() {
	local key="$1"
	awk -v k="$key:" '$0 ~ "^"k {print $2; exit}' "${PACKAGE_ROOT}/manifest.yaml"
}

read_manifest_meta_version() {
	awk '/^meta:/{p=1} p && /^  version:/{print $2; exit}' "${PACKAGE_ROOT}/manifest.yaml"
}

require_manifest() {
	test -f "${PACKAGE_ROOT}/manifest.yaml" || error "manifest.yaml missing in ${PACKAGE_ROOT}"
}

require_package_json() {
	test -f "${PACKAGE_ROOT}/package.json" || error "package.json missing in ${PACKAGE_ROOT}"
}

check_versions_aligned() {
	require_manifest
	require_package_json
	local man_v pkg_v meta_v
	man_v="$(read_manifest_field version)"
	pkg_v="$(python3 "${PACKAGE_ROOT}/scripts/package_json.py" "${PACKAGE_ROOT}/package.json" version)"
	meta_v="$(read_manifest_meta_version)"
	if [ "$man_v" != "$pkg_v" ]; then
		error "Version mismatch: manifest top-level version (${man_v}) != package.json (${pkg_v}). Bump both together (see MAINTAINER.md)."
	fi
	if [ "$man_v" != "$meta_v" ]; then
		error "Version mismatch: manifest top-level (${man_v}) != meta.version (${meta_v})."
	fi
}

check_publish_release_clean_tree() {
	local git_root
	git_root=$(git -C "${PACKAGE_ROOT}" rev-parse --show-toplevel 2>/dev/null || true)
	if [ -z "$git_root" ]; then
		warn "Package dir is not in a git repo; skipping dirty-tree check for publish-release."
		return 0
	fi
	local status rel
	if [ "$(cd "$git_root" && pwd -P)" = "$(cd "$PACKAGE_ROOT" && pwd -P)" ]; then
		status=$(git -C "$git_root" status --porcelain)
	elif [[ "$PACKAGE_ROOT" == "${git_root}/"* ]]; then
		rel="${PACKAGE_ROOT#${git_root}/}"
		status=$(git -C "$git_root" status --porcelain -- "$rel")
	else
		warn "Package dir is not under git root ${git_root}; skipping dirty-tree check."
		return 0
	fi
	if [ -n "$status" ]; then
		echo "$status" >&2
		error "Working tree has uncommitted changes under the package path (commit or stash before publish-release)."
	fi
}

check_monorepo_clean_if_strict() {
	if [ "${MEMARA_DIFY_PUBLISH_STRICT:-}" != "1" ]; then
		return 0
	fi
	local git_root
	git_root=$(git -C "${PACKAGE_ROOT}" rev-parse --show-toplevel 2>/dev/null || true)
	if [ -z "$git_root" ]; then
		return 0
	fi
	local status rel
	if [ "$(cd "$git_root" && pwd -P)" = "$(cd "$PACKAGE_ROOT" && pwd -P)" ]; then
		status=$(git -C "$git_root" status --porcelain)
	elif [[ "$PACKAGE_ROOT" == "${git_root}/"* ]]; then
		rel="${PACKAGE_ROOT#${git_root}/}"
		status=$(git -C "$git_root" status --porcelain -- "$rel")
	else
		return 0
	fi
	if [ -n "$status" ]; then
		echo "$status" >&2
		error "MEMARA_DIFY_PUBLISH_STRICT=1: uncommitted changes under package path (see above)."
	fi
}

verify() {
	check_versions_aligned
	ensure_dev_running
	log "dify version + manifest sanity..."
	dc exec -T memara-dify-dev sh -ec '
		dify version
		test -f /app/manifest.yaml
		test -f /app/package.json || { echo "missing package.json" >&2; exit 1; }
		for k in version author name type; do
			grep -q "^${k}:" /app/manifest.yaml || { echo "missing manifest key: ${k}" >&2; exit 1; }
		done
		grep -q "^privacy:" /app/manifest.yaml || { echo "missing manifest key: privacy" >&2; exit 1; }
		echo "OK: manifest has version, author, name, type, privacy"
	'
}

pack() {
	check_versions_aligned
	ensure_dev_running
	require_manifest
	check_monorepo_clean_if_strict
	local name version out_pkg
	name="$(read_manifest_field name)"
	version="$(read_manifest_field version)"
	out_pkg="/app/out/${name}-${version}.difypkg"
	log "Packaging ${name}@${version} -> out/${name}-${version}.difypkg ..."
	dc exec -T memara-dify-dev sh -ec "
		set -e
		mkdir -p /app/out
		pip install -q -r /app/requirements.txt
		dify plugin package /app -o '${out_pkg}'
		ls -la '${out_pkg}'
	"
	log "Pack complete: ${PACKAGE_ROOT}/out/${name}-${version}.difypkg"
}

github_verify_pat() {
	ensure_dev_running
	require_package_json
	log "Verifying PAT from /app/.env.github against GitHub API..."
	dc exec -T memara-dify-dev sh -ec "$(cat <<'EOS'
set -e
unset GITHUB_TOKEN
export GIT_TERMINAL_PROMPT=0
if [ ! -f /app/.env.github ] || [ ! -s /app/.env.github ]; then
  echo "ERROR: /app/.env.github missing or empty." >&2
  exit 1
fi
MEMARA_GH_PAT=$(python3 /app/scripts/read_github_pat.py /app/.env.github)
MEMARA_SOURCE_REPO=$(python3 /app/scripts/package_json.py /app/package.json owner_repo)
for repo in memaraio/dify-plugins "${MEMARA_SOURCE_REPO}"; do
  HTTP_CODE=$(curl -sSL -o /tmp/gh-repo.json -w "%{http_code}" \
    -H "Authorization: Bearer ${MEMARA_GH_PAT}" \
    -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/${repo}" || echo "000")
  if [ "$HTTP_CODE" != "200" ]; then
    echo "ERROR: GitHub REST API GET ${repo} returned HTTP ${HTTP_CODE} (expected 200)." >&2
    if [ -s /tmp/gh-repo.json ]; then
      head -c 800 /tmp/gh-repo.json | tr "\n" " " >&2 || true
      echo >&2
    fi
    exit 1
  fi
  # GET /repos succeeds with read-only access; git push needs Contents write (permissions.push).
  if ! python3 - "${repo}" <<'PY'
import json, sys

repo = sys.argv[1]
with open("/tmp/gh-repo.json", encoding="utf-8") as f:
    data = json.load(f)
perms = data.get("permissions")
if perms is None:
    print(
        f"WARNING: GitHub did not return permissions for {repo}; "
        "cannot preflight git push. If push fails with 403, grant Contents: Read and write "
        "and authorize SAML SSO for this token on org memaraio.",
        file=sys.stderr,
    )
    sys.exit(0)
if not perms.get("push"):
    print(
        f"ERROR: PAT cannot push to https://github.com/{repo} (REST permissions.push is false).",
        file=sys.stderr,
    )
    print(
        "Fine-grained token: add this repo with Repository permissions → Contents: Read and write "
        "(Read-only is not enough for github-sync / marketplace-push).",
        file=sys.stderr,
    )
    print(
        "If memaraio uses SAML SSO: GitHub → Settings → Developer settings → your token → "
        "Configure SSO → Authorize for memaraio.",
        file=sys.stderr,
    )
    sys.exit(1)
print(f"OK: PAT can push to https://github.com/{repo}")
PY
  then
    exit 1
  fi
done
EOS
)"
}

github_sync() {
	local skip_confirm="${MEMARA_GITHUB_SKIP_CONFIRM:-}"
	if [ "${1:-}" = "--yes" ] || [ "${1:-}" = "-y" ]; then
		skip_confirm=1
	fi
	if [ -z "$skip_confirm" ]; then
		read -r -p "Push package tree to public GitHub repo (main)? (y/N): " response
		if [[ ! "$response" =~ ^[Yy]$ ]]; then
			log "github-sync cancelled."
			return 0
		fi
	fi
	ensure_dev_running
	require_package_json
	log "Syncing /app to public repository (branch main) via ephemeral clone in container..."
	dc exec -T memara-dify-dev sh -ec "$(cat <<'EOS'
set -e
unset GITHUB_TOKEN
export GIT_TERMINAL_PROMPT=0
if [ ! -f /app/.env.github ] || [ ! -s /app/.env.github ]; then
  echo "ERROR: /app/.env.github missing or empty." >&2
  exit 1
fi
MEMARA_GH_PAT=$(python3 /app/scripts/read_github_pat.py /app/.env.github)
MEMARA_GH_REPO=$(python3 /app/scripts/package_json.py /app/package.json owner_repo)
HTTP_CODE=$(curl -sSL -o /tmp/gh-repo.json -w "%{http_code}" \
  -H "Authorization: Bearer ${MEMARA_GH_PAT}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${MEMARA_GH_REPO}" || echo "000")
if [ "$HTTP_CODE" != "200" ]; then
  echo "ERROR: GitHub REST API GET repo returned HTTP ${HTTP_CODE} (expected 200)." >&2
  echo "Fine-grained token: add the repository with Contents Read and write." >&2
  if [ -s /tmp/gh-repo.json ]; then
    head -c 600 /tmp/gh-repo.json | tr "\n" " " >&2 || true
    echo >&2
  fi
  exit 1
fi
G() { git -c credential.helper= "$@"; }
G config --global user.name "Memara"
G config --global user.email "github@memara.io"
AUTH_REMOTE="https://x-access-token:${MEMARA_GH_PAT}@github.com/${MEMARA_GH_REPO}.git"
WORK="/tmp/memara-dify-plugin-github-$$"
rm -rf "${WORK}"
mkdir -p "${WORK}"
cd "${WORK}"
REFS=$(G ls-remote "${AUTH_REMOTE}" 2>/dev/null | head -1 || true)
if [ -n "${REFS}" ]; then
  G clone --depth 1 "${AUTH_REMOTE}" publish
  cd publish
  find . -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
  G clean -fdx >/dev/null 2>&1 || true
else
  mkdir publish
  cd publish
  G init -b main
  G remote add origin "${AUTH_REMOTE}"
fi
tar -C /app \
  --exclude='./.git' \
  --exclude='./.env.github' \
  --exclude='./.env' \
  --exclude='./out' \
  --exclude='./__pycache__' \
  --exclude='./.pytest_cache' \
  --exclude='./.coverage' \
  --exclude='./.idea' \
  --exclude='./.vscode' \
  --exclude='./.DS_Store' \
  --exclude='*.difypkg' \
  --exclude='*.pyc' \
  -cf - . | tar -C "$(pwd)" -xf -
G add -A
if G diff --staged --quiet; then
  echo "Nothing to commit; remote already matches this tree."
  exit 0
fi
VERSION=$(python3 /app/scripts/package_json.py /app/package.json version)
G commit -m "Sync memara-dify-plugin from monorepo (${VERSION})"
G push -u origin main
EOS
)"
	log "github-sync finished."
}

github_tag() {
	local skip_confirm="${MEMARA_GITHUB_SKIP_CONFIRM:-}"
	if [ "${1:-}" = "--yes" ] || [ "${1:-}" = "-y" ]; then
		skip_confirm=1
	fi
	if [ -z "$skip_confirm" ]; then
		read -r -p "Create and push annotated tag v* on public GitHub repo? (y/N): " response
		if [[ ! "$response" =~ ^[Yy]$ ]]; then
			log "github-tag cancelled."
			return 0
		fi
	fi
	ensure_dev_running
	require_package_json
	log "Creating and pushing release tag on public repository..."
	dc exec -T memara-dify-dev sh -ec "$(cat <<'EOS'
set -e
unset GITHUB_TOKEN
export GIT_TERMINAL_PROMPT=0
if [ ! -f /app/.env.github ] || [ ! -s /app/.env.github ]; then
  echo "ERROR: /app/.env.github missing or empty." >&2
  exit 1
fi
MEMARA_GH_PAT=$(python3 /app/scripts/read_github_pat.py /app/.env.github)
MEMARA_GH_REPO=$(python3 /app/scripts/package_json.py /app/package.json owner_repo)
HTTP_CODE=$(curl -sSL -o /tmp/gh-repo.json -w "%{http_code}" \
  -H "Authorization: Bearer ${MEMARA_GH_PAT}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${MEMARA_GH_REPO}" || echo "000")
if [ "$HTTP_CODE" != "200" ]; then
  echo "ERROR: GitHub REST API GET repo returned HTTP ${HTTP_CODE} (expected 200)." >&2
  if [ -s /tmp/gh-repo.json ]; then
    head -c 600 /tmp/gh-repo.json | tr "\n" " " >&2 || true
    echo >&2
  fi
  exit 1
fi
G() { git -c credential.helper= "$@"; }
G config --global user.name "Memara"
G config --global user.email "github@memara.io"
AUTH_REMOTE="https://x-access-token:${MEMARA_GH_PAT}@github.com/${MEMARA_GH_REPO}.git"
VERSION=$(python3 /app/scripts/package_json.py /app/package.json version)
TAG="v${VERSION}"
WORK="/tmp/memara-dify-plugin-tag-$$"
rm -rf "${WORK}"
mkdir -p "${WORK}"
cd "${WORK}"
G clone --depth 1 "${AUTH_REMOTE}" repo
cd repo
if G ls-remote --tags origin "refs/tags/${TAG}" | grep -q .; then
  echo "Tag ${TAG} already exists on origin."
  exit 0
fi
G tag -a "${TAG}" -m "Release ${TAG}"
G push origin "refs/tags/${TAG}"
EOS
)"
	log "github-tag finished."
}

fork_pull_upstream() {
	local skip_confirm="${MEMARA_GITHUB_SKIP_CONFIRM:-}"
	if [ "${1:-}" = "--yes" ] || [ "${1:-}" = "-y" ]; then
		skip_confirm=1
	fi
	if [ -z "$skip_confirm" ]; then
		read -r -p "Merge langgenius/dify-plugins main into memaraio/dify-plugins main and push? (y/N): " response
		if [[ ! "$response" =~ ^[Yy]$ ]]; then
			log "fork-pull-upstream cancelled."
			return 0
		fi
	fi
	ensure_dev_running
	log "Merging upstream main into fork main (ephemeral clone in container)..."
	dc exec -T memara-dify-dev sh -ec "$(cat <<'EOS'
set -e
unset GITHUB_TOKEN
export GIT_TERMINAL_PROMPT=0
if [ ! -f /app/.env.github ] || [ ! -s /app/.env.github ]; then
  echo "ERROR: /app/.env.github missing or empty." >&2
  exit 1
fi
MEMARA_GH_PAT=$(python3 /app/scripts/read_github_pat.py /app/.env.github)
G() { git -c credential.helper= "$@"; }
G config --global user.name "Memara"
G config --global user.email "github@memara.io"
AUTH_REMOTE="https://x-access-token:${MEMARA_GH_PAT}@github.com/memaraio/dify-plugins.git"
WORK="/tmp/dify-plugins-upstream-$$"
rm -rf "${WORK}"
G clone --depth 100 "${AUTH_REMOTE}" "${WORK}"
cd "${WORK}"
G remote add upstream https://github.com/langgenius/dify-plugins.git 2>/dev/null || true
G fetch upstream main
G checkout main
G pull origin main || true
G merge upstream/main -m "chore: merge upstream dify-plugins main" --no-edit
G push origin main
EOS
)"
	log "fork-pull-upstream finished."
}

marketplace_push() {
	local skip_confirm="${MEMARA_GITHUB_SKIP_CONFIRM:-}"
	if [ "${1:-}" = "--yes" ] || [ "${1:-}" = "-y" ]; then
		skip_confirm=1
	fi
	if [ -z "$skip_confirm" ]; then
		read -r -p "Pack plugin, push bump branch to memaraio/dify-plugins fork? (y/N): " response
		if [[ ! "$response" =~ ^[Yy]$ ]]; then
			log "marketplace-push cancelled."
			return 0
		fi
	fi
	cd "$PACKAGE_ROOT" || error "Cannot cd to ${PACKAGE_ROOT}"
	if [ ! -f "${PACKAGE_ROOT}/.env.github" ] || [ ! -s "${PACKAGE_ROOT}/.env.github" ]; then
		error ".env.github missing or empty in ${PACKAGE_ROOT}"
	fi
	check_monorepo_clean_if_strict
	MEMARA_GITHUB_SKIP_CONFIRM=1 pack
	ensure_dev_running
	local name version branch
	name="$(read_manifest_field name)"
	version="$(read_manifest_field version)"
	# bump-<manifest-name>-<semver> (avoid "…-plugin-…" when manifest name already ends with -plugin)
	branch="bump-${name}-${version}"
	log "Staging ${name}-${version}.difypkg and pushing branch ${branch}..."
	dc exec -T \
		-e "PLUGIN_NAME=${name}" \
		-e "PLUGIN_VERSION=${version}" \
		-e "BRANCH=${branch}" \
		memara-dify-dev sh -ec "$(cat <<'EOS'
set -eu
unset GITHUB_TOKEN
export GIT_TERMINAL_PROMPT=0
if [ ! -f /app/.env.github ] || [ ! -s /app/.env.github ]; then
  echo "ERROR: /app/.env.github missing or empty." >&2
  exit 1
fi
MEMARA_GH_PAT=$(python3 /app/scripts/read_github_pat.py /app/.env.github)
G() { git -c credential.helper= "$@"; }
G config --global user.name "Memara"
G config --global user.email "github@memara.io"
AUTH_REMOTE="https://x-access-token:${MEMARA_GH_PAT}@github.com/memaraio/dify-plugins.git"
PKG="/app/out/${PLUGIN_NAME}-${PLUGIN_VERSION}.difypkg"
test -f "$PKG" || { echo "ERROR: missing $PKG (pack failed?)" >&2; exit 1; }
WORK="/tmp/dify-plugins-marketplace-$$"
rm -rf "${WORK}"
G clone --depth 50 "${AUTH_REMOTE}" "${WORK}"
cd "${WORK}"
G fetch origin main
G checkout main
G reset --hard origin/main
G checkout -b "${BRANCH}"
PLUGIN_DIR="memaraio/${PLUGIN_NAME}"
mkdir -p "${PLUGIN_DIR}"
cp "${PKG}" "${PLUGIN_DIR}/"
G add -A
if G diff --staged --quiet; then
  echo "Nothing to commit (package already at this version on fork?)."
  exit 0
fi
G commit -m "bump ${PLUGIN_NAME} plugin to version ${PLUGIN_VERSION}"
G push -u origin "${BRANCH}" --force
EOS
)"
	log "marketplace-push finished. Open a PR from ${branch} to langgenius/dify-plugins (see MAINTAINER.md)."
}

github_release_with_asset() {
	cd "$PACKAGE_ROOT" || error "Cannot cd to ${PACKAGE_ROOT}"
	require_package_json
	require_manifest
	command -v curl >/dev/null 2>&1 || error "curl is required on the host for GitHub Release."
	command -v python3 >/dev/null 2>&1 || error "python3 is required on the host for GitHub Release."

	local gh_pat owner_repo version name tag pkg release_json http_code body upload_tmpl upload_base enc_name asset_url up_http
	gh_pat="$(python3 "${PACKAGE_ROOT}/scripts/read_github_pat.py" "${PACKAGE_ROOT}/.env.github")"
	owner_repo="$(python3 "${PACKAGE_ROOT}/scripts/package_json.py" "${PACKAGE_ROOT}/package.json" owner_repo)"
	version="$(python3 "${PACKAGE_ROOT}/scripts/package_json.py" "${PACKAGE_ROOT}/package.json" version)"
	name="$(read_manifest_field name)"
	tag="v${version}"
	pkg="${PACKAGE_ROOT}/out/${name}-${version}.difypkg"
	test -f "$pkg" || error "Missing release artifact: ${pkg}"

	log "Creating GitHub Release ${tag} on ${owner_repo} (host)..."
	release_json="$(mktemp "${TMPDIR:-/tmp}/memara-dify-release.XXXXXX.json")"
	export MEMARA_REL_TAG="$tag"
	export MEMARA_REL_NAME="$name"
	body="$(python3 <<'PY'
import json, os
tag = os.environ["MEMARA_REL_TAG"]
name = os.environ["MEMARA_REL_NAME"]
print(
    json.dumps(
        {
            "tag_name": tag,
            "name": tag,
            "generate_release_notes": True,
            "body": (
                f"Download **{name}-{tag.lstrip('v')}.difypkg** below and install in Dify via **Plugins → Install from package file**. "
                "For Memara setup (API key, base URL), see the repository README. "
                "Dify marketplace listing updates follow the memaraio/dify-plugins PR workflow (see MAINTAINER.md)."
            ),
        }
    )
)
PY
)"
	unset MEMARA_REL_TAG MEMARA_REL_NAME

	http_code="$(
		curl -sS -o "$release_json" -w "%{http_code}" \
			-X POST \
			-H "Authorization: Bearer ${gh_pat}" \
			-H "Accept: application/vnd.github+json" \
			-H "Content-Type: application/json" \
			-H "X-GitHub-Api-Version: 2022-11-28" \
			"https://api.github.com/repos/${owner_repo}/releases" \
			-d "$body" || echo "000"
	)"

	if [ "$http_code" = "201" ]; then
		: ok
	elif [ "$http_code" = "422" ]; then
		log "Release create returned HTTP 422 (release may exist); fetching release for tag ${tag}..."
		http_code="$(
			curl -sS -o "$release_json" -w "%{http_code}" \
				-H "Authorization: Bearer ${gh_pat}" \
				-H "Accept: application/vnd.github+json" \
				-H "X-GitHub-Api-Version: 2022-11-28" \
				"https://api.github.com/repos/${owner_repo}/releases/tags/${tag}" || echo "000"
		)"
		if [ "$http_code" != "200" ]; then
			body="$(cat "$release_json" 2>/dev/null || true)"
			rm -f "$release_json"
			error "Could not create or fetch GitHub Release for ${tag} (HTTP ${http_code}): ${body}"
		fi
	else
		body="$(cat "$release_json" 2>/dev/null || true)"
		rm -f "$release_json"
		error "GitHub Release API HTTP ${http_code}: ${body}"
	fi

	upload_tmpl="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1])).get('upload_url') or '')" "$release_json")"
	rm -f "$release_json"
	if [ -z "$upload_tmpl" ]; then
		error "GitHub Release response missing upload_url."
	fi
	enc_name="$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))" "${name}-${version}.difypkg")"
	upload_base="${upload_tmpl%%\{*}"
	asset_url="${upload_base}?name=${enc_name}"

	log "Uploading ${name}-${version}.difypkg as release asset..."
	up_http="$(
		curl -sS -o /tmp/memara-dify-asset.json -w "%{http_code}" \
			-X POST \
			-H "Authorization: Bearer ${gh_pat}" \
			-H "Accept: application/vnd.github+json" \
			-H "Content-Type: application/octet-stream" \
			-H "X-GitHub-Api-Version: 2022-11-28" \
			--data-binary "@${pkg}" \
			"${asset_url}" || echo "000"
	)"
	if [ "$up_http" != "201" ]; then
		body="$(cat /tmp/memara-dify-asset.json 2>/dev/null || true)"
		if echo "$body" | grep -q "already_exists"; then
			warn "Release asset may already exist (HTTP ${up_http}); continuing."
		else
			error "GitHub asset upload HTTP ${up_http}: ${body}"
		fi
	fi
	log "GitHub Release and asset upload finished for ${tag}."
}

publish_release() {
	local skip_confirm="${MEMARA_PUBLISH_SKIP_CONFIRM:-}"
	if [ "${1:-}" = "--yes" ] || [ "${1:-}" = "-y" ]; then
		skip_confirm=1
	fi
	cd "$PACKAGE_ROOT" || error "Cannot cd to ${PACKAGE_ROOT}"
	if [ ! -f "${PACKAGE_ROOT}/.env.github" ] || [ ! -s "${PACKAGE_ROOT}/.env.github" ]; then
		error ".env.github missing or empty in ${PACKAGE_ROOT}"
	fi
	check_publish_release_clean_tree
	if [ -z "$skip_confirm" ]; then
		read -r -p "Full release: verify, github-sync, github-tag, marketplace-push, GitHub Release + .difypkg? (y/N): " response
		if [[ ! "$response" =~ ^[Yy]$ ]]; then
			log "publish-release cancelled."
			return 0
		fi
	fi
	verify
	MEMARA_GITHUB_SKIP_CONFIRM=1 github_sync --yes
	MEMARA_GITHUB_SKIP_CONFIRM=1 github_tag --yes
	MEMARA_GITHUB_SKIP_CONFIRM=1 marketplace_push --yes
	github_release_with_asset
	log "publish-release finished."
}

stop() {
	log "Stopping memara-dify-dev..."
	dc down
}

status() {
	dc ps
}

show_help() {
	cat <<EOF
Memara Dify plugin — Docker commands

Usage: $0 <command>

Commands:
  verify               dify version + manifest keys + package.json version alignment
  pack                 Build .difypkg into ./out/ (from manifest name + version)
  github-verify-pat    PAT can GET repos and must have REST permissions.push (Contents write) for sync
  github-sync          Mirror /app (excluding secrets/build artifacts) to public repo main
  github-sync --yes    Skip confirmation (or MEMARA_GITHUB_SKIP_CONFIRM=1)
  github-tag           Push annotated tag v<package.json version> if missing on origin
  github-tag --yes     Skip confirmation
  fork-pull-upstream   Clone fork, merge upstream/main, push origin main (destructive; confirm)
  fork-pull-upstream --yes   Skip confirmation (or MEMARA_GITHUB_SKIP_CONFIRM=1)
  marketplace-push     pack + clone fork + commit .difypkg under memaraio/<name>/ + push bump branch
  marketplace-push --yes   Skip confirmation
  publish-release      verify → github-sync → github-tag → marketplace-push → GitHub Release + .difypkg (host curl)
  publish-release --yes    Skip outer confirm (MEMARA_PUBLISH_SKIP_CONFIRM=1 also works)
  stop                 docker compose down
  status               docker compose ps
  help                 This message

Environment:
  MEMARA_GITHUB_SKIP_CONFIRM=1   Skip y/N prompts on github-sync / github-tag / fork-pull-upstream / marketplace-push
  MEMARA_PUBLISH_SKIP_CONFIRM=1  Skip publish-release prompt
  MEMARA_DIFY_PUBLISH_STRICT=1   Require clean git tree for pack / marketplace-push

Secrets:
  ${PACKAGE_ROOT}/.env.github    GitHub PAT: Contents read/write on memaraio/dify-plugins and on
                                 the repository in package.json repository.url; Releases write for
                                 publish-release (create release + upload .difypkg). Never commit.

Upstream PR:
  After marketplace-push, open a PR from branch bump-<manifest-name>-<version> on memaraio/dify-plugins
  to langgenius/dify-plugins (see MAINTAINER.md).
EOF
}

main() {
	check_docker
	case "${1:-help}" in
	verify) verify ;;
	pack) pack ;;
	github-verify-pat) github_verify_pat ;;
	github-sync)
		shift
		github_sync "$@"
		;;
	github-tag)
		shift
		github_tag "$@"
		;;
	fork-pull-upstream)
		shift
		fork_pull_upstream "$@"
		;;
	marketplace-push)
		shift
		marketplace_push "$@"
		;;
	publish-release)
		shift
		publish_release "$@"
		;;
	stop) stop ;;
	status) status ;;
	help | --help | -h) show_help ;;
	*) error "Unknown command: ${1:-}. Use '$0 help'." ;;
	esac
}

main "$@"

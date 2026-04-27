# Maintainer guide — Memara Dify plugin

This document is for **Memara staff** and contributors who ship the plugin from the monorepo, mirror sources to the public GitHub repo, and open Dify marketplace PRs. End-user setup stays in [README.md](README.md).

## Repositories

| Repo | Role |
|------|------|
| [memaraio/memara-dify-plugin](https://github.com/memaraio/memara-dify-plugin) | Public **source mirror** and **GitHub Releases** (includes `.difypkg` assets from `publish-release`). |
| [memaraio/dify-plugins](https://github.com/memaraio/dify-plugins) | **Fork** of `langgenius/dify-plugins`; bump branches hold `.difypkg` for marketplace PRs. |

## Version source of truth

Keep these **in sync** for every release:

- `package.json` → `version`
- `manifest.yaml` → top-level `version:` and `meta.version`

Mismatch fails `./scripts/docker-dify.sh verify` and `pack`.

## Layout (package root)

| Path | Purpose |
|------|---------|
| `manifest.yaml` | Plugin metadata; `author` must stay **`memaraio`** for the fork path `memaraio/<name>/` on `dify-plugins`. |
| `package.json` | `version` + `repository.url` for GitHub mirror, tags, and release API. |
| `provider/` | Tool provider identity and Python entry. |
| `tools/` | Tool definitions (YAML) and implementations (Python). |
| `PRIVACY.md` | Marketplace privacy disclosure ([Dify privacy guidelines](https://docs.dify.ai/en/develop-plugin/publishing/standards/privacy-protection-guidelines)). |
| `scripts/docker-dify.sh` | Verify, pack, PAT checks, `github-sync`, `github-tag`, fork sync, `marketplace-push`, `publish-release`. |
| `scripts/read_github_pat.py` | Parses `.env.github` (same rules as `memara-n8n-node`). |
| `scripts/package_json.py` | Reads `owner_repo` / `version` from `package.json` for shell scripts. |
| `out/` | Generated `memara-<version>.difypkg` (gitignored). |

## Prerequisites

- Docker with Compose v2 (`docker compose` or `docker-compose`).
- Fork **`langgenius/dify-plugins`** → **`memaraio/dify-plugins`** (GitHub UI).
- Public repo **`memaraio/memara-dify-plugin`** (may start empty; `github-sync` seeds `main`).
- **GitHub PAT** in `packages/memara-dify-plugin/.env.github` (never commit):
  - **Contents**: read/write on `memaraio/dify-plugins` and on `memaraio/memara-dify-plugin`.
  - **Releases**: write on `memaraio/memara-dify-plugin` (for `publish-release` create + upload `.difypkg`).

Fine-grained tokens: add both repositories to the token with the permissions above.

## One-time: fork and upstream

1. Fork `https://github.com/langgenius/dify-plugins` → **`memaraio/dify-plugins`**.
2. Ephemeral clones in Docker scripts do not rely on a local `dify-plugins` checkout in this monorepo.
3. Optional local clone: `git remote add upstream https://github.com/langgenius/dify-plugins.git`. The `fork-pull-upstream` command merges `upstream/main` into the fork’s `main` (use with care).

## Docker commands

From **`packages/memara-dify-plugin/`**:

```bash
./scripts/docker-dify.sh help
./scripts/docker-dify.sh verify
./scripts/docker-dify.sh pack                              # ./out/memara-<version>.difypkg
./scripts/docker-dify.sh github-verify-pat
./scripts/docker-dify.sh github-sync          # mirror /app → public repo main
./scripts/docker-dify.sh github-tag           # push v<version> if missing
./scripts/docker-dify.sh fork-pull-upstream   # merge upstream main → fork main
./scripts/docker-dify.sh marketplace-push     # pack + bump branch on fork
./scripts/docker-dify.sh publish-release      # full pipeline (see below)
```

- Skip prompts: **`MEMARA_GITHUB_SKIP_CONFIRM=1`** or **`--yes`** where supported; **`MEMARA_PUBLISH_SKIP_CONFIRM=1`** skips the outer `publish-release` prompt.
- **`MEMARA_DIFY_PUBLISH_STRICT=1`**: require a clean git working tree under this package for `pack` / `marketplace-push` (optional guard).
- **`publish-release`** (and **`./scripts/release-publish.sh`**): `verify` → **`github-sync`** → **`github-tag`** → **`marketplace-push`** → **GitHub Release** on the host (creates the release and uploads the `.difypkg`). Requires a **clean** working tree under `packages/memara-dify-plugin` when inside the monorepo.

**CPU architecture:** the `Dockerfile` selects `dify-plugin-linux-arm64` vs `linux-amd64` from `TARGETARCH`. To force amd64:  
`docker compose -f docker-compose.dify.yml build --platform linux/amd64`.

## Marketplace PR checklist

After `./scripts/docker-dify.sh marketplace-push` (or `publish-release`):

1. Open a **pull request** from branch `bump-memara-plugin-<version>` on **`memaraio/dify-plugins`** into **`langgenius/dify-plugins`** `main`, using the [official PR template](https://github.com/langgenius/dify-plugins).
2. Meet Dify [contributor](https://docs.dify.ai/en/develop-plugin/publishing/standards/contributor-covenant-code-of-conduct) and [privacy](https://docs.dify.ai/en/develop-plugin/publishing/standards/privacy-protection-guidelines) expectations.
3. Product privacy: `PRIVACY.md` + [https://memara.io/legal](https://memara.io/legal) — update `PRIVACY.md` when tool behavior or data flows change.

## References

- [Dify CLI](https://docs.dify.ai/en/develop-plugin/getting-started/cli)
- [Package as local file](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/release-by-file)
- [Publish to Dify Marketplace](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/release-to-dify-marketplace)
- [Plugin Auto-PR](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/plugin-auto-publish-pr) — optional automation later.

## Remote debugging

Copy `.env.example` to `.env` and follow [Remote debug a plugin](https://docs.dify.ai/en/develop-plugin/features-and-specs/plugin-types/remote-debug-a-plugin). Run `pip install -r requirements.txt` and `python -m main` in the dev container or locally with Python 3.12.

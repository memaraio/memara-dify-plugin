# Maintainer guide — Memara Dify plugin

This document is for **Memara staff** and contributors who ship the plugin from the monorepo, mirror sources to the public GitHub repo, and open Dify marketplace PRs. End-user setup stays in [README.md](README.md).

## Repositories

| Repo | Role |
|------|------|
| [memaraio/memara-dify-plugin](https://github.com/memaraio/memara-dify-plugin) | Public **source mirror** + **GitHub Releases** (release **assets** are `.difypkg` binaries; **no** `.difypkg` is committed on `main` — `github-sync` excludes `out/` and `*.difypkg`). |
| [memaraio/dify-plugins](https://github.com/memaraio/dify-plugins) | **Fork** of `langgenius/dify-plugins`. **`marketplace-push`** commits the built `.difypkg` under `memaraio/<manifest name>/` on branch `bump-<name>-<version>` — **that** branch is what you PR into upstream; reviewers need the package **in that PR**, not in the source repo. |

### Where the `.difypkg` must appear

1. **Dify marketplace submission:** the file **`memaraio/<plugin-name>/<plugin-name>-<version>.difypkg`** on your **`memaraio/dify-plugins`** bump branch (created by `./scripts/docker-dify.sh marketplace-push`). This is the artifact [Dify’s marketplace flow](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/release-to-dify-marketplace) expects in the PR to `langgenius/dify-plugins`.
2. **Optional install path:** GitHub Release on `memara-dify-plugin` (from `publish-release`) also attaches the same build for “install from file” without waiting on marketplace merge.

We are **not** skipping the package for the marketplace: it is only **not** checked into the **source** tree, by design.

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
| `out/` | Generated `<manifest name>-<version>.difypkg` (gitignored; `name` from `manifest.yaml`). |

## Prerequisites

- Docker with Compose v2 (`docker compose` or `docker-compose`).
- Fork **`langgenius/dify-plugins`** → **`memaraio/dify-plugins`** (GitHub UI).
- Public repo **`memaraio/memara-dify-plugin`** (may start empty; `github-sync` seeds `main`).
- **GitHub PAT** in `packages/memara-dify-plugin/.env.github` (never commit):
  - **Contents**: read/write on `memaraio/dify-plugins` and on `memaraio/memara-dify-plugin`.
  - **Releases**: write on `memaraio/memara-dify-plugin` (for `publish-release` create + upload `.difypkg`).

Fine-grained tokens: add both repositories to the token with the permissions above.

If **`github-verify-pat`** passes but **`github-sync`** / **`publish-release`** fails with **403 Permission denied** when pushing: the PAT often has **Contents: Read** only—set **Contents: Read and write** on both repos. If **memaraio** uses **SAML SSO**, open GitHub → **Settings** → **Developer settings** → your fine-grained token → **Configure SSO** → **Authorize** for **memaraio**. Run **`./scripts/docker-dify.sh github-verify-pat`** again; it now checks REST **`permissions.push`** so read-only tokens fail early.

## One-time: fork and upstream

1. Fork `https://github.com/langgenius/dify-plugins` → **`memaraio/dify-plugins`**.
2. Ephemeral clones in Docker scripts do not rely on a local `dify-plugins` checkout in this monorepo.
3. Optional local clone: `git remote add upstream https://github.com/langgenius/dify-plugins.git`. The `fork-pull-upstream` command merges `upstream/main` into the fork’s `main` (use with care).

## Docker commands

From **`packages/memara-dify-plugin/`**:

```bash
# Optional: clone official Dify next to the monorepo and docker compose up -d (see SELF_HOSTED_DIFY.md)
bash ./scripts/bootstrap-self-hosted-dify.sh

./scripts/docker-dify.sh help
./scripts/docker-dify.sh verify
./scripts/docker-dify.sh pack                              # ./out/<name>-<version>.difypkg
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

1. Open a **pull request** from branch `bump-<manifest-name>-<version>` (e.g. `bump-memara-dify-plugin-0.1.5`) on **`memaraio/dify-plugins`** into **`langgenius/dify-plugins`** `main`, using the [official PR template](https://github.com/langgenius/dify-plugins). Copy the submission body from [MARKETPLACE_SUBMISSION.md](MARKETPLACE_SUBMISSION.md) into the PR description as required.
2. Meet Dify [contributor](https://docs.dify.ai/en/develop-plugin/publishing/standards/contributor-covenant-code-of-conduct) and [privacy](https://docs.dify.ai/en/develop-plugin/publishing/standards/privacy-protection-guidelines) expectations.
3. Product privacy: `PRIVACY.md` + [https://memara.io/legal](https://memara.io/legal) — update `PRIVACY.md` when tool behavior or data flows change.

## References

- [Dify CLI](https://docs.dify.ai/en/develop-plugin/getting-started/cli)
- [Package as local file](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/release-by-file)
- [Publish to Dify Marketplace](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/release-to-dify-marketplace)
- [Plugin Auto-PR](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/plugin-auto-publish-pr) — optional automation later.

## Remote debugging

Copy `.env.example` to `.env` and follow [Remote debug a plugin](https://docs.dify.ai/en/develop-plugin/features-and-specs/plugin-types/remote-debug-a-plugin). Run `pip install -r requirements.txt` and `python -m main` in the dev container or locally with Python 3.12.

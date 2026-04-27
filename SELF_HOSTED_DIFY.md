# Self-hosted Dify + Memara plugin

Run **Dify** on your own machine or server so you control **web**, **api**, **worker**, and **plugin_daemon**. Install Memara from a local **`.difypkg`** (no Dify Cloud marketplace detail page).

## Why self-host

Dify Cloud can return generic errors when opening or installing marketplace plugins. A self-hosted stack avoids that path for Memara: use **Plugins → Install from package file** with the artifact from this repo’s `out/` directory.

## Quick start (automated)

From the **memara** monorepo root (or any path):

```bash
bash packages/memara-dify-plugin/scripts/bootstrap-self-hosted-dify.sh
```

This script:

1. Clones [langgenius/dify](https://github.com/langgenius/dify) at tag **`DIFY_TAG`** (default `1.10.1`) into **`DIFY_SELF_HOST_DIR`**.
   - Default directory: **`<parent-of-memara-repo>/dify`**. For example, if the monorepo is `~/Workspace/memara`, the clone is `~/Workspace/dify`.
2. Runs `cp .env.example .env` in `dify/docker` only if `.env` is missing.
3. Runs `docker compose up -d` in `dify/docker`.

Overrides:

| Variable | Meaning |
|----------|---------|
| `DIFY_SELF_HOST_DIR` | Absolute path for the Dify clone |
| `DIFY_TAG` | Git tag / release (default `1.10.1`) |
| `DIFY_CLONE_URL` | Git remote (default official HTTPS URL) |

## Manual path (official docs)

Same outcome as the script, step by step:

1. [Deploy Dify with Docker Compose](https://docs.dify.ai/en/self-host/quick-start/docker-compose) (also indexed from [https://docs.dify.ai/llms.txt](https://docs.dify.ai/llms.txt)).
2. `cd dify/docker`, `cp .env.example .env`, edit as needed, `docker compose up -d`, `docker compose ps`.

## First login

1. Open **http://localhost/install** (or `http://<server-ip>/install`) and create the admin account.
2. Use **http://localhost** (or your server URL) for day-to-day access.

## Install Memara (package file)

1. Build the package from this monorepo (Docker required):

   ```bash
   cd packages/memara-dify-plugin
   ./scripts/docker-dify.sh pack
   ```

   Output: `out/memara-dify-plugin-<version>.difypkg`.

2. In self-hosted Dify: **Plugins** → **Install from package file** (wording may vary by version) → upload that `.difypkg`.

### Troubleshooting: “bad signature” / `PluginDaemonBadRequestError`

Default `dify/docker/.env` enables **LangGenius plugin signature verification**. Packages built locally with `./scripts/docker-dify.sh pack` are **not** signed like marketplace builds, so upload can fail with a signature error.

For **local `.difypkg` installs only**, set in `dify/docker/.env`:

- `FORCE_VERIFYING_SIGNATURE=false`
- `ENFORCE_LANGGENIUS_PLUGIN_SIGNATURES=false`

Then restart the stack (at least **`plugin_daemon`**). Turn verification **back on** if you later install only signed marketplace packages on a shared host.

3. Open the **Memara** tool provider: set **API base URL** (origin only, e.g. `https://api.memara.io`) and **`sk_dify_*`** from the Memara dashboard. Save runs `GET /api/v1/dify/integration/info` — the **api** / **worker** containers must reach Memara over HTTPS.

## Remote debugging (optional)

To attach the plugin dev process to **your** `plugin_daemon` instead of Cloud:

1. In Dify UI, open **remote debugging** for the plugin and copy **host:port** and the **key**.
2. In `packages/memara-dify-plugin/.env` (see `.env.example`): `INSTALL_METHOD=remote`, `REMOTE_INSTALL_URL=<host>:5003` (no `https://` prefix), `REMOTE_INSTALL_KEY=...`.
3. In the Memara dev container, run `python -m main` (see [MAINTAINER.md](MAINTAINER.md) § Remote debugging).

The machine running `python -m main` must be able to open a **TCP** connection to `plugin_daemon` (same LAN, VPN, or SSH tunnel if Dify runs on a remote host).

## Production notes

- Set public URLs and secrets in `dify/docker/.env` per [Environment variables](https://docs.dify.ai/en/self-host/configuration/environments).
- If the console and API use different subdomains, configure **cookie domain** as in Dify’s deploy notes (`COOKIE_DOMAIN`, `NEXT_PUBLIC_COOKIE_DOMAIN`).
- Put TLS in front of nginx or your reverse proxy; back up Postgres and uploads per Dify’s upgrade docs.

## Verification

- [ ] `docker compose ps` shows **api**, **web**, **plugin_daemon**, etc. up (or healthy).
- [ ] Memara plugin installed; provider save succeeds.
- [ ] A workflow or agent can call a Memara tool and get a normal response.

## Relation to this repo

- **`docker-compose.dify.yml`** here only builds **`memara-dify-dev`** for **packing** and **remote debug** of the Memara plugin — it is **not** the full Dify stack.
- Full Dify lives in a **separate clone** (default sibling folder `dify/` next to `memara/`).

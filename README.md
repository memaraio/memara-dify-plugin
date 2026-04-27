# Memara for Dify

**Memara** is long-term memory for AI: durable facts and context your agents can search, update, and reuse. This official **Dify tool plugin** connects [Dify](https://dify.ai/) workflows and agents to your Memara workspace using a dedicated API key.

Maintainers: development, marketplace PRs, and release automation are documented in [MAINTAINER.md](MAINTAINER.md).

## What you get

- **Create**, **search** (semantic), **list**, **get**, **update**, and **delete** memories from Dify tools.
- Works with your Memara **Dify integration** key (`sk_dify_*`) and Memara’s HTTP API (`/api/v1/dify`).

## Before you install

1. A Memara account and a **space** with an **API** socket.
2. In the Memara dashboard, add a **Dify** integration on that socket and copy the **`sk_dify_…`** API key.
3. Know your **Memara API base URL** (for example `https://api.memara.io`) — origin only, without `/api/v1`.

## Install the plugin

**From the Dify marketplace** (when your version is listed): install **Memara** like any other tool plugin.

**From a release package**: open [github.com/memaraio/memara-dify-plugin/releases](https://github.com/memaraio/memara-dify-plugin/releases), download the `.difypkg` for your version, then in Dify use **Plugins → Install from package file** (wording may vary slightly by Dify version).

**Self-hosted Dify**: run your own Dify stack and install Memara from a local `.difypkg` (bypasses Cloud marketplace issues). See [SELF_HOSTED_DIFY.md](SELF_HOSTED_DIFY.md) for a bootstrap script, manual deploy links, Memara install steps, and optional remote debug against your `plugin_daemon`.

Registry / marketplace updates ship a versioned `.difypkg` inside the PR to [langgenius/dify-plugins](https://github.com/langgenius/dify-plugins) (not as a file on this repo’s `main`); see [MAINTAINER.md](MAINTAINER.md).

## Configure the Memara tool provider

In Dify, open the Memara provider settings and set:

| Field | Value |
|--------|--------|
| **API base URL** | Your Memara API origin, e.g. `https://api.memara.io` |
| **API key** | Your `sk_dify_…` key (Memara treats it as a Bearer token) |

Saving runs a validation call to your integration (`GET /api/v1/dify/integration/info`).

## Tools (at a glance)

| Tool | Purpose |
|------|--------|
| Create memory | Store new memory content (and optional metadata). |
| Search memories | Semantic search over your memories. |
| List memories | Paginated list (good for dashboards and polling). |
| Get memory | Fetch one memory by id. |
| Update memory | Change fields on an existing memory. |
| Delete memory | Remove a memory by id. |

## Fair use / limits

- **List:** up to **100** items per request; `offset` must be ≥ 0.
- **Search:** up to **50** results per request.

## Polling without a webhook

To refresh on a timer, add a **Schedule** (or interval) trigger in your workflow, then call **List memories** and/or **Search memories**, passing variables such as last-seen `created_at` or a cursor from the previous run.

## Privacy and support

- **Privacy:** see [PRIVACY.md](PRIVACY.md) and [https://memara.io/legal](https://memara.io/legal).
- **Product:** [https://memara.io](https://memara.io)
- **Source and issues:** [https://github.com/memaraio/memara-dify-plugin](https://github.com/memaraio/memara-dify-plugin)

## References

- [Self-hosted Dify + Memara](SELF_HOSTED_DIFY.md)
- [Dify tool plugins](https://docs.dify.ai/en/develop-plugin/dev-guides-and-walkthroughs/tool-plugin)
- [Install a plugin from file](https://docs.dify.ai/en/develop-plugin/publishing/marketplace-listing/release-by-file)
- [Dify Docker Compose quick start](https://docs.dify.ai/en/self-host/quick-start/docker-compose)

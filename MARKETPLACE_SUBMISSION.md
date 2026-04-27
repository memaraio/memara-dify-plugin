# Dify marketplace PR — submission form

Prefilled for **Memara** (`memara-dify-plugin` id) **v0.1.5**. Copy into your PR to [langgenius/dify-plugins](https://github.com/langgenius/dify-plugins).  
If this is the **first** marketplace submission for this plugin id, swap the checks in **§2**.

---

## 1. Metadata

- **Plugin Author**: `memaraio`
- **Plugin Name**: `memara-dify-plugin` (display label: **Memara**; matches `manifest.yaml` `name` and GitHub repo slug)
- **Repository URL**: https://github.com/memaraio/memara-dify-plugin

## 2. Submission Type

- [ ] New plugin submission
- [x] Version update for existing plugin

<!-- First-time listing for this plugin id: swap the two checks above. -->

## 3. Description

This PR updates the **Memara** official **tool** plugin for Dify to **v0.1.5** (plugin id `memara-dify-plugin`; aligns marketplace path with source repo). **Memara** is long-term memory for AI: workflows and agents can **create**, **semantic search**, **list**, **get**, **update**, and **delete** memories via Memara’s HTTP API (`/api/v1/dify`), using a Memara **Dify integration** API key (`sk_dify_*`). Users set Memara **API base URL** (origin only, e.g. `https://api.memara.io`) and **API key** in the provider; saving validates with `GET /api/v1/dify/integration/info`.

**Artifact:** `memaraio/memara-dify-plugin/memara-dify-plugin-0.1.5.difypkg` on this branch.

**Source & user docs:** https://github.com/memaraio/memara-dify-plugin

## 4. Checklist

- [x] I have read and followed the Publish to Dify Marketplace guidelines
- [x] I have read and comply with the Plugin Developer Agreement
- [x] I confirm my plugin works properly on both Dify Community Edition and Cloud Version
- [x] I confirm my plugin has been thoroughly tested for completeness and functionality
- [x] My plugin brings new value to Dify

## 5. Documentation Checklist

The plugin **README** in the package (mirrored at the repository URL above) includes:

- [x] Step-by-step setup instructions
- [x] Detailed usage instructions
- [x] All required APIs and credentials are clearly listed
- [x] Connection requirements and configuration details
- [x] Link to the repository for the plugin source code

**Reference:** [README.md](README.md), [MAINTAINER.md](MAINTAINER.md), [PRIVACY.md](PRIVACY.md).

## 6. Privacy Protection Information

Based on [Dify Plugin Privacy Protection Guidelines](https://docs.dify.ai/plugins/publish-plugins/publish-to-dify-marketplace/plugin-privacy-protection-guidelines):

### Data collection

The plugin does not implement separate analytics or profiling. Data is sent **only when the operator configures the provider and invokes tools**:

| Category | What is sent |
|----------|----------------|
| **Credentials** | Memara API **base URL** and **API key** (`sk_dify_*`) — used only to authenticate to the Memara API the user configured. |
| **Tool payloads** | Memory **content**, **search queries**, **filters**, and **memory IDs** — sent to Memara when the corresponding tools run. |

Processing and storage on Memara’s side are covered by **https://memara.io/legal**. In-package disclosure: **`PRIVACY.md`** (referenced from `manifest.yaml` `privacy:`).

### Privacy policy

- [x] I confirm that I have prepared and included a privacy policy in my plugin package based on the Plugin Privacy Protection Guidelines (`PRIVACY.md`).

---

## Maintainer notes

- After `./scripts/docker-dify.sh marketplace-push`, open a PR from branch `bump-memara-dify-plugin-<version>` on **memaraio/dify-plugins** → **langgenius/dify-plugins** `main` using the [official PR template](https://github.com/langgenius/dify-plugins).
- Bump `package.json` and `manifest.yaml` (`version` + `meta.version`) together before each release; see [MAINTAINER.md](MAINTAINER.md).

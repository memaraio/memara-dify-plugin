# Memara Dify plugin — privacy

This plugin is developed by **Memara** (`memaraio` on GitHub). It is intended to call the Memara API on behalf of the workspace that configures it.

## Data processed

- **Credentials**: API keys or tokens you enter in Dify are used only to authenticate to Memara services you configure. They are not used for unrelated purposes.
- **Tool inputs and outputs**: Content you pass into tools (for example memory text or search queries) may be sent to Memara’s API when those tools are implemented and invoked.

## Tool release (0.1.5)

Tools **call the Memara HTTP API** you configure (`base_url` + `api_key`). Memory text, search queries, filters, and IDs are sent to Memara only when you invoke a tool or validate credentials. Memara’s own privacy terms apply to data at rest and processing on Memara’s side — see https://memara.io/legal .

## Policies and contact

- **Legal / privacy (product)**: https://memara.io/legal  
- **Support**: support@memara.io  

For Dify marketplace expectations, see the [Plugin Privacy Policy Guidelines](https://docs.dify.ai/en/develop-plugin/publishing/standards/privacy-protection-guidelines).

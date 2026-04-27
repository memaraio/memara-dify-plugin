from __future__ import annotations

from collections.abc import Generator
from typing import Any

from dify_plugin import Tool
from dify_plugin.entities.tool import ToolInvokeMessage

from memara_api import (
    MemaraDifyClient,
    credentials_from_mapping,
    error_payload,
    tool_credentials,
)


class MemaraListMemoriesTool(Tool):
    def _invoke(self, tool_parameters: dict[str, Any]) -> Generator[ToolInvokeMessage]:
        try:
            base, key = credentials_from_mapping(tool_credentials(self.runtime))
            client = MemaraDifyClient(base, key)
            params: list[tuple[str, str | int]] = []
            if tool_parameters.get("limit") not in (None, ""):
                params.append(("limit", int(tool_parameters["limit"])))
            if tool_parameters.get("offset") not in (None, ""):
                params.append(("offset", int(tool_parameters["offset"])))
            tags_raw = tool_parameters.get("tags")
            if tags_raw:
                for t in str(tags_raw).split(","):
                    t = t.strip()
                    if t:
                        params.append(("tags", t))
            if tool_parameters.get("source"):
                params.append(("source", str(tool_parameters["source"])))
            if tool_parameters.get("min_importance") not in (None, ""):
                params.append(("min_importance", int(tool_parameters["min_importance"])))

            out = client.get("/memories", params=params or None)
            yield self.create_json_message(out)
        except Exception as e:
            yield self.create_json_message(error_payload(e))

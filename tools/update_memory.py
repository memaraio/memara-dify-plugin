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


class MemaraUpdateMemoryTool(Tool):
    def _invoke(self, tool_parameters: dict[str, Any]) -> Generator[ToolInvokeMessage]:
        try:
            base, key = credentials_from_mapping(tool_credentials(self.runtime))
            client = MemaraDifyClient(base, key)
            mid = str(tool_parameters["memory_id"]).strip()
            body: dict[str, Any] = {}
            if tool_parameters.get("content") not in (None, ""):
                body["content"] = tool_parameters["content"]
            tags_raw = tool_parameters.get("tags")
            if tags_raw not in (None, ""):
                body["tags"] = [t.strip() for t in str(tags_raw).split(",") if t.strip()]
            for k in ("category", "importance", "source", "workflow_id", "execution_id"):
                v = tool_parameters.get(k)
                if v is not None and v != "":
                    body[k] = v
            out = client.put(f"/memories/{mid}", json_body=body)
            yield self.create_json_message(out)
        except Exception as e:
            yield self.create_json_message(error_payload(e))

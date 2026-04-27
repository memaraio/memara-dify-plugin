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


class MemaraDeleteMemoryTool(Tool):
    def _invoke(self, tool_parameters: dict[str, Any]) -> Generator[ToolInvokeMessage]:
        try:
            base, key = credentials_from_mapping(tool_credentials(self.runtime))
            client = MemaraDifyClient(base, key)
            mid = str(tool_parameters["memory_id"]).strip()
            out = client.delete(f"/memories/{mid}")
            yield self.create_json_message(out)
        except Exception as e:
            yield self.create_json_message(error_payload(e))

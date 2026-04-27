from __future__ import annotations

import json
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


class MemaraSearchMemoriesTool(Tool):
    def _invoke(self, tool_parameters: dict[str, Any]) -> Generator[ToolInvokeMessage]:
        try:
            base, key = credentials_from_mapping(tool_credentials(self.runtime))
            client = MemaraDifyClient(base, key)
            body: dict[str, Any] = {"query": tool_parameters["query"]}
            lim = tool_parameters.get("limit")
            if lim is not None and lim != "":
                body["limit"] = int(lim)
            wf = tool_parameters.get("workflow_id")
            if wf:
                body["workflow_id"] = wf
            fj = tool_parameters.get("filters_json")
            if fj:
                body["filters"] = json.loads(str(fj))
            out = client.post("/search", json_body=body)
            yield self.create_json_message(out)
        except Exception as e:
            yield self.create_json_message(error_payload(e))

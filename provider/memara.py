from __future__ import annotations

from typing import Any

from dify_plugin import ToolProvider
from dify_plugin.errors.tool import ToolProviderCredentialValidationError

from memara_api import MemaraDifyApiError, credentials_from_mapping, validate_credentials


class MemaraProvider(ToolProvider):
    def _validate_credentials(self, credentials: dict[str, Any]) -> None:
        try:
            base, key = credentials_from_mapping(credentials)
            validate_credentials(base, key)
        except MemaraDifyApiError as e:
            raise ToolProviderCredentialValidationError(
                f"Memara API returned {e.status_code}: {e.body!s}"
            ) from e
        except Exception as e:
            raise ToolProviderCredentialValidationError(str(e)) from e

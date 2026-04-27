"""Read fields from package.json for shell scripts (no third-party deps)."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path


def owner_repo(pkg: dict) -> str:
    url = (pkg.get("repository") or {}).get("url") or ""
    m = re.search(r"github\.com[/:]([^/]+)/([^/]+?)(?:\.git)?\s*$", url, re.I)
    if not m:
        raise SystemExit("package.json: missing or invalid repository.url")
    return f"{m.group(1)}/{m.group(2)}"


def main() -> None:
    if len(sys.argv) < 3:
        print("usage: package_json.py <path-to-package.json> owner_repo|version", file=sys.stderr)
        raise SystemExit(2)
    path = Path(sys.argv[1])
    field = sys.argv[2]
    pkg = json.loads(path.read_text(encoding="utf-8"))
    if field == "owner_repo":
        sys.stdout.write(owner_repo(pkg) + "\n")
    elif field == "version":
        v = pkg.get("version")
        if not v:
            raise SystemExit("package.json: missing version")
        sys.stdout.write(str(v) + "\n")
    else:
        raise SystemExit(f"unknown field: {field}")


if __name__ == "__main__":
    main()

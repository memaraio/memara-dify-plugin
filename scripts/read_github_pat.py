"""Read a one-line GitHub PAT from a file (same trimming rules as memara-n8n docker scripts)."""
from __future__ import annotations

import sys
from pathlib import Path


def main() -> None:
    path = Path(sys.argv[1])
    t = path.read_text(encoding="utf-8").strip()
    if "=" in t and not t.startswith(("ghp_", "github_pat_")):
        t = t.split("=", 1)[1].strip()
    t = t.strip().strip('"').strip("'")
    if not t:
        raise SystemExit(1)
    sys.stdout.write(t)


if __name__ == "__main__":
    main()

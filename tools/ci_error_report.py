"""Put the errors of a failed CI step where everyone can read them.

Raw GitHub Actions logs need a login, but annotations and the job summary are
shown on the public run page. Usage (in a step with `if: failure()`):

    python3 tools/ci_error_report.py ci-logs

Every step writes its output to ci-logs/<n>-<name>.txt (via tee); this script
takes the newest log, i.e. the step that failed, and reports its error lines
as annotations plus the last 80 lines in the job summary.
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ERROR_PATTERNS = re.compile(
    r"(error\s+•|\berror:|Error:|\bERROR\b|FAILURE:|What went wrong|^e: |Exception|"
    r"\.dart:\d+:\d+|Execution failed|Could not|unresolved reference|Because .* depends on)",
    re.IGNORECASE,
)


def escape(text: str) -> str:
    return text.replace("%", "%25").replace("\r", "").replace("\n", "%0A")


def report(log_dir: Path, summary_path: str | None) -> list[str]:
    logs = sorted(log_dir.glob("*.txt"), key=lambda p: p.stat().st_mtime)
    if not logs:
        return ["::error title=CI::No step log found (the failure happened before the build)."]
    log = logs[-1]
    lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
    errors = [line.strip() for line in lines if ERROR_PATTERNS.search(line)]
    out = [f"::error title={log.stem} ({i + 1})::{escape(line[:900])}" for i, line in
           enumerate(dict.fromkeys(errors).keys()) if i < 9]  # fmt: skip
    tail = "\n".join(lines[-40:])
    out.append(f"::error title={log.stem} (last 40 lines)::{escape(tail[-3500:])}")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as f:
            f.write(f"## Failed step: `{log.stem}`\n\n```text\n")
            f.write("\n".join(lines[-80:]))
            f.write("\n```\n")
    return out


def main() -> int:
    log_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "ci-logs")
    for line in report(log_dir, os.environ.get("GITHUB_STEP_SUMMARY")):
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())

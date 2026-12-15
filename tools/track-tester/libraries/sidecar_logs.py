"""Robot keyword that shows what the Dapr sidecars said when a multi-app demo didn't get ready.

`dapr run -f .` writes each app's output to the console, but each sidecar's (daprd's) output only
to a file: `<app dir>/.dapr/logs/<app id>_daprd_<timestamp>.log`. When a sidecar fails to start,
the console shows only the app retrying a closed port, and the sidecar's own error is in that
file. Every start of the demo adds a new file, so `since` (the time the demo was started) picks
out this start's files.
"""
from pathlib import Path

ROBOT_LIBRARY_SCOPE = "GLOBAL"


def sidecar_log_tails(demo_dir, since, lines=40):
    """Return the last `lines` lines of every sidecar log under `demo_dir` written since `since`."""
    root = Path(demo_dir)
    logs = sorted(
        p for p in root.glob("**/.dapr/logs/*_daprd_*.log") if p.stat().st_mtime >= float(since)
    )
    if not logs:
        return f"No sidecar log under {demo_dir} since the demo started."
    parts = []
    for log in logs:
        tail = log.read_text(encoding="utf-8", errors="replace").splitlines()[-int(lines):]
        parts.append(f"--- {log.relative_to(root)}\n" + "\n".join(tail))
    return "\n".join(parts)

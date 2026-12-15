#!/usr/bin/env python3
"""Delete ci-durable-agents-* Diagrid projects leaked by a dead CI runner.

test-durable-agents.yml creates one project per framework leg, `ci-durable-agents-<run id>-
<framework>`, and its teardown deletes that one project by its exact name. The teardown cannot run
when the runner itself dies, and then the project stays behind in Diagrid's internal org -- an org
shared with colleagues, with a project cap. This sweeper, run by
.github/workflows/sweep-durable-agents-projects.yml, is the ONLY place a pattern delete is allowed.

A project is deleted only when all of these hold:

- its name matches the pattern in durable-agents-project-pattern.txt, the same file the setup
  script's teardown reads;
- the GitHub run named in it has finished (a run GitHub has never heard of counts as finished:
  a local run puts the shell's PID where the run ID goes; any other error from GitHub means keep);
- it is at least MIN_AGE old;
- no more than CAP projects qualify. More than that points at something wrong -- a broken pattern,
  a misread list -- so the sweeper deletes nothing and fails, and a human looks first.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from collections.abc import Callable
from dataclasses import dataclass, replace
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Literal

MIN_AGE = timedelta(hours=2)
CAP = 10
PATTERN_FILE = Path(__file__).resolve().parent / "durable-agents-project-pattern.txt"
PREFIX = "ci-durable-agents-"

RunStatus = Literal["finished", "running", "unknown"]


@dataclass(frozen=True)
class Project:
    name: str
    created_at: datetime


@dataclass(frozen=True)
class Decision:
    project: Project
    run_status: RunStatus
    age: timedelta
    delete: bool
    reason: str


class SweepRefused(Exception):
    """More projects qualified than CAP allows, so nothing is deleted."""


def load_pattern(path: Path = PATTERN_FILE) -> re.Pattern:
    return re.compile(path.read_text().strip())


def parse_projects(list_json: str) -> list[Project]:
    """Every project in `diagrid project list -o json` output.

    `metadata.createdAt` carries no timezone ("2026-12-09 12:09:33"); it is read as UTC.
    """
    data = json.loads(list_json)
    items = data.get("items") if isinstance(data, dict) else None
    if not isinstance(items, list):
        raise ValueError("project list output has no 'items' list")
    return [
        Project(
            item["metadata"]["name"],
            datetime.strptime(item["metadata"]["createdAt"], "%Y-%m-%d %H:%M:%S").replace(tzinfo=UTC),
        )
        for item in items
    ]


def run_id_of(name: str) -> str:
    return name[len(PREFIX):].split("-", 1)[0]


def format_age(age: timedelta) -> str:
    minutes = int(age.total_seconds() // 60)
    return f"{minutes // 60}h {minutes % 60:02d}m"


def decide(
    projects: list[Project],
    run_status: Callable[[str], RunStatus],
    now: datetime,
    pattern: re.Pattern,
) -> list[Decision]:
    """One Decision per project whose name matches the pattern, sorted by name.

    run_status is never asked about a project that does not match.
    """
    out = []
    for p in sorted(projects, key=lambda p: p.name):
        if not pattern.fullmatch(p.name):
            continue
        age = now - p.created_at
        status = run_status(run_id_of(p.name))
        if status == "running":
            delete, reason = False, "run still running"
        elif status == "unknown":
            delete, reason = False, "could not read run status"
        elif age < MIN_AGE:
            delete, reason = False, "younger than 2h"
        else:
            delete, reason = True, f"finished, {format_age(age)} old"
        out.append(Decision(p, status, age, delete, reason))
    return out


def check_cap(decisions: list[Decision]) -> None:
    n = sum(d.delete for d in decisions)
    if n > CAP:
        raise SweepRefused(f"{n} projects qualify for deletion, more than the cap of {CAP}: deleting none")


# --- the CLIs ------------------------------------------------------------------------------
#
# Every function that runs a command takes `runner` (subprocess.run's signature), so the tests can
# stand in for `diagrid` and `gh` without either being installed. main() passes `_runner`.


def _run(runner, args: list[str]) -> subprocess.CompletedProcess:
    return runner(args, capture_output=True, text=True)


def run_status_from_github(run_id: str, repo: str, runner=subprocess.run) -> RunStatus:
    """`finished` for a completed run, or for one GitHub has never heard of (HTTP 404); `running`
    for any other status; `unknown` when GitHub could not be asked, which means keep."""
    result = _run(runner, ["gh", "api", f"repos/{repo}/actions/runs/{run_id}", "--jq", ".status"])
    if result.returncode != 0:
        return "finished" if "HTTP 404" in result.stderr else "unknown"
    return "finished" if result.stdout.strip() == "completed" else "running"


def list_projects(runner=subprocess.run) -> str:
    result = _run(runner, ["diagrid", "project", "list", "-o", "json"])
    if result.returncode != 0:
        raise RuntimeError(f"diagrid project list failed: {result.stderr.strip()}")
    return result.stdout


def delete_project(name: str, pattern: re.Pattern, runner=subprocess.run) -> bool:
    """Delete exactly one project, by its exact name, and only one whose name matches."""
    if not pattern.fullmatch(name):
        raise ValueError(f"refusing to delete {name!r}: it does not match {pattern.pattern}")
    return _run(runner, ["diagrid", "project", "delete", name, "--yes", "--wait"]).returncode == 0


# --- reporting -----------------------------------------------------------------------------


def render_summary(decisions: list[Decision], dry_run: bool, failed: frozenset[str] = frozenset()) -> str:
    title = "## Leaked ci-durable-agents-* projects" + (" (dry run)" if dry_run else "")
    if not decisions:
        return f"{title}\n\nNo ci-durable-agents-* projects found.\n"
    rows = [title, "", "| Project | Age | Run | Action |", "| --- | --- | --- | --- |"]
    for d in decisions:
        if not d.delete:
            action = f"kept: {d.reason}"
        elif dry_run:
            action = "would delete"
        else:
            action = "delete failed" if d.project.name in failed else "deleted"
        rows.append(f"| {d.project.name} | {format_age(d.age)} | {d.run_status} | {action} |")
    return "\n".join(rows) + "\n"


def _write_summary(text: str) -> None:
    print(text)
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write(text)


# --- entry point ---------------------------------------------------------------------------

_runner = subprocess.run


def _now() -> datetime:
    return datetime.now(UTC)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--repo", required=True, help="owner/name of the repo whose runs named the projects")
    parser.add_argument("--dry-run", action="store_true", help="report what would be deleted, delete nothing")
    args = parser.parse_args(argv)

    pattern = load_pattern()
    try:
        projects = parse_projects(list_projects(runner=_runner))
    except (RuntimeError, ValueError, KeyError) as e:
        print(f"::error::could not list projects, so nothing was deleted: {e}")
        return 1

    def run_status(run_id: str) -> RunStatus:
        return run_status_from_github(run_id, args.repo, runner=_runner)

    decisions = decide(projects, run_status, _now(), pattern)
    try:
        check_cap(decisions)
    except SweepRefused as e:
        _write_summary(render_summary(decisions, dry_run=True))
        print(f"::error::{e}")
        return 1

    failed = []
    if not args.dry_run:
        for i, d in enumerate(decisions):
            if not d.delete:
                continue
            # Each delete waits for the one before it, so minutes can pass between the first status
            # read and this one. Ask again, so a run that was re-run in the meantime keeps its project.
            if run_status(run_id_of(d.project.name)) != "finished":
                decisions[i] = replace(d, delete=False, reason="run no longer finished")
                continue
            if delete_project(d.project.name, pattern, runner=_runner):
                print(f"::warning::deleted leaked project {d.project.name} (run {run_id_of(d.project.name)})")
            else:
                failed.append(d.project.name)
                print(f"::error::could not delete {d.project.name}")

    _write_summary(render_summary(decisions, args.dry_run, frozenset(failed)))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

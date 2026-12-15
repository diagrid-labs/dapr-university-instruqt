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

import json
import re
from collections.abc import Callable
from dataclasses import dataclass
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

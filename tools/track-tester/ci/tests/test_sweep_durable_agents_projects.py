"""The scheduled sweeper for ci-durable-agents-* projects leaked by a dead CI runner.

The org these projects live in is shared with colleagues, so most of these tests are about what
the sweeper must NOT delete.
"""

import json
from datetime import UTC, datetime, timedelta

import pytest

import sweep_durable_agents_projects as sweep
from sweep_durable_agents_projects import Decision, Project, SweepRefused

NOW = datetime(2026, 12, 15, 12, 0, tzinfo=UTC)
PATTERN = sweep.load_pattern()


def project(name, age):
    return Project(name, NOW - age)


def status_of(mapping):
    """A run_status stub that records which run IDs it was asked about."""
    asked = []

    def run_status(run_id):
        asked.append(run_id)
        return mapping.get(run_id, "finished")

    run_status.asked = asked
    return run_status


def only(decisions):
    assert len(decisions) == 1
    return decisions[0]


# --- parse_projects ------------------------------------------------------------------------


def test_parse_reads_name_and_utc_created_at():
    payload = json.dumps({"items": [{"metadata": {"name": "p", "createdAt": "2026-12-09 12:09:33"}}]})
    assert sweep.parse_projects(payload) == [Project("p", datetime(2026, 12, 9, 12, 9, 33, tzinfo=UTC))]


def test_parse_rejects_json_without_items():
    with pytest.raises(ValueError):
        sweep.parse_projects("{}")


# --- decide --------------------------------------------------------------------------------


def test_deletes_finished_run_older_than_two_hours():
    d = only(sweep.decide([project("ci-durable-agents-1-crewai", timedelta(hours=2, minutes=1))], status_of({}), NOW, PATTERN))
    assert d.delete is True
    assert d.run_status == "finished"


def test_keeps_finished_run_younger_than_two_hours():
    d = only(sweep.decide([project("ci-durable-agents-1-crewai", timedelta(hours=1, minutes=59))], status_of({}), NOW, PATTERN))
    assert d.delete is False
    assert "2h" in d.reason


def test_exactly_two_hours_is_old_enough():
    d = only(sweep.decide([project("ci-durable-agents-1-crewai", timedelta(hours=2))], status_of({}), NOW, PATTERN))
    assert d.delete is True


def test_keeps_running_run_even_when_old():
    d = only(sweep.decide([project("ci-durable-agents-7-strands", timedelta(hours=30))], status_of({"7": "running"}), NOW, PATTERN))
    assert d.delete is False
    assert d.run_status == "running"


def test_keeps_when_run_status_unknown():
    d = only(sweep.decide([project("ci-durable-agents-7-strands", timedelta(hours=30))], status_of({"7": "unknown"}), NOW, PATTERN))
    assert d.delete is False
    assert d.run_status == "unknown"


def test_ignores_lookalike_names():
    names = [
        "ci-durable-agents-123-crewai-old",
        "ci-durable-agents-abc-crewai",
        "xci-durable-agents-1-crewai",
        "ci-durable-agents-1-dotnet",
        "meridian-repair",
    ]
    run_status = status_of({})
    assert sweep.decide([project(n, timedelta(days=3)) for n in names], run_status, NOW, PATTERN) == []
    assert run_status.asked == []


def test_decisions_are_sorted_by_name():
    names = ["ci-durable-agents-2-strands", "ci-durable-agents-1-crewai"]
    decisions = sweep.decide([project(n, timedelta(hours=3)) for n in names], status_of({}), NOW, PATTERN)
    assert [d.project.name for d in decisions] == sorted(names)


def test_run_id_of_takes_the_digits():
    assert sweep.run_id_of("ci-durable-agents-48033652610-langgraph") == "48033652610"


# --- check_cap -----------------------------------------------------------------------------


def decisions(n_delete, n_keep=0):
    out = []
    for i in range(n_delete + n_keep):
        out.append(Decision(project(f"ci-durable-agents-{i}-crewai", timedelta(hours=3)), "finished", timedelta(hours=3), i < n_delete, "r"))
    return out


def test_cap_allows_ten_deletions():
    sweep.check_cap(decisions(10))


def test_cap_refuses_eleven_deletions():
    with pytest.raises(SweepRefused):
        sweep.check_cap(decisions(11))


def test_cap_ignores_kept_projects():
    sweep.check_cap(decisions(10, n_keep=5))

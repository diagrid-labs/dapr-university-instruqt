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


# --- the CLI adapters ----------------------------------------------------------------------

import subprocess  # noqa: E402

REPO = "diagrid-labs/dapr-university-instruqt"


def done(args, rc=0, stdout="", stderr=""):
    return subprocess.CompletedProcess(args, rc, stdout, stderr)


def gh_returns(rc=0, stdout="", stderr=""):
    return lambda args, **kw: done(args, rc, stdout, stderr)


def test_run_status_completed_is_finished():
    assert sweep.run_status_from_github("1", REPO, runner=gh_returns(stdout="completed\n")) == "finished"


def test_run_status_in_progress_is_running():
    assert sweep.run_status_from_github("1", REPO, runner=gh_returns(stdout="in_progress\n")) == "running"


def test_run_status_queued_is_running():
    assert sweep.run_status_from_github("1", REPO, runner=gh_returns(stdout="queued\n")) == "running"


def test_run_status_404_is_finished():
    runner = gh_returns(rc=1, stderr="gh: Not Found (HTTP 404)")
    assert sweep.run_status_from_github("1", REPO, runner=runner) == "finished"


def test_run_status_error_is_unknown():
    runner = gh_returns(rc=1, stderr="gh: Bad Gateway (HTTP 502)")
    assert sweep.run_status_from_github("1", REPO, runner=runner) == "unknown"


def test_run_status_asks_this_repo_for_that_run():
    seen = []
    sweep.run_status_from_github("48033652610", REPO, runner=lambda a, **kw: seen.append(a) or done(a, stdout="completed"))
    assert seen == [["gh", "api", f"repos/{REPO}/actions/runs/48033652610", "--jq", ".status"]]


def test_delete_refuses_a_name_outside_the_pattern():
    seen = []
    with pytest.raises(ValueError):
        sweep.delete_project("meridian-repair", PATTERN, runner=lambda a, **kw: seen.append(a) or done(a))
    assert seen == []


def test_delete_passes_exactly_one_name():
    seen = []
    assert sweep.delete_project("ci-durable-agents-1-crewai", PATTERN, runner=lambda a, **kw: seen.append(a) or done(a)) is True
    assert seen == [["diagrid", "project", "delete", "ci-durable-agents-1-crewai", "--yes", "--wait"]]


def test_delete_reports_a_failed_delete():
    assert sweep.delete_project("ci-durable-agents-1-crewai", PATTERN, runner=gh_returns(rc=1)) is False


def test_list_projects_raises_on_failure():
    with pytest.raises(RuntimeError):
        sweep.list_projects(runner=gh_returns(rc=1, stderr="not logged in"))


# --- main ----------------------------------------------------------------------------------


def listing(*name_age_pairs):
    items = [
        {"metadata": {"name": n, "createdAt": (NOW - age).strftime("%Y-%m-%d %H:%M:%S")}}
        for n, age in name_age_pairs
    ]
    return json.dumps({"items": items})


class FakeCLI:
    """Stands in for both `diagrid` and `gh`, and records every call."""

    def __init__(self, list_json="", list_rc=0, run_statuses=None, delete_rc=0):
        self.list_json, self.list_rc = list_json, list_rc
        self.run_statuses = run_statuses or {}
        self.delete_rc = delete_rc
        self.calls = []

    def __call__(self, args, **kw):
        self.calls.append(args)
        if args[:3] == ["diagrid", "project", "list"]:
            return done(args, self.list_rc, self.list_json, "" if self.list_rc == 0 else "boom")
        if args[:3] == ["diagrid", "project", "delete"]:
            return done(args, self.delete_rc)
        if args[:2] == ["gh", "api"]:
            run_id = args[2].rsplit("/", 1)[1]
            return done(args, stdout=self.run_statuses.get(run_id, "completed") + "\n")
        raise AssertionError(f"unexpected command {args}")

    @property
    def deletes(self):
        return [a[3] for a in self.calls if a[:3] == ["diagrid", "project", "delete"]]


@pytest.fixture
def cli(monkeypatch, tmp_path):
    def install(fake):
        monkeypatch.setattr(sweep, "_runner", fake)
        monkeypatch.setattr(sweep, "_now", lambda: NOW)
        monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
        return fake

    return install


def test_main_dry_run_deletes_nothing(cli, capsys):
    fake = cli(FakeCLI(listing(("ci-durable-agents-1-crewai", timedelta(hours=5)))))
    assert sweep.main(["--repo", REPO, "--dry-run"]) == 0
    assert fake.deletes == []
    assert "would delete" in capsys.readouterr().out


def test_main_deletes_and_warns(cli, capsys):
    fake = cli(FakeCLI(
        listing(("ci-durable-agents-1-crewai", timedelta(hours=5)), ("ci-durable-agents-2-strands", timedelta(hours=5))),
        run_statuses={"2": "in_progress"},
    ))
    assert sweep.main(["--repo", REPO]) == 0
    assert fake.deletes == ["ci-durable-agents-1-crewai"]
    assert "::warning::deleted leaked project ci-durable-agents-1-crewai (run 1)" in capsys.readouterr().out


def test_main_leaves_other_projects_alone(cli):
    fake = cli(FakeCLI(listing(("meridian-repair", timedelta(days=9)), ("ci-durable-agents-1-crewai", timedelta(hours=5)))))
    assert sweep.main(["--repo", REPO]) == 0
    assert fake.deletes == ["ci-durable-agents-1-crewai"]


def test_main_fails_when_list_fails(cli):
    fake = cli(FakeCLI(list_rc=1))
    assert sweep.main(["--repo", REPO]) == 1
    assert fake.deletes == []


def test_main_fails_when_list_is_not_json(cli):
    fake = cli(FakeCLI("Error: something went wrong"))
    assert sweep.main(["--repo", REPO]) == 1
    assert fake.deletes == []


def test_main_fails_when_a_delete_fails(cli):
    fake = cli(FakeCLI(
        listing(("ci-durable-agents-1-crewai", timedelta(hours=5)), ("ci-durable-agents-2-crewai", timedelta(hours=5))),
        delete_rc=1,
    ))
    assert sweep.main(["--repo", REPO]) == 1
    assert fake.deletes == ["ci-durable-agents-1-crewai", "ci-durable-agents-2-crewai"]


def test_main_refuses_over_cap(cli):
    fake = cli(FakeCLI(listing(*[(f"ci-durable-agents-{i}-crewai", timedelta(hours=5)) for i in range(11)])))
    assert sweep.main(["--repo", REPO]) == 1
    assert fake.deletes == []


def test_main_with_nothing_to_sweep(cli, capsys):
    cli(FakeCLI(listing(("meridian-repair", timedelta(days=1)))))
    assert sweep.main(["--repo", REPO]) == 0
    assert "No ci-durable-agents-* projects found." in capsys.readouterr().out


def test_summary_written_to_step_summary_file(cli, monkeypatch, tmp_path):
    cli(FakeCLI(listing(("ci-durable-agents-1-crewai", timedelta(minutes=30)))))
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    assert sweep.main(["--repo", REPO]) == 0
    text = summary.read_text()
    assert "| ci-durable-agents-1-crewai |" in text
    assert "kept: younger than 2h" in text


def test_summary_shows_a_failed_delete_as_failed(cli, capsys):
    cli(FakeCLI(listing(("ci-durable-agents-1-crewai", timedelta(hours=5))), delete_rc=1))
    assert sweep.main(["--repo", REPO]) == 1
    out = capsys.readouterr().out
    assert "| delete failed |" in out
    assert "| deleted |" not in out


def test_main_fails_when_a_project_has_no_created_at(cli):
    fake = cli(FakeCLI(json.dumps({"items": [{"metadata": {"name": "ci-durable-agents-1-crewai"}}]})))
    assert sweep.main(["--repo", REPO]) == 1
    assert fake.deletes == []


class RunStartsAgain(FakeCLI):
    """Run 1 reads `completed` the first time it is asked about, and `in_progress` after that."""

    def __call__(self, args, **kw):
        if args[:2] == ["gh", "api"] and args[2].endswith("/1"):
            self.calls.append(args)
            first = sum(1 for a in self.calls if a[:2] == ["gh", "api"] and a[2].endswith("/1")) == 1
            return done(args, stdout="completed\n" if first else "in_progress\n")
        return super().__call__(args, **kw)


def test_main_rechecks_the_run_right_before_deleting(cli, capsys):
    fake = cli(RunStartsAgain(listing(("ci-durable-agents-1-crewai", timedelta(hours=5)))))
    assert sweep.main(["--repo", REPO]) == 0
    assert fake.deletes == []
    assert "kept: run no longer finished" in capsys.readouterr().out

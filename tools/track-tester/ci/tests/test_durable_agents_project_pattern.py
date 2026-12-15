"""The ci-durable-agents-* project-name pattern lives in one file.

setup-durable-agents.sh (create and teardown) and sweep_durable_agents_projects.py (the
scheduled sweeper) both read it, so the shape the teardown deletes and the shape the sweeper
deletes cannot drift apart.
"""

import os
import subprocess
from pathlib import Path

CI = Path(__file__).resolve().parents[1]
PATTERN_FILE = CI / "durable-agents-project-pattern.txt"
SETUP = CI / "setup-durable-agents.sh"


def test_pattern_file_holds_the_ci_name_shape():
    assert PATTERN_FILE.read_text().strip() == r"^ci-durable-agents-[0-9]+-(crewai|langgraph|strands)$"


def test_setup_script_reads_the_pattern_file_and_has_no_inline_copy():
    text = SETUP.read_text()
    assert "durable-agents-project-pattern.txt" in text
    assert "PROJECT_RE='^ci-durable-agents" not in text


def test_setup_teardown_still_refuses_a_foreign_name(tmp_path):
    calls = tmp_path / "calls"
    stub = tmp_path / "diagrid"
    stub.write_text(f'#!/usr/bin/env bash\necho "$@" >> "{calls}"\n')
    stub.chmod(0o755)
    env = {
        **os.environ,
        "PATH": f"{tmp_path}{os.pathsep}{os.environ['PATH']}",
        "DURABLE_AGENTS_CI_PROJECT": "someone-elses-project",
    }

    result = subprocess.run(["bash", str(SETUP), "teardown"], env=env, capture_output=True, text=True)

    assert result.returncode == 1
    assert "refusing to delete 'someone-elses-project'" in result.stderr
    assert not calls.exists()

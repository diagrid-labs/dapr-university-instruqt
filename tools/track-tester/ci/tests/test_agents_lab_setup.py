"""dapr-agents/scripts/lab-setup.sh is the lab's whole startup script: the module inlines it after
its shared setup, in one strict-mode subshell. `template_file` renders the one {{OPENAI_API_KEY}}
placeholder from the Instruqt team secret. It writes secrets.json and starts the demo pre-build."""
import json
import os
import re
import subprocess
import time
from pathlib import Path

LAB = Path(__file__).resolve().parents[4] / "dapr-agents"
SETUP = LAB / "scripts" / "lab-setup.sh"
DEMOS = [
    ("demo1-llm-client", ["llm-client"]),
    ("demo2-durable-agent-http", ["durable-agent"]),
    ("demo3-durable-agent-pubsub", ["durable-agent-subscriber"]),
    ("demo4-workflow-llm", ["workflow-llms"]),
    ("demo5-workflow-agents", ["triage-agent", "expert-agent", "workflow"]),
]
FAKE_KEY = "sk-test_FAKE-key0123456789abcdef"


def _startup(tmp_path, key):
    script = tmp_path / "startup.sh"
    rendered = SETUP.read_text().replace("{{OPENAI_API_KEY}}", key)
    script.write_text(
        "set -euo pipefail\n(\nlog() { echo \"log: $*\"; }\ndie() { echo \"$*\" >&2; exit 1; }\n"
        f"{rendered}\n)\n"
    )
    return script


def _src(tmp_path):
    src = tmp_path / "src"
    for demo, apps in DEMOS:
        for app in apps:
            (src / "agents" / "python" / demo / app).mkdir(parents=True)
            (src / "agents" / "python" / demo / app / "pyproject.toml").write_text("")
    return src


def _run(tmp_path, key, wait=True):
    src = _src(tmp_path)
    bindir = tmp_path / "bin"
    bindir.mkdir(exist_ok=True)
    calls = tmp_path / "calls"
    calls.touch()
    stub = bindir / "uv"
    stub.write_text(f'#!/bin/sh\necho "$(pwd) uv $*" >> "{calls}"\n')
    stub.chmod(0o755)
    log = tmp_path / "prebuild.log"
    marker = tmp_path / "state" / "openai-key-missing"
    env = {**os.environ, "PATH": f"{bindir}:{os.environ['PATH']}", "TRACKS_SRC_DIR": str(src),
           "LAB_PREBUILD_LOG": str(log), "LAB_OPENAI_KEY_MARKER": str(marker)}
    r = subprocess.run(["bash", str(_startup(tmp_path, key))], capture_output=True, text=True, env=env, timeout=60)
    deadline = time.monotonic() + 10  # the pre-build runs in the background
    while wait and time.monotonic() < deadline and "prebuild done" not in log.read_text():
        time.sleep(0.1)
    return r, src, calls, log, marker


def test_lab_startup_script_is_lab_setup():
    hcl = " ".join((LAB / "versions.hcl").read_text().split())
    assert 'lab_startup_script = template_file("scripts/lab-setup.sh"' in hcl
    assert "OPENAI_API_KEY = resource.secret.openai_api_key.value" in hcl
    assert 'reference = "OPENAI_API_KEY"' in hcl
    assert 'editor_folder = "agents/python"' in hcl


def test_only_one_placeholder():
    text = SETUP.read_text()
    assert text.count("{{OPENAI_API_KEY}}") == 1
    assert re.findall(r"\{\{.*?\}\}", text) == ["{{OPENAI_API_KEY}}"]
    assert text.count("{{") == 1


def test_lab_setup_writes_secrets_json(tmp_path):
    r, src, _, _, marker = _run(tmp_path, FAKE_KEY)
    assert r.returncode == 0, r.stderr
    secrets = src / "agents" / "python" / "secrets.json"
    assert json.loads(secrets.read_text()) == {"openai-api-key": FAKE_KEY}
    assert not marker.exists()


def test_lab_setup_never_prints_key(tmp_path):
    r, _, _, log, _ = _run(tmp_path, FAKE_KEY)
    assert r.returncode == 0, r.stderr
    assert FAKE_KEY not in r.stdout + r.stderr + log.read_text()
    assert "set -x" not in SETUP.read_text().replace("set +x", "")


def test_lab_setup_without_key_leaves_marker(tmp_path):
    r, src, _, _, marker = _run(tmp_path, "")
    assert r.returncode == 0, r.stderr
    assert marker.exists()
    assert not (src / "agents" / "python" / "secrets.json").exists()
    assert "OPENAI_API_KEY" in r.stdout + r.stderr  # a warning is logged


def test_lab_setup_prebuilds_every_app(tmp_path):
    r, src, calls, _, _ = _run(tmp_path, FAKE_KEY)
    assert r.returncode == 0, r.stderr
    lines = calls.read_text().splitlines()
    expected = [f"{src}/agents/python/{demo}/{app} uv sync" for demo, apps in DEMOS for app in apps]
    assert sorted(lines) == sorted(expected), lines
    assert lines[0] == f"{src}/agents/python/demo1-llm-client/llm-client uv sync"


def test_lab_setup_fails_without_the_agents_folder(tmp_path):
    script = _startup(tmp_path, FAKE_KEY)
    env = {**os.environ, "TRACKS_SRC_DIR": str(tmp_path / "missing"),
           "LAB_PREBUILD_LOG": str(tmp_path / "prebuild.log")}
    r = subprocess.run(["bash", str(script)], capture_output=True, text=True, env=env, timeout=60)
    assert r.returncode != 0
    assert "agents/python not found" in r.stderr

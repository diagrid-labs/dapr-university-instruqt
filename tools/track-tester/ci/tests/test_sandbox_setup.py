"""Tests for modules/dapr-sandbox/scripts/sandbox-setup.sh, run against stubbed executables."""

import os
import subprocess
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[4]
SCRIPT = REPO / "modules" / "dapr-sandbox" / "scripts" / "sandbox-setup.sh"
MAIN_HCL = REPO / "modules" / "dapr-sandbox" / "main.hcl"

URL = "https://example.test/demo.git"
REF = "abc123"
FOLDER = "pubsub"

STUBS = [
    "docker", "getent", "curl", "git", "code-server", "diagrid-dev-dashboard",
    "dapr", "systemctl", "systemd-run", "ip",
]


def make_env(tmp_path, **overrides):
    bindir = tmp_path / "bin"
    bindir.mkdir()
    calls = tmp_path / "calls"
    calls.touch()
    for name in STUBS:
        stub = bindir / name
        stub.write_text(
            '#!/bin/sh\n'
            f'echo "{name} $*" >> "{calls}"\n'
            f'if [ "{name}" = docker ] && [ "$1" = ps ]; then echo "$STUB_DOCKER_PS"; fi\n'
            "exit 0\n"
        )
        stub.chmod(0o755)
    timeout = bindir / "timeout"  # run the wrapped command, like coreutils timeout
    timeout.write_text('#!/bin/sh\nshift\nexec "$@"\n')
    timeout.chmod(0o755)
    env = {
        "PATH": f"{bindir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "LAB_SETUP_LOG": str(tmp_path / "log"),
        "LAB_RESOLV_CONF": str(tmp_path / "resolv.conf"),
        "LAB_DOCKER_DAEMON_JSON": str(tmp_path / "daemon.json"),
        "LAB_CODE_SERVER_LOG": str(tmp_path / "code-server.log"),
        "LAB_DEV_DASHBOARD_LOG": str(tmp_path / "dev-dashboard.log"),
        "DAPR_RUNTIME_VERSION": "1.19.1",
        "DEMO_REPO_URL": URL,
        "DEMO_REPO_REF": REF,
        "EDITOR_FOLDER": FOLDER,
    }
    env.update(overrides)
    return {k: v for k, v in env.items() if v is not None}, calls


def run_script(tmp_path, **overrides):
    env, calls = make_env(tmp_path, **overrides)
    r = subprocess.run(
        ["bash", "-c", f"set -euo pipefail; source '{SCRIPT}'"],
        env=env, capture_output=True, text=True, timeout=60,
    )
    return r, calls.read_text().splitlines()


def test_missing_env_fails_naming_it(tmp_path):
    r, _ = run_script(tmp_path, DEMO_REPO_REF=None)
    assert r.returncode != 0
    assert "DEMO_REPO_REF" in r.stderr


def test_empty_env_fails_naming_it(tmp_path):
    r, _ = run_script(tmp_path, EDITOR_FOLDER="")
    assert r.returncode != 0
    assert "EDITOR_FOLDER" in r.stderr


def test_runs_dapr_init_with_pinned_runtime(tmp_path):
    r, calls = run_script(tmp_path)
    assert r.returncode == 0, r.stderr
    assert "dapr init --runtime-version 1.19.1" in calls


def test_clones_at_ref_and_opens_editor_folder(tmp_path):
    r, _ = run_script(tmp_path)
    assert r.returncode == 0, r.stderr
    deadline = time.time() + 5
    while True:  # code-server is started in the background
        calls = (tmp_path / "calls").read_text().splitlines()
        if any(c.startswith("code-server ") for c in calls) or time.time() > deadline:
            break
        time.sleep(0.1)
    target = f"{tmp_path}/university-labs"
    assert any(c.startswith("git") and " clone " in c and URL in c and c.endswith(target) for c in calls)
    assert any(c.startswith("git") and c.endswith(f"checkout --quiet {REF}") for c in calls)
    cs = [c for c in calls if c.startswith("code-server ")]
    assert cs and cs[0].endswith(f"{target}/{FOLDER}")


def test_second_run_keeps_clone_and_containers(tmp_path):
    (tmp_path / "university-labs" / ".git").mkdir(parents=True)
    r, calls = run_script(tmp_path, STUB_DOCKER_PS="abc123")
    assert r.returncode == 0, r.stderr
    assert not any(" clone " in c for c in calls)
    assert not any(c.startswith("dapr init") for c in calls)


def test_helpers_available_to_lab_script(tmp_path):
    env, _ = make_env(tmp_path)
    r = subprocess.run(
        ["bash", "-c", f"source '{SCRIPT}'; declare -F log die bounded wait_for_docker; "
                       'echo "$TRACKS_SRC_DIR"'],
        env=env, capture_output=True, text=True, timeout=60,
    )
    assert r.returncode == 0, r.stderr
    for fn in ("log", "die", "bounded", "wait_for_docker"):
        assert fn in r.stdout
    assert r.stdout.strip().endswith("/university-labs")


def test_startup_script_order():
    text = MAIN_HCL.read_text()
    a = text.index("source /usr/local/lib/dapr-sandbox/sandbox-setup.sh")
    b = text.index("variable.lab_startup_script", a)
    c = text.index("touch /var/lib/lab-setup/ready", b)
    assert a < b < c


def test_startup_script_fails_clearly_without_sandbox_setup_in_image():
    # An image_ref from before module 2.0.0 has no sandbox-setup.sh: say so instead of a bare
    # "No such file or directory" from `source`.
    text = MAIN_HCL.read_text()
    guard = text.index("[ -r /usr/local/lib/dapr-sandbox/sandbox-setup.sh ] || {")
    assert "image_ref predates module 2.0.0" in text
    assert guard < text.index("source /usr/local/lib/dapr-sandbox/sandbox-setup.sh")


def test_dev_dashboard_starts_with_sandbox_display_flags(tmp_path):
    # The labs share one sandbox look: no promotion banner, Resources sidebar collapsed.
    r, _ = run_script(tmp_path)
    assert r.returncode == 0, r.stderr
    calls_file = tmp_path / "calls"
    deadline = time.monotonic() + 5  # the dashboard is started in the background
    starts = []
    while time.monotonic() < deadline:
        starts = [c for c in calls_file.read_text().splitlines()
                  if "diagrid-dev-dashboard" in c and "--port" in c]
        if starts:
            break
        time.sleep(0.1)
    assert starts, "the Dapr Dev Dashboard was never started"
    assert all("--no-promotion" in c and "--resources-collapsed" in c for c in starts), starts
# --- mode: "dapr" (default, every existing lab) vs "diagrid" (DEV-1033) ---------------
#
# The riskiest failure in this change is a regression in the fourteen live labs that set
# no mode at all, so the first test here asserts the status quo and is expected to pass
# before the branch exists.


def _wait_for_code_server(tmp_path, seconds=5):
    """code-server is started in the background; give it a moment to be recorded."""
    deadline = time.time() + seconds
    while True:
        calls = (tmp_path / "calls").read_text().splitlines()
        if any(c.startswith("code-server ") for c in calls) or time.time() > deadline:
            return calls
        time.sleep(0.1)


def test_dapr_mode_still_runs_dapr_init_and_the_dashboard(tmp_path):
    r, calls = run_script(tmp_path)  # SANDBOX_MODE unset: the existing labs
    assert r.returncode == 0, r.stderr
    assert any(c.startswith("dapr init") for c in calls)
    assert any("dev-dashboard" in c for c in calls)
    assert any(c.startswith("docker info") for c in calls)


def test_diagrid_mode_skips_dapr_init_the_dashboard_and_the_docker_wait(tmp_path):
    r, _ = run_script(tmp_path, SANDBOX_MODE="diagrid")
    assert r.returncode == 0, r.stderr
    calls = _wait_for_code_server(tmp_path)
    assert not any(c.startswith("dapr init") for c in calls)
    assert not any("dev-dashboard" in c for c in calls)
    assert not any(c.startswith("docker info") for c in calls)
    # The Editor tab is still used by the lab, so code-server must still start.
    assert any(c.startswith("code-server ") for c in calls)


def test_diagrid_mode_does_not_require_a_runtime_version(tmp_path):
    r, _ = run_script(tmp_path, SANDBOX_MODE="diagrid", DAPR_RUNTIME_VERSION="")
    assert r.returncode == 0, r.stderr


def test_dapr_mode_still_requires_a_runtime_version(tmp_path):
    # The guard rail for the test above: optional in one mode, never in the other.
    r, _ = run_script(tmp_path, DAPR_RUNTIME_VERSION="")
    assert r.returncode != 0
    assert "DAPR_RUNTIME_VERSION" in r.stderr


def test_unknown_mode_fails_with_a_named_error(tmp_path):
    r, _ = run_script(tmp_path, SANDBOX_MODE="catalyst")
    assert r.returncode != 0
    assert "catalyst" in r.stderr


def test_diagrid_mode_exports_the_uid_override_to_bashrc(tmp_path):
    # Asserted on the FILE, not on a log line: both DEV-1032 failures had a setup script
    # that ran happily and delivered nothing, and the symptom arrived minutes later as a
    # tunnel error carrying a Kubernetes message.
    r, _ = run_script(tmp_path, SANDBOX_MODE="diagrid")
    assert r.returncode == 0, r.stderr
    bashrc = (tmp_path / ".bashrc").read_text()
    assert "export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true" in bashrc


def test_dapr_mode_does_not_export_the_uid_override(tmp_path):
    r, _ = run_script(tmp_path)
    assert r.returncode == 0, r.stderr
    bashrc = tmp_path / ".bashrc"
    assert not bashrc.exists() or "DAPR_UNSAFE_SKIP" not in bashrc.read_text()

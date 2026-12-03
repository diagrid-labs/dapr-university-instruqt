"""dapr-workflows-actors/scripts/lab-setup.sh is the lab's whole startup script: the module inlines
it after its shared setup, in one strict-mode subshell. It only starts the demo pre-build."""
import os
import subprocess
import time
from pathlib import Path

LAB = Path(__file__).resolve().parents[4] / "dapr-workflows-actors"
SETUP = LAB / "scripts" / "lab-setup.sh"
DEMOS = [
    ("Demo1-ThingAndProcess", "demo1-thing-and-process"),
    ("Demo2-CrashHalfway", "demo2-crash-halfway"),
    ("Demo3-TelemetryFirehose", "demo3-telemetry-firehose"),
    ("Demo4-Waiting", "demo4-waiting"),
    ("Demo5-BetterTogether", "demo5-better-together"),
]
DOTNET_APPS = ["SensorGrid", "Engineering"]
APPS = ["sensor-grid", "engineering"]


def _startup(tmp_path):
    script = tmp_path / "startup.sh"
    script.write_text(
        "set -euo pipefail\n(\nlog() { :; }\ndie() { echo \"$*\" >&2; exit 1; }\n"
        f"{SETUP.read_text()}\n)\n"
    )
    return script


def test_lab_startup_script_is_lab_setup():
    hcl = " ".join((LAB / "versions.hcl").read_text().split())
    assert 'lab_startup_script = file("scripts/lab-setup.sh")' in hcl
    assert 'editor_folder = "workflows-actors"' in hcl


def test_lab_setup_prebuilds_both_apps_of_every_demo_in_every_language_in_page_order(tmp_path):
    # Stub the build tools so the pre-build records what it would run, in which folder.
    src = tmp_path / "src"
    for dn, dk in DEMOS:
        for app in DOTNET_APPS:
            (src / "workflows-actors" / "dotnet" / dn / app).mkdir(parents=True)
        for lang in ("python", "java", "typescript"):
            for app in APPS:
                (src / "workflows-actors" / lang / dk / app).mkdir(parents=True)
    bindir = tmp_path / "bin"
    bindir.mkdir()
    calls = tmp_path / "calls"
    for tool in ("dotnet", "uv", "mvn", "npm"):
        stub = bindir / tool
        stub.write_text(f'#!/bin/sh\necho "$(pwd) {tool} $*" >> "{calls}"\n')
        stub.chmod(0o755)
    env = {**os.environ, "PATH": f"{bindir}:{os.environ['PATH']}", "TRACKS_SRC_DIR": str(src),
           "LAB_PREBUILD_LOG": str(tmp_path / "prebuild.log")}
    r = subprocess.run(["bash", str(_startup(tmp_path))], capture_output=True, text=True, env=env, timeout=60)
    assert r.returncode == 0, r.stderr
    deadline = time.monotonic() + 10  # the pre-build runs in the background
    while time.monotonic() < deadline and "prebuild done" not in (tmp_path / "prebuild.log").read_text():
        time.sleep(0.1)
    lines = calls.read_text().splitlines()
    base = f"{src}/workflows-actors"
    for dn, dk in DEMOS:
        for app in DOTNET_APPS:
            assert f"{base}/dotnet/{dn}/{app} dotnet build" in lines
        for app in APPS:
            assert f"{base}/python/{dk}/{app} uv sync" in lines
            assert f"{base}/java/{dk}/{app} mvn -q -DskipTests package" in lines
            assert f"{base}/typescript/{dk}/{app} npm ci" in lines
    assert len(lines) == 5 * 8, lines
    # Demo 1 is built before demo 2, and so on.
    first = {dn: min(i for i, line in enumerate(lines) if f"/{dn}/" in line) for dn, _ in DEMOS if True}
    assert list(first.values()) == sorted(first.values())


def test_lab_setup_skips_npm_ci_where_node_modules_exists(tmp_path):
    src = tmp_path / "src"
    app = src / "workflows-actors" / "typescript" / "demo1-thing-and-process" / "sensor-grid"
    (app / "node_modules").mkdir(parents=True)
    bindir = tmp_path / "bin"
    bindir.mkdir()
    calls = tmp_path / "calls"
    stub = bindir / "npm"
    stub.write_text(f'#!/bin/sh\necho "$(pwd) npm $*" >> "{calls}"\n')
    stub.chmod(0o755)
    env = {**os.environ, "PATH": f"{bindir}:{os.environ['PATH']}", "TRACKS_SRC_DIR": str(src),
           "LAB_PREBUILD_LOG": str(tmp_path / "prebuild.log")}
    subprocess.run(["bash", str(_startup(tmp_path))], capture_output=True, text=True, env=env, timeout=60)
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline and "prebuild done" not in (tmp_path / "prebuild.log").read_text():
        time.sleep(0.1)
    assert not calls.exists()


def test_lab_setup_fails_without_the_workflows_actors_folder(tmp_path):
    env = {**os.environ, "TRACKS_SRC_DIR": str(tmp_path / "missing"),
           "LAB_PREBUILD_LOG": str(tmp_path / "prebuild.log")}
    r = subprocess.run(["bash", str(_startup(tmp_path))], capture_output=True, text=True, env=env, timeout=60)
    assert r.returncode != 0
    assert "workflows-actors not found" in r.stderr

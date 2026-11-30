"""dapr-actors/scripts/lab-setup.sh is the lab's whole startup script: the module inlines it after
its shared setup, in one strict-mode subshell. It only starts the demo pre-build."""
import os
import subprocess
import time
from pathlib import Path

LAB = Path(__file__).resolve().parents[4] / "dapr-actors"
SETUP = LAB / "scripts" / "lab-setup.sh"
DEMOS = [
    ("Demo1-CargoHolds", "demo1-cargo-holds"),
    ("Demo2-LoadingFrenzy", "demo2-loading-frenzy"),
    ("Demo3-Quartermaster", "demo3-quartermaster"),
    ("Demo4-LifeSupport", "demo4-life-support"),
]


def _startup(tmp_path):
    script = tmp_path / "startup.sh"
    script.write_text(
        "set -euo pipefail\n(\nlog() { :; }\ndie() { echo \"$*\" >&2; exit 1; }\n"
        f"{SETUP.read_text()}\n)\n"
    )
    return script


def test_lab_startup_script_is_lab_setup():
    hcl = (LAB / "versions.hcl").read_text()
    assert 'lab_startup_script = file("scripts/lab-setup.sh")' in " ".join(hcl.split())
    assert 'editor_folder = "actors"' in " ".join(hcl.split())


def test_lab_setup_prebuilds_every_demo_in_every_language(tmp_path):
    # Stub the build tools so the pre-build records what it would run, in which folder.
    src = tmp_path / "src"
    for dn, dk in DEMOS:
        (src / "actors" / "dotnet" / dn / "Operations").mkdir(parents=True)
        for lang in ("python", "java", "typescript"):
            (src / "actors" / lang / dk / "operations").mkdir(parents=True)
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
    for dn, dk in DEMOS:
        assert f"{src}/actors/dotnet/{dn}/Operations dotnet build" in lines
        assert f"{src}/actors/python/{dk}/operations uv sync" in lines
        assert f"{src}/actors/java/{dk}/operations mvn -q -DskipTests package" in lines
        assert f"{src}/actors/typescript/{dk}/operations npm ci" in lines
    assert len(lines) == 16, lines


def test_lab_setup_fails_without_the_actors_folder(tmp_path):
    env = {**os.environ, "TRACKS_SRC_DIR": str(tmp_path / "missing"),
           "LAB_PREBUILD_LOG": str(tmp_path / "prebuild.log")}
    r = subprocess.run(["bash", str(_startup(tmp_path))], capture_output=True, text=True, env=env, timeout=60)
    assert r.returncode != 0
    assert "actors not found" in r.stderr

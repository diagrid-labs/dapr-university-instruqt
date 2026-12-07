"""Tests for tools/track-tester/ci/dapr-init.sh (the port reservation and dapr_init_with_retry),
run against a stubbed dapr, sysctl and sudo."""

import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[4]
HELPER = REPO / "tools" / "track-tester" / "ci" / "dapr-init.sh"
SETUP_SCRIPTS = ["setup-dapr-101.sh", "setup-dapr-secrets.sh", "setup-dapr-pubsub.sh"]
# The host ports `dapr init` publishes that sit inside Linux's ephemeral range (32768-60999) and
# can therefore be taken by an outgoing connection before docker binds them.
EPHEMERAL_RANGE_PORTS = ["50005", "50006", "58080", "58081", "59090", "59091"]


def run(tmp_path, init_failures, ci=True, attempts=3, uname="Linux", reserved="",
        sysctl_ok=True, has_sysctl=True):
    """Source the helper and call dapr_init_with_retry with a fake `dapr` whose `init` fails
    `init_failures` times before it succeeds, and a fake sysctl/sudo for the reservation.

    Returns the result, the `dapr` calls made, and every call made (dapr and sysctl, in order)."""
    bindir = tmp_path / "bin"
    bindir.mkdir()
    calls = tmp_path / "calls"
    reserved_file = tmp_path / "reserved"
    reserved_file.write_text(reserved)
    count = tmp_path / "init-count"
    count.write_text("0")

    def stub(name, body):
        path = bindir / name
        path.write_text("#!/bin/sh\n" + body)
        path.chmod(0o755)

    stub("dapr",
         f'echo "dapr $*" >> "{calls}"\n'
         'if [ "$1" = init ]; then\n'
         f'  n=$(cat "{count}"); n=$((n + 1)); echo "$n" > "{count}"\n'
         f'  [ "$n" -gt {init_failures} ] || exit 1\n'
         "fi\n"
         "exit 0\n")
    # `uname -s` and `id -u` decide whether the reservation applies at all; pin both so the test
    # does not depend on the machine it runs on.
    stub("uname", f'echo "{uname}"\n')
    stub("id", "echo 1000\n")  # non-root, so the reservation goes through sudo
    if has_sysctl:
        stub("sysctl",
             f'echo "sysctl $*" >> "{calls}"\n'
             f'if [ "$1" = "-n" ]; then cat "{reserved_file}"; exit 0; fi\n'
             f"exit {0 if sysctl_ok else 1}\n")
    stub("sudo", 'exec "$@"\n')

    env = {
        "PATH": f"{bindir}:/usr/bin:/bin",
        "DAPR_INIT_ATTEMPTS": str(attempts),
        "DAPR_INIT_RETRY_DELAY": "0",
    }
    if ci:
        env["CI"] = "true"
    result = subprocess.run(
        ["bash", "-c", f'set -euo pipefail; source "{HELPER}"; dapr_init_with_retry'],
        env=env, capture_output=True, text=True,
    )
    made = calls.read_text().splitlines() if calls.exists() else []
    return result, [c for c in made if c.startswith("dapr ")], made


def test_succeeds_first_time_without_cleanup(tmp_path):
    result, calls, _ = run(tmp_path, init_failures=0)
    assert result.returncode == 0
    assert calls == ["dapr init"]


def test_retries_in_ci_after_cleaning_up(tmp_path):
    result, calls, _ = run(tmp_path, init_failures=2)
    assert result.returncode == 0, result.stderr
    assert calls == ["dapr init", "dapr uninstall --all", "dapr init", "dapr uninstall --all", "dapr init"]
    assert "attempt 1 of 3" in result.stderr


def test_gives_up_after_the_last_attempt(tmp_path):
    result, calls, _ = run(tmp_path, init_failures=5)
    assert result.returncode == 1
    assert calls.count("dapr init") == 3
    # The workflow's pre-test step reports the first line that starts with "ERROR:".
    assert "ERROR: dapr init failed 3 times." in result.stderr


def test_does_not_retry_outside_ci(tmp_path):
    result, calls, _ = run(tmp_path, init_failures=1, ci=False)
    assert result.returncode == 1
    assert calls == ["dapr init"], "must not run 'dapr uninstall --all' on a developer machine"
    assert "Not retrying outside CI" in result.stderr


@pytest.mark.parametrize("script", SETUP_SCRIPTS)
def test_setup_scripts_use_the_retry(script):
    text = (REPO / "tools" / "track-tester" / "ci" / script).read_text()
    assert 'source "$REPO_ROOT/tools/track-tester/ci/dapr-init.sh"' in text
    assert "dapr_init_with_retry" in text
    assert "\n  dapr init\n" not in text


def test_reserves_the_ports_before_the_first_init(tmp_path):
    """The reservation only stops the kernel handing a port out; it cannot free one already
    taken. So it has to run before `dapr init` pulls its images, not after the first failure."""
    result, _, made = run(tmp_path, init_failures=0)
    assert result.returncode == 0, result.stderr
    writes = [c for c in made if "-w" in c]
    assert writes == [f"sysctl -q -w net.ipv4.ip_local_reserved_ports={','.join(EPHEMERAL_RANGE_PORTS)}"]
    assert made.index(writes[0]) < made.index("dapr init")


def test_keeps_ports_the_machine_already_reserved(tmp_path):
    """The sysctl is the whole list, so anything already reserved has to be carried over."""
    _, _, made = run(tmp_path, init_failures=0, reserved="4000-4100,9999")
    writes = [c for c in made if "-w" in c]
    assert writes == [
        "sysctl -q -w net.ipv4.ip_local_reserved_ports=4000-4100,9999,"
        + ",".join(EPHEMERAL_RANGE_PORTS)
    ]


def test_carries_over_a_reservation_the_kernel_normalised(tmp_path):
    """The kernel stores the list as ranges, so a second run reads back `50005-50006,...` rather
    than what was written. Appending the same ports to that is what keeps it idempotent: the
    kernel merges and normalises the result back to the same setting."""
    _, _, made = run(tmp_path, init_failures=0, reserved="50005-50006,58080-58081,59090-59091")
    assert [c for c in made if "-w" in c] == [
        "sysctl -q -w net.ipv4.ip_local_reserved_ports=50005-50006,58080-58081,59090-59091,"
        + ",".join(EPHEMERAL_RANGE_PORTS)
    ]


def test_does_not_touch_the_kernel_outside_ci(tmp_path):
    """A developer machine is left exactly as it is."""
    _, _, made = run(tmp_path, init_failures=0, ci=False)
    assert [c for c in made if c.startswith("sysctl")] == []


def test_does_not_touch_the_kernel_off_linux(tmp_path):
    """ip_local_reserved_ports is Linux-only; macOS has no equivalent to set."""
    _, _, made = run(tmp_path, init_failures=0, uname="Darwin")
    assert [c for c in made if c.startswith("sysctl")] == []


@pytest.mark.parametrize("kwargs", [{"sysctl_ok": False}, {"has_sysctl": False}])
def test_a_failed_reservation_is_not_fatal(tmp_path, kwargs):
    """The reservation is a defence, not a requirement: if it cannot be made, `dapr init` still
    runs and the retry is left to deal with a clash."""
    result, calls, _ = run(tmp_path, init_failures=0, **kwargs)
    assert result.returncode == 0, result.stderr
    assert calls == ["dapr init"]


def test_the_retry_outlasts_a_time_wait_socket(tmp_path):
    """A socket in TIME_WAIT holds its port for 60s. The first version of this retry waited 10s
    then 20s, so all three attempts fell inside one window and failed on the same port."""
    text = HELPER.read_text()
    attempts = int(text.split("DAPR_INIT_ATTEMPTS:-")[1].split("}")[0])
    delay = int(text.split("DAPR_INIT_RETRY_DELAY:-")[1].split("}")[0])
    # Delays double after each failed attempt; the last attempt starts after the sum of them.
    span = sum(delay * 2**i for i in range(attempts - 1))
    assert span > 60, f"the last of {attempts} attempts starts {span}s after the first, inside TIME_WAIT"

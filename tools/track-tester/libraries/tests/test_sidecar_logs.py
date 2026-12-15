import os

from sidecar_logs import sidecar_log_tails


def write_log(path, lines, mtime):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("".join(f"{line}\n" for line in lines))
    os.utime(path, (mtime, mtime))


def test_tails_every_sidecar_log_written_since_the_start(tmp_path):
    write_log(tmp_path / "engineering/.dapr/logs/engineering_daprd_20261215181500.log", ["e1", "e2"], 1000)
    write_log(tmp_path / "sensor-grid/.dapr/logs/sensor-grid_daprd_20261215181500.log", ["s1"], 1000)

    out = sidecar_log_tails(str(tmp_path), since=999)

    assert "engineering/.dapr/logs/engineering_daprd_20261215181500.log" in out
    assert "e1\ne2" in out
    assert "sensor-grid/.dapr/logs/sensor-grid_daprd_20261215181500.log" in out
    assert "s1" in out


def test_leaves_out_logs_from_an_earlier_start(tmp_path):
    write_log(tmp_path / "engineering/.dapr/logs/engineering_daprd_old.log", ["old run"], 500)
    write_log(tmp_path / "engineering/.dapr/logs/engineering_daprd_new.log", ["new run"], 1000)

    out = sidecar_log_tails(str(tmp_path), since=999)

    assert "new run" in out
    assert "old run" not in out


def test_leaves_out_the_app_logs(tmp_path):
    write_log(tmp_path / "engineering/.dapr/logs/engineering_app_20261215181500.log", ["app line"], 1000)

    assert "app line" not in sidecar_log_tails(str(tmp_path), since=999)


def test_keeps_only_the_last_lines(tmp_path):
    write_log(tmp_path / "engineering/.dapr/logs/engineering_daprd_1.log", [f"line {i}" for i in range(100)], 1000)

    out = sidecar_log_tails(str(tmp_path), since=999, lines=3)

    assert "line 97\nline 98\nline 99" in out
    assert "line 96" not in out


def test_says_so_when_there_is_no_sidecar_log(tmp_path):
    assert sidecar_log_tails(str(tmp_path), since=999) == f"No sidecar log under {tmp_path} since the demo started."

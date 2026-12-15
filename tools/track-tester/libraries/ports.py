"""Robot keywords that check ports the way the Dapr CLI does before it starts a sidecar.

"Nothing answers on the port" is not enough. Before `dapr run` starts a sidecar it refuses any
port that (1) a Dapr instance in `dapr list` still claims, or (2) it cannot bind (pkg/standalone,
`DaprMeta.portExists`). When a demo is stopped, its sidecar stops answering as soon as it begins
its graceful shutdown, but the daprd process lives on for a few seconds and `dapr list` still
shows it with its ports. A probe like `curl localhost:<port>` is refused, so the port looks
free, and the next `dapr run -f .` fails with "invalid configuration for GRPCPort. Port 50330 is
not available" -- one app's sidecar never starts and the suite times out waiting for it.
"""
import json
import socket
import subprocess

ROBOT_LIBRARY_SCOPE = "GLOBAL"


def dapr_instances_on_ports(list_json, ports):
    """Describe each instance in `dapr list -o json` output that claims one of `ports`."""
    wanted = {int(p) for p in ports}
    found = []
    for inst in json.loads(list_json or "[]"):
        claimed = sorted(wanted & {inst.get("appPort"), inst.get("httpPort"), inst.get("grpcPort")})
        if claimed:
            ports_text = ", ".join(str(p) for p in claimed)
            found.append(f"{inst.get('appId')} (daprd pid {inst.get('daprdPid')}) on {ports_text}")
    return found


def port_should_be_bindable(port):
    """Fail unless a listener could bind `port` now, as the Dapr CLI's net.Listen(":<port>") does."""
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            s.bind(("", int(port)))
        except OSError as e:
            raise AssertionError(f"Port {port} cannot be bound ({e.strerror}).") from None


def ports_should_be_free_for_dapr(*ports):
    """Fail unless `dapr run` would accept every one of `ports` right now."""
    result = subprocess.run(["dapr", "list", "-o", "json"], capture_output=True, text=True)
    if result.returncode != 0:
        raise AssertionError(f"dapr list failed: {result.stderr.strip()}")
    still_running = dapr_instances_on_ports(result.stdout, ports)
    if still_running:
        raise AssertionError("A Dapr instance still claims the demo ports: " + "; ".join(still_running))
    for port in ports:
        port_should_be_bindable(port)

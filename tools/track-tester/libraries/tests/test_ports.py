import json
import socket

import pytest

from ports import dapr_instances_on_ports, port_should_be_bindable


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def instance(app_id, app_port, http_port, grpc_port, pid=4242):
    return {"appId": app_id, "appPort": app_port, "httpPort": http_port, "grpcPort": grpc_port, "daprdPid": pid}


# --- dapr_instances_on_ports ---------------------------------------------------------------


def test_a_sidecar_still_shutting_down_claims_its_grpc_port():
    # The CI failure: the old engineering daprd was still in `dapr list` with 50330.
    listing = json.dumps([instance("engineering", 5301, 3530, 50330, pid=7)])
    assert dapr_instances_on_ports(listing, ["50330"]) == ["engineering (daprd pid 7) on 50330"]


def test_every_claimed_port_is_named():
    listing = json.dumps([instance("sensor-grid", 5601, 3560, 50360)])
    assert dapr_instances_on_ports(listing, [5601, 3560, 50360]) == ["sensor-grid (daprd pid 4242) on 3560, 5601, 50360"]


def test_instances_on_other_ports_do_not_count():
    listing = json.dumps([instance("operations", 5401, 3540, 50340)])
    assert dapr_instances_on_ports(listing, [5301, 3530, 50330]) == []


def test_no_instances_means_free():
    assert dapr_instances_on_ports("[]", [50330]) == []


# --- port_should_be_bindable ---------------------------------------------------------------


def test_a_free_port_is_bindable():
    port_should_be_bindable(free_port())


def test_a_listening_port_is_not_bindable():
    with socket.socket() as listener:
        listener.bind(("", 0))
        listener.listen()
        with pytest.raises(AssertionError, match="cannot be bound"):
            port_should_be_bindable(listener.getsockname()[1])

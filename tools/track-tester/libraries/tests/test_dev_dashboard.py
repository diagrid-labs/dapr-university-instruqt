"""Tests for dev_dashboard.py against a local HTTP server that answers like Dapr Dev Dashboard 0.0.32.

The bodies are trimmed copies of real responses, recorded with the actors demos running
(daily-work notes 2026-11-30-actors-track-dashboard.md). The `sensor-grid` actor pages and the
workflow endpoints are trimmed copies of the workflows-actors recordings (notes
2026-12-03-workflows-actors-track-dashboard.md).
"""
import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

import pytest

import dev_dashboard as dd

TYPES = [{"appId": "operations", "type": "CargoHold", "count": 2, "internal": False, "reminders": 0}]
TYPE_PAGE = {
    "appId": "operations", "type": "CargoHold", "count": 2, "scheme": "classic",
    "ids": [{"id": "hold-a", "stateKeys": 1, "reminders": 0, "sources": ["state"]},
            {"id": "hold-b", "stateKeys": 1, "reminders": 0, "sources": ["state"]}],
}
CLASSIC_ACTOR = {
    "appId": "operations", "type": "CargoHold", "id": "hold-a", "scheme": "classic",
    "state": [{"key": "operations||CargoHold||hold-a||crates", "name": "crates", "preview": "8",
               "encoding": "text", "kind": "actor", "scheme": "classic"}],
    "reminders": [], "timers": [], "storeId": "090b14ec22a9",
}
NEXT_ACTOR = {
    "appId": "operations", "type": "CargoHold", "id": "hold-a", "scheme": "actors-next",
    "state": [{"key": "operations||actors-next:CargoHold:hold-a:crates", "name": "crates",
               "preview": "8", "encoding": "text", "kind": "actor", "scheme": "actors-next"}],
    "reminders": [], "timers": [], "storeId": "0f1a6ee85b06",
}
DECK = {
    "appId": "operations", "type": "LifeSupport", "id": "deck-7",
    "state": [{"name": "airChecks", "preview": "1"}],
    "reminders": [{"name": "ScrubberCycle", "dueTime": "10s", "period": "@every 10s"}],
    "timers": [{"name": "AirCheck", "dueTime": "5s", "period": "@every 5s"}],
    "storeId": "090b14ec22a9",
}
STORES = [
    {"id": "5570982fe33d", "name": "statestore", "active": False},
    {"id": "090b14ec22a9", "name": "statestore", "active": True},
]

# --- workflows-actors (app sensor-grid, workflows of app engineering) ---
SENSOR_TYPES = [{"appId": "sensor-grid", "type": "HullSensor", "count": 1, "internal": False, "reminders": 0}]
SENSOR_TYPE_PAGE = {
    "appId": "sensor-grid", "type": "HullSensor", "count": 1, "scheme": "actors-next",
    "ids": [{"id": "node-a1", "stateKeys": 2, "reminders": 0, "sources": ["state"]}],
}
# Actors.Next (.NET): the key carries the actors-next prefix, the preview is JSON text.
SENSOR_NEXT = {
    "appId": "sensor-grid", "type": "HullSensor", "id": "node-a1", "scheme": "actors-next",
    "state": [{"key": "sensor-grid||actors-next:HullSensor:node-a1:lastReading", "name": "lastReading",
               "preview": "42", "format": "actors-next-envelope", "scheme": "actors-next"}],
    "reminders": [], "timers": [], "storeId": "0f1a6ee85b06",
}
# Classic SDK (Python): a string preview keeps its quotes.
SENSOR_CLASSIC = {
    "appId": "sensor-grid", "type": "HullSensor", "id": "node-a1", "scheme": "classic",
    "state": [{"key": "sensor-grid||HullSensor||node-a1||firmware", "name": "firmware",
               "preview": "\"2.4\"", "scheme": "classic"}],
    "reminders": [], "timers": [], "storeId": "0f1a6ee85b06",
}
REPAIR = {
    "appId": "sensor-grid", "type": "HullRepair", "id": "repair-001",
    "state": [{"name": "stage", "preview": "\"CURING\""}],
    "reminders": [{"name": "CureComplete", "dueTime": "10s", "period": ""}],
    "timers": [], "storeId": "0f1a6ee85b06",
}

WF_LIST_1 = {"items": [
    {"appId": "engineering", "instanceId": "diag-001", "name": "DiagnoseSensorWorkflow",
     "status": "Completed", "createdAt": "2026-12-03T14:53:56.204788+01:00",
     "lastUpdatedAt": "2026-12-03T14:53:59.294428+01:00"},
    {"appId": "engineering", "instanceId": "repair-002", "name": "HullRepairWorkflow",
     "status": "Running", "createdAt": "2026-12-03T15:04:01.856845+01:00",
     "lastUpdatedAt": "2026-12-03T15:04:14.017888+01:00"},
], "nextToken": "tok2"}
WF_LIST_2 = {"items": [
    {"appId": "engineering", "instanceId": "rollout-001", "name": "FirmwareRolloutWorkflow",
     "status": "Failed", "createdAt": "2026-12-03T15:10:00+01:00",
     "lastUpdatedAt": "2026-12-03T15:10:05+01:00"}]}


def _ev(seq, typ, ts, **extra):
    return dict({"sequenceId": seq, "timestamp": ts, "type": typ}, **extra)


# diag-001: three activities, 12 events, Python style (no custom status panel).
DIAG_HISTORY = [
    _ev(-1, "OrchestratorStarted", "2026-12-03T14:53:56.2+01:00"),
    _ev(-1, "ExecutionStarted", "2026-12-03T14:53:56.2+01:00", name="DiagnoseSensorWorkflow"),
    _ev(0, "TaskScheduled", "2026-12-03T14:53:56.3+01:00", name="ReadSensorActivity"),
    _ev(-1, "OrchestratorStarted", "2026-12-03T14:53:57.3+01:00"),
    _ev(-1, "TaskCompleted", "2026-12-03T14:53:57.3+01:00", scheduledId=0),
    _ev(1, "TaskScheduled", "2026-12-03T14:53:57.4+01:00", name="CompareNeighboursActivity"),
    _ev(-1, "OrchestratorStarted", "2026-12-03T14:53:58.3+01:00"),
    _ev(-1, "TaskCompleted", "2026-12-03T14:53:58.3+01:00", scheduledId=1),
    _ev(2, "TaskScheduled", "2026-12-03T14:53:58.4+01:00", name="RecordFindingActivity"),
    _ev(-1, "OrchestratorStarted", "2026-12-03T14:53:59.2+01:00"),
    _ev(-1, "TaskCompleted", "2026-12-03T14:53:59.2+01:00", scheduledId=2),
    _ev(-1, "ExecutionCompleted", "2026-12-03T14:53:59.29+01:00"),
]
WF_DIAG = dict(WF_LIST_1["items"][0], replayCount=3, history=DIAG_HISTORY)

# repair-002 (.NET), mid inspection wait: the cure timer (seq 2) is closed, the countdown (seq 3,
# kind externalEvent with a fireAt, 300 s after its own timestamp) is open. Real bytes from the
# notes: the Dashboard's customStatus has the protobuf wrapper in front of a JSON string.
DOTNET_WAIT_HISTORY = [
    _ev(-1, "ExecutionStarted", "2026-12-03T15:04:01.856845+01:00", name="HullRepairWorkflow"),
    _ev(0, "TaskScheduled", "2026-12-03T15:04:01.928396+01:00", name="DispatchDroneActivity",
        taskExecutionId="8f18"),
    _ev(-1, "TaskCompleted", "2026-12-03T15:04:02.947684+01:00", scheduledId=0),
    _ev(1, "TaskScheduled", "2026-12-03T15:04:02.974197+01:00", name="ApplyPatchActivity",
        taskExecutionId="6d77"),
    _ev(-1, "TaskCompleted", "2026-12-03T15:04:03.986439+01:00", scheduledId=1),
    _ev(2, "TimerCreated", "2026-12-03T15:04:04.007302+01:00",
        fireAt="2026-12-03T15:04:13.997375+01:00", timerOrigin={"kind": "createTimer"}),
    _ev(-1, "TimerFired", "2026-12-03T15:04:14.002313+01:00", scheduledId=2),
    _ev(3, "TimerCreated", "2026-12-03T15:04:14.017888+01:00",
        fireAt="2026-12-03T15:09:14.002412+01:00",
        timerOrigin={"kind": "externalEvent", "eventName": "InspectionPassed"}),
]
WF_REPAIR_DOTNET = dict(WF_LIST_1["items"][1], customStatus="\n\u0015\"AWAITING_INSPECTION\"",
                        replayCount=3, history=DOTNET_WAIT_HISTORY)

# repair-002 (Python), same moment: an event wait with no fireAt (no timeout) plus a separate plain
# timer for the timeout. The custom status wrapper has no JSON quotes: length 0x13 = 19 bytes.
PYTHON_WAIT_HISTORY = DOTNET_WAIT_HISTORY[:7] + [
    _ev(4, "TimerCreated", "2026-12-03T15:04:14.02+01:00",
        timerOrigin={"kind": "externalEvent", "eventName": "InspectionPassed"}),
    _ev(5, "TimerCreated", "2026-12-03T15:04:14.03+01:00",
        fireAt="2026-12-03T15:09:14.03+01:00", timerOrigin={"kind": "createTimer"}),
]
WF_REPAIR_PYTHON = dict(WF_REPAIR_DOTNET, customStatus="\n\u0013AWAITING_INSPECTION",
                        history=PYTHON_WAIT_HISTORY)

# repair-002 during the cure (TypeScript, empty custom status): one open plain timer, 10 s.
CURE_HISTORY = DOTNET_WAIT_HISTORY[:6]
WF_REPAIR_CURING = dict(WF_REPAIR_DOTNET, customStatus="\n\u0002\"\"", history=CURE_HISTORY)

# repair-003: the inspection arrives before the wait is reached (EventRaised first in the stored
# order), so the event wait is closed by it and nothing is open; plus an open activity and a
# suspended-status case below reuse these events.
EARLY_HISTORY = [
    _ev(-1, "ExecutionStarted", "2026-12-03T16:00:00+01:00", name="HullRepairWorkflow"),
    _ev(-1, "EventRaised", "2026-12-03T16:00:01+01:00", name="InspectionPassed"),
    _ev(0, "TaskScheduled", "2026-12-03T16:00:02+01:00", name="ApplyPatchActivity", taskExecutionId="aa"),
    _ev(-1, "TaskCompleted", "2026-12-03T16:00:03+01:00", scheduledId=0),
    _ev(1, "TimerCreated", "2026-12-03T16:00:03+01:00", fireAt="2026-12-03T16:00:13+01:00",
        timerOrigin={"kind": "externalEvent", "eventName": "inspectionpassed"}),
]
WF_REPAIR_EARLY = dict(WF_REPAIR_DOTNET, instanceId="repair-003", history=EARLY_HISTORY)

# An open activity, an open retry timer for a failed activity and an open child workflow.
BUSY_HISTORY = [
    _ev(-1, "ExecutionStarted", "2026-12-03T17:00:00+01:00", name="FirmwareRolloutWorkflow"),
    _ev(0, "TaskScheduled", "2026-12-03T17:00:01+01:00", name="InstallFirmwareActivity",
        taskExecutionId="exec-1"),
    _ev(-1, "TaskFailed", "2026-12-03T17:00:02+01:00", scheduledId=0),
    _ev(1, "TimerCreated", "2026-12-03T17:00:02+01:00", fireAt="2026-12-03T17:00:03+01:00",
        timerOrigin={"kind": "activityRetry", "taskExecutionId": "exec-1"}),
    _ev(2, "TaskScheduled", "2026-12-03T17:00:04+01:00", name="NotifyActivity", taskExecutionId="exec-2"),
    _ev(3, "SubOrchestrationCreated", "2026-12-03T17:00:04+01:00", name="ChildWorkflow",
        instanceId="child-1"),
]
WF_BUSY = dict(WF_LIST_1["items"][1], instanceId="rollout-002", name="FirmwareRolloutWorkflow",
               history=BUSY_HISTORY)

RECORD = {"key": "operations||frenzy-hold-a", "kind": "app", "value": "1", "encoding": "text"}


class Dashboard:
    """Routes to bodies; `types` can be swapped while a test runs."""

    def __init__(self):
        self.types = TYPES
        self.actor = CLASSIC_ACTOR
        self.invocations = []
        self.sensor_types = SENSOR_TYPES
        self.sensor = SENSOR_NEXT
        self.workflows = {"diag-001": WF_DIAG, "repair-002": WF_REPAIR_DOTNET}
        self.requests = []
        self.purges = []

    def route(self, method, path, query, body):
        self.requests.append((method, path, query))
        if method == "GET" and path == "/api/actors" and query.get("appId") == ["sensor-grid"]:
            return 200, self.sensor_types
        if method == "GET" and path == "/api/actors/sensor-grid/HullSensor":
            return 200, SENSOR_TYPE_PAGE
        if method == "GET" and path == "/api/actors/sensor-grid/HullSensor/node-a1":
            return 200, self.sensor
        if method == "GET" and path == "/api/actors/sensor-grid/HullRepair/repair-001":
            return 200, REPAIR
        if method == "POST" and path == "/api/actors/sensor-grid/HullSensor/node-a1/invoke":
            self.invocations.append(json.loads(body))
            return 200, {"status": 200, "body": "{\"lastReading\":42}"}
        if method == "POST" and path == "/api/workflows/purge":
            payload = json.loads(body)
            self.purges.append(payload)
            rows = []
            for ref in payload["ids"]:
                known = ref["instanceId"] in self.workflows
                if known:
                    del self.workflows[ref["instanceId"]]
                rows.append({"instanceId": ref["instanceId"],
                             "mechanism": "force" if payload["force"] else "api",
                             "ok": known,
                             **({} if known else {"error": "workflow not found"})})
            return 200, rows
        if method == "GET" and path == "/api/workflows":
            if query.get("appId") != ["engineering"]:
                return 400, {"error": "appId required"}
            if query.get("page") == ["tok2"]:
                return 200, WF_LIST_2
            return 200, WF_LIST_1
        if method == "GET" and path.startswith("/api/workflows/engineering/"):
            body_ = self.workflows.get(path.rsplit("/", 1)[1])
            return (200, body_) if body_ else (404, {"error": "workflow not found"})
        if method == "GET" and path == "/api/actors":
            return 200, self.types
        if method == "GET" and path == "/api/actors/operations/CargoHold":
            return 200, TYPE_PAGE
        if method == "GET" and path == "/api/actors/operations/CargoHold/hold-a":
            return 200, self.actor
        if method == "GET" and path == "/api/actors/operations/LifeSupport/deck-7":
            return 200, DECK
        if method == "POST" and path == "/api/actors/operations/CargoHold/hold-b/invoke":
            self.invocations.append(json.loads(body))
            return 200, {"status": 200, "durationMs": 1, "contentType": "text/html", "body": "10"}
        if method == "GET" and path == "/api/statestores":
            return 200, STORES
        if method == "GET" and path == "/api/state/record":
            if query.get("store") == ["090b14ec22a9"] and query.get("key") == ["sensor-grid||reading-note"]:
                return 200, {"key": "sensor-grid||reading-note", "value": "\"ok\"", "encoding": "text"}
            if query.get("store") == ["090b14ec22a9"] and query.get("key") == ["operations||frenzy-hold-a"]:
                return 200, RECORD
            return 404, {"error": "not found"}
        return 404, {"error": "no route"}


@pytest.fixture
def dashboard():
    state = Dashboard()

    class Handler(BaseHTTPRequestHandler):
        def _serve(self, method):
            url = urlparse(self.path)
            length = int(self.headers.get("Content-Length") or 0)
            body = self.rfile.read(length).decode() if length else ""
            status, payload = state.route(method, url.path, parse_qs(url.query), body)
            data = json.dumps(payload).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self):
            self._serve("GET")

        def do_POST(self):
            self._serve("POST")

        def log_message(self, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    state.url = f"http://127.0.0.1:{server.server_address[1]}"
    yield state
    server.shutdown()


def test_wait_until_actor_type_count_returns_when_count_matches(dashboard):
    dd.wait_until_actor_type_count("CargoHold", 2, timeout="2s", base_url=dashboard.url)


def test_wait_until_actor_type_count_sees_a_later_change(dashboard):
    timer = threading.Timer(0.3, lambda: setattr(dashboard, "types", [dict(TYPES[0], count=0)]))
    timer.start()
    dd.wait_until_actor_type_count("CargoHold", 0, timeout="5s", base_url=dashboard.url)


def test_wait_until_actor_type_count_times_out_naming_the_last_count(dashboard):
    with pytest.raises(AssertionError, match=r"CargoHold.*0.*last.*2"):
        dd.wait_until_actor_type_count("CargoHold", 0, timeout="0.5s", base_url=dashboard.url)


def test_wait_until_actor_type_count_times_out_when_the_type_is_missing(dashboard):
    with pytest.raises(AssertionError, match=r"Quartermaster.*not listed"):
        dd.wait_until_actor_type_count("Quartermaster", 1, timeout="0.5s", base_url=dashboard.url)


def test_actor_ids(dashboard):
    assert dd.actor_ids("CargoHold", base_url=dashboard.url) == ["hold-a", "hold-b"]


@pytest.mark.parametrize("actor", [CLASSIC_ACTOR, NEXT_ACTOR], ids=["classic", "actors-next"])
def test_actor_state_value_is_the_decoded_preview(dashboard, actor):
    dashboard.actor = actor
    assert dd.actor_state_value("CargoHold", "hold-a", "crates", base_url=dashboard.url) == 8


@pytest.mark.parametrize("actor, key", [
    (CLASSIC_ACTOR, "operations||CargoHold||hold-a||crates"),
    (NEXT_ACTOR, "operations||actors-next:CargoHold:hold-a:crates"),
], ids=["classic", "actors-next"])
def test_actor_state_key(dashboard, actor, key):
    dashboard.actor = actor
    assert dd.actor_state_key("CargoHold", "hold-a", "crates", base_url=dashboard.url) == key


def test_actor_state_value_fails_naming_the_missing_entry(dashboard):
    with pytest.raises(AssertionError, match=r"hold-a.*no state named 'cargo'.*crates"):
        dd.actor_state_value("CargoHold", "hold-a", "cargo", base_url=dashboard.url)


def test_reminder_and_timer_names(dashboard):
    assert dd.actor_reminder_names("LifeSupport", "deck-7", base_url=dashboard.url) == ["ScrubberCycle"]
    assert dd.actor_timer_names("LifeSupport", "deck-7", base_url=dashboard.url) == ["AirCheck"]


def test_invoke_actor_via_dashboard(dashboard):
    status, body = dd.invoke_actor_via_dashboard("CargoHold", "hold-b", "getCrates", base_url=dashboard.url)
    assert (status, body) == (200, 10)
    assert dashboard.invocations == [{"method": "getCrates", "verb": "POST", "body": ""}]


def test_state_value_finds_the_key_in_the_active_store(dashboard):
    assert dd.state_value("frenzy-hold-a", base_url=dashboard.url) == 1


def test_state_value_fails_when_no_active_store_has_the_key(dashboard):
    with pytest.raises(AssertionError, match=r"operations\|\|missing.*not found"):
        dd.state_value("missing", base_url=dashboard.url)


def test_actor_timers_and_reminders_with_their_periods(dashboard):
    # The actor page's Timers and Reminders sections show a Period per entry (page 4).
    assert dd.actor_timers("LifeSupport", "deck-7", base_url=dashboard.url) == [
        {"name": "AirCheck", "period": "@every 5s"}]
    assert dd.actor_reminders("LifeSupport", "deck-7", base_url=dashboard.url) == [
        {"name": "ScrubberCycle", "period": "@every 10s"}]


# --- app_id: the actor keywords default to operations and take another app ---

def test_the_actor_keywords_default_to_app_operations(dashboard):
    dd.actor_ids("CargoHold", base_url=dashboard.url)
    dd.wait_until_actor_type_count("CargoHold", 2, timeout="2s", base_url=dashboard.url)
    paths = [(p, q) for _, p, q in dashboard.requests]
    assert ("/api/actors/operations/CargoHold", {}) in paths
    assert ("/api/actors", {"appId": ["operations"]}) in paths


def test_wait_until_actor_type_count_for_app_sensor_grid(dashboard):
    dd.wait_until_actor_type_count("HullSensor", 1, timeout="2s", base_url=dashboard.url, app_id="sensor-grid")
    with pytest.raises(AssertionError, match=r"CargoHold.*not listed"):
        dd.wait_until_actor_type_count("CargoHold", 2, timeout="0.5s", base_url=dashboard.url,
                                       app_id="sensor-grid")


def test_actor_ids_for_app_sensor_grid(dashboard):
    assert dd.actor_ids("HullSensor", base_url=dashboard.url, app_id="sensor-grid") == ["node-a1"]


@pytest.mark.parametrize("actor, name, value, key", [
    (SENSOR_NEXT, "lastReading", 42, "sensor-grid||actors-next:HullSensor:node-a1:lastReading"),
    (SENSOR_CLASSIC, "firmware", "2.4", "sensor-grid||HullSensor||node-a1||firmware"),
], ids=["actors-next", "classic"])
def test_sensor_grid_actor_state(dashboard, actor, name, value, key):
    dashboard.sensor = actor
    kw = dict(base_url=dashboard.url, app_id="sensor-grid")
    assert dd.actor_state_value("HullSensor", "node-a1", name, **kw) == value
    assert dd.actor_state_key("HullSensor", "node-a1", name, **kw) == key


def test_sensor_grid_reminders_and_timers(dashboard):
    kw = dict(base_url=dashboard.url, app_id="sensor-grid")
    assert dd.actor_reminder_names("HullRepair", "repair-001", **kw) == ["CureComplete"]
    assert dd.actor_reminders("HullRepair", "repair-001", **kw) == [{"name": "CureComplete", "period": ""}]
    assert dd.actor_reminder_due_times("HullRepair", "repair-001", **kw) == {"CureComplete": "10s"}
    assert dd.actor_timer_names("HullRepair", "repair-001", **kw) == []
    assert dd.actor_timers("HullRepair", "repair-001", **kw) == []


def test_invoke_actor_via_dashboard_for_app_sensor_grid(dashboard):
    status, body = dd.invoke_actor_via_dashboard("HullSensor", "node-a1", "GetStatus",
                                                 base_url=dashboard.url, app_id="sensor-grid")
    assert (status, body) == (200, {"lastReading": 42})


def test_state_value_for_app_sensor_grid(dashboard):
    assert dd.state_value("reading-note", base_url=dashboard.url, app_id="sensor-grid") == "ok"


# --- workflow keywords ---

def test_purge_workflow_via_dashboard_sends_the_browser_body(dashboard):
    # The page tells the learner to click Purge via Dapr API on the workflow page.
    row = dd.purge_workflow_via_dashboard("engineering", "diag-001", base_url=dashboard.url)
    assert row["ok"] is True
    assert dashboard.purges == [
        {"ids": [{"appId": "engineering", "instanceId": "diag-001"}], "force": False}]


def test_purge_workflow_via_dashboard_can_force_delete(dashboard):
    # Force delete is the same endpoint with force=true: it bypasses the sidecar.
    dd.purge_workflow_via_dashboard("engineering", "repair-002", force=True, base_url=dashboard.url)
    assert dashboard.purges[-1]["force"] is True


def test_purge_workflow_via_dashboard_fails_when_the_run_is_unknown(dashboard):
    with pytest.raises(AssertionError, match="purge of nope-001 failed"):
        dd.purge_workflow_via_dashboard("engineering", "nope-001", base_url=dashboard.url)


def test_workflow_instances_follow_the_next_token(dashboard):
    rows = dd.workflow_instances("engineering", base_url=dashboard.url)
    assert rows == [
        {"instanceId": "diag-001", "name": "DiagnoseSensorWorkflow", "status": "Completed"},
        {"instanceId": "repair-002", "name": "HullRepairWorkflow", "status": "Running"},
        {"instanceId": "rollout-001", "name": "FirmwareRolloutWorkflow", "status": "Failed"},
    ]


def test_wait_until_workflow_status_returns_when_it_matches_ignoring_case(dashboard):
    dd.wait_until_workflow_status("engineering", "diag-001", "COMPLETED", timeout="2s", base_url=dashboard.url)


def test_wait_until_workflow_status_sees_a_later_change(dashboard):
    timer = threading.Timer(0.3, lambda: dashboard.workflows.update(
        {"repair-002": dict(WF_REPAIR_DOTNET, status="Completed")}))
    timer.start()
    dd.wait_until_workflow_status("engineering", "repair-002", "Completed", timeout="5s", base_url=dashboard.url)


def test_wait_until_workflow_status_times_out_naming_the_last_status(dashboard):
    with pytest.raises(AssertionError, match=r"repair-002.*Completed.*last status Running"):
        dd.wait_until_workflow_status("engineering", "repair-002", "Completed", timeout="0.5s",
                                      base_url=dashboard.url)


def test_wait_until_workflow_status_waits_for_an_instance_that_does_not_exist_yet(dashboard):
    with pytest.raises(AssertionError, match=r"nope.*not found"):
        dd.wait_until_workflow_status("engineering", "nope", "Running", timeout="0.5s", base_url=dashboard.url)


def test_workflow_history_event_types(dashboard):
    types = dd.workflow_history_event_types("engineering", "diag-001", base_url=dashboard.url)
    assert len(types) == 12
    assert types[1] == "ExecutionStarted" and types[-1] == "ExecutionCompleted"
    assert types.count("TaskScheduled") == 3 and types.count("OrchestratorStarted") == 4


def test_workflow_history_event_types_of_an_unknown_instance_fails(dashboard):
    with pytest.raises(AssertionError, match=r"nope.*404"):
        dd.workflow_history_event_types("engineering", "nope", base_url=dashboard.url)


# The Dashboard's customStatus is the stored bytes, a serialized protobuf StringValue: 0x0A, the
# length, then the text. The keyword returns the text with the framing stripped and a JSON string
# unquoted, so every language reads AWAITING_INSPECTION (the notes' two real examples).
@pytest.mark.parametrize("wf, expected", [
    (WF_REPAIR_PYTHON, "AWAITING_INSPECTION"),
    (WF_REPAIR_DOTNET, "AWAITING_INSPECTION"),
    (WF_REPAIR_CURING, ""),
    (WF_DIAG, ""),
], ids=["python-plain", "dotnet-json-string", "typescript-empty-string", "not-set"])
def test_workflow_custom_status_strips_the_wrapper_bytes(dashboard, wf, expected):
    dashboard.workflows["repair-002"] = wf
    assert dd.workflow_custom_status("engineering", "repair-002", base_url=dashboard.url) == expected


def test_workflow_custom_status_leaves_an_unframed_value_alone(dashboard):
    dashboard.workflows["repair-002"] = dict(WF_REPAIR_DOTNET, customStatus="CURING")
    assert dd.workflow_custom_status("engineering", "repair-002", base_url=dashboard.url) == "CURING"


def test_workflow_waiting_on_dotnet_is_the_open_countdown(dashboard):
    items = dd.workflow_waiting_on("engineering", "repair-002", base_url=dashboard.url)
    assert [(i["kind"], i["name"]) for i in items] == [("externalEvent", "InspectionPassed")]
    assert items[0]["offsetSeconds"] == pytest.approx(300.0, abs=0.1)


def test_workflow_waiting_on_python_has_an_event_wait_without_timeout_and_a_timer(dashboard):
    dashboard.workflows["repair-002"] = WF_REPAIR_PYTHON
    items = dd.workflow_waiting_on("engineering", "repair-002", base_url=dashboard.url)
    assert [(i["kind"], i["name"]) for i in items] == [("externalEvent", "InspectionPassed"), ("timer", "")]
    assert items[0]["fireAt"] is None and items[0]["offsetSeconds"] is None
    assert items[1]["offsetSeconds"] == pytest.approx(300.0, abs=0.1)


def test_workflow_waiting_on_during_the_cure_is_one_timer_of_about_ten_seconds(dashboard):
    dashboard.workflows["repair-002"] = WF_REPAIR_CURING
    items = dd.workflow_waiting_on("engineering", "repair-002", base_url=dashboard.url)
    assert [(i["kind"], i["name"]) for i in items] == [("timer", "")]
    assert items[0]["offsetSeconds"] == pytest.approx(10.0, abs=0.1)


def test_workflow_waiting_on_an_event_that_arrived_early_closes_the_wait(dashboard):
    # EventRaised sits before the wait in the stored order; the match ignores name case.
    dashboard.workflows["repair-002"] = WF_REPAIR_EARLY
    assert dd.workflow_waiting_on("engineering", "repair-002", base_url=dashboard.url) == []


def test_workflow_waiting_on_lists_open_activities_retries_and_child_workflows(dashboard):
    dashboard.workflows["rollout-002"] = WF_BUSY
    items = dd.workflow_waiting_on("engineering", "rollout-002", base_url=dashboard.url)
    assert [(i["kind"], i["name"]) for i in items] == [
        ("activityRetry", "InstallFirmwareActivity"),
        ("activity", "NotifyActivity"),
        ("childWorkflow", "ChildWorkflow"),
    ]


def test_workflow_waiting_on_is_empty_for_a_completed_instance(dashboard):
    assert dd.workflow_waiting_on("engineering", "diag-001", base_url=dashboard.url) == []
    # Python's timeout timer is still open in the history after the inspection, but the Dashboard
    # shows Waiting on only while Running or Suspended, and so does the keyword.
    dashboard.workflows["repair-002"] = dict(WF_REPAIR_PYTHON, status="Completed")
    assert dd.workflow_waiting_on("engineering", "repair-002", base_url=dashboard.url) == []


def test_workflow_waiting_on_counts_a_suspended_instance(dashboard):
    dashboard.workflows["repair-002"] = dict(WF_REPAIR_DOTNET, status="Suspended")
    assert len(dd.workflow_waiting_on("engineering", "repair-002", base_url=dashboard.url)) == 1

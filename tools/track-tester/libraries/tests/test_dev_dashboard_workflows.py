"""Tests for the workflow and application functions of dev_dashboard.py (dapr-agents suites).

A local HTTP server answers like Dapr Dev Dashboard 0.0.32; the bodies are trimmed copies of responses
recorded with the demos running (daily-work notes 2026-12-02-dapr-agents-spike.md).
"""
import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

import pytest

import dev_dashboard as dd

PARENT = "aaaa1111"
CHILD_1 = "aaaa1111:0001"
CHILD_2 = "aaaa1111:0002"
LISTS = {
    "workflow": [
        {"appId": "workflow", "instanceId": PARENT, "name": "support_workflow", "status": "Completed"},
    ],
    "triage-agent": [
        {"appId": "triage-agent", "instanceId": CHILD_1, "name": "dapr.agents.triage_agent.workflow",
         "status": "Completed", "parentInstanceId": PARENT},
        {"appId": "triage-agent", "instanceId": "other", "name": "dapr.agents.triage_agent.workflow",
         "status": "Running"},
    ],
    "expert-agent": [
        {"appId": "expert-agent", "instanceId": CHILD_2, "name": "dapr.agents.expert_agent.workflow",
         "status": "Completed", "parentInstanceId": PARENT},
    ],
}
DETAILS = {
    ("durable-agent", "bbbb2222"): {
        "appId": "durable-agent", "instanceId": "bbbb2222", "name": "dapr.agents.WeatherAgent.workflow",
        "status": "Completed",
        "history": [
            {"type": "OrchestratorStarted", "name": None},
            {"type": "ExecutionStarted", "name": "dapr.agents.WeatherAgent.workflow"},
            {"type": "TaskScheduled", "name": "dapr.agents.WeatherAgent.record_initial_entry"},
            {"type": "TaskCompleted", "name": None},
            {"type": "TaskScheduled", "name": "dapr.agents.WeatherAgent.call_llm"},
            {"type": "TaskScheduled", "name": "dapr.agents.WeatherAgent.run_tool"},
            {"type": "ExecutionCompleted", "name": None},
        ],
    },
    ("triage-agent", CHILD_1): {"appId": "triage-agent", "instanceId": CHILD_1,
                                "name": "dapr.agents.triage_agent.workflow", "status": "Completed", "history": []},
    ("durable-agent", "running1"): {"appId": "durable-agent", "instanceId": "running1",
                                   "name": "x", "status": "Running", "history": []},
}
APPS = [
    {"appId": "durable-agent", "health": "healthy", "appStatus": "running",
     "components": [{"name": "llm-provider", "type": "conversation.openai", "version": "v1"},
                    {"name": "local-secret-store", "type": "secretstores.local.file", "version": "v1"}]},
    {"appId": "workflow-llms", "health": "unhealthy", "appStatus": "starting", "components": []},
]


SUBSCRIPTIONS = [
    {"appId": "durable-agent-subscriber", "pubsubName": "agent-pubsub", "topic": "agents.broadcast",
     "type": "STREAMING", "reachable": True},
    {"appId": "durable-agent-subscriber", "pubsubName": "agent-pubsub", "topic": "weather.requests",
     "type": "STREAMING", "reachable": True},
]


def route(path, query):
    if path == "/api/subscriptions":
        return 200, SUBSCRIPTIONS
    if path == "/api/workflows":
        return 200, {"items": LISTS.get(query["appId"][0], [])}
    if path == "/api/workflows/appids":
        return 200, sorted(set(LISTS) | {"durable-agent"})
    parts = path.split("/")
    if len(parts) == 5 and parts[:3] == ["", "api", "workflows"]:
        detail = DETAILS.get((parts[3], parts[4]))
        return (200, detail) if detail else (404, {"error": "not found"})
    if path == "/api/apps":
        return 200, APPS
    for app in APPS:
        if path == f"/api/apps/{app['appId']}":
            return 200, app
    return 404, {"error": "no route"}


@pytest.fixture
def url():
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            parsed = urlparse(self.path)
            status, payload = route(parsed.path, parse_qs(parsed.query))
            data = json.dumps(payload).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    yield f"http://127.0.0.1:{server.server_address[1]}"
    server.shutdown()


def test_status_is_upper_case_and_found_without_an_app_id(url):
    assert dd.dashboard_workflow_status_of("bbbb2222", base_url=url) == "COMPLETED"
    assert dd.dashboard_workflow_status_of("running1", "durable-agent", base_url=url) == "RUNNING"


def test_status_of_a_child_instance_id_with_a_colon(url):
    # The Dashboard answers "workflow not found" for a %3A in the path: the colon stays as it is.
    assert dd.dashboard_workflow_status_of(CHILD_1, "triage-agent", base_url=url) == "COMPLETED"


def test_status_of_an_unknown_instance_fails(url):
    with pytest.raises(AssertionError, match="no workflow instance nope"):
        dd.dashboard_workflow_status_of("nope", base_url=url)


def test_activity_names_are_the_short_names_in_order(url):
    assert dd.dashboard_workflow_activity_names("bbbb2222", base_url=url) == [
        "record_initial_entry", "call_llm", "run_tool"]


def test_instance_list_filters_on_name_and_upper_cases_status(url):
    rows = dd.dashboard_workflow_instance_list("triage-agent", base_url=url)
    assert [(r["instanceId"], r["status"]) for r in rows] == [(CHILD_1, "COMPLETED"), ("other", "RUNNING")]
    assert dd.dashboard_workflow_instance_list("workflow", "support", base_url=url)[0]["instanceId"] == PARENT
    assert dd.dashboard_workflow_instance_list("workflow", "nothing", base_url=url) == []


def test_child_instances_are_found_across_apps(url):
    children = dd.dashboard_child_workflow_instances(PARENT, base_url=url)
    assert sorted(c["instanceId"] for c in children) == [CHILD_1, CHILD_2]
    assert {c["appId"] for c in children} == {"triage-agent", "expert-agent"}


def test_child_instances_can_be_limited_to_one_app(url):
    children = dd.dashboard_child_workflow_instances(PARENT, "triage-agent", base_url=url)
    assert [c["instanceId"] for c in children] == [CHILD_1]


def test_app_component_names(url):
    assert dd.dashboard_app_component_names("durable-agent", base_url=url) == ["llm-provider", "local-secret-store"]


def test_wait_until_app_is_healthy(url):
    dd.wait_until_dashboard_app_is_healthy("durable-agent", "2s", base_url=url)


def test_wait_until_app_is_healthy_times_out_naming_the_state(url):
    with pytest.raises(AssertionError, match=r"workflow-llms.*unhealthy"):
        dd.wait_until_dashboard_app_is_healthy("workflow-llms", "0.5s", base_url=url)
    with pytest.raises(AssertionError, match=r"ghost.*not listed"):
        dd.wait_until_dashboard_app_is_healthy("ghost", "0.5s", base_url=url)


def test_wait_until_app_subscribes(url):
    dd.wait_until_dashboard_app_subscribes("durable-agent-subscriber", "weather.requests", "2s", base_url=url)


def test_wait_until_app_subscribes_times_out_naming_the_subscriptions(url):
    with pytest.raises(AssertionError, match=r"no subscription to other\.topic.*durable-agent-subscriber:weather\.requests"):
        dd.wait_until_dashboard_app_subscribes("durable-agent-subscriber", "other.topic", "0.5s", base_url=url)

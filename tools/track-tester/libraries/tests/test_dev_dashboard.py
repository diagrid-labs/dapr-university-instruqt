"""Tests for dev_dashboard.py against a local HTTP server that answers like Dev Dashboard 0.0.32.

The bodies are trimmed copies of real responses, recorded with the actors demos running
(daily-work notes 2026-11-30-actors-track-dashboard.md).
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
RECORD = {"key": "operations||frenzy-hold-a", "kind": "app", "value": "1", "encoding": "text"}


class Dashboard:
    """Routes to bodies; `types` can be swapped while a test runs."""

    def __init__(self):
        self.types = TYPES
        self.actor = CLASSIC_ACTOR
        self.invocations = []

    def route(self, method, path, query, body):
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

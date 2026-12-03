"""Robot keywords that read the Dapr Dev Dashboard's API, for the dapr-actors suites.

The dapr-actors pages send learners to the Dev Dashboard to see their actors: the active count per
actor type, the IDs, each actor's state, reminders and timers, Invoke, and a plain state key on the
State page. These keywords read the same data from the Dashboard's own API, so a suite fails when
the Dashboard no longer shows what a page describes. The demos all run as the app `operations`.

The dapr-agents suites use the workflow and application functions at the end of the file
(dashboard_workflow_status_of and friends), which take any app ID.

The Dashboard URL comes from the DEV_DASHBOARD_URL environment variable, default
http://localhost:9090 (the sandbox's port; ci/setup-dapr-actors.sh starts it there too). Every
keyword also takes `base_url`. Requests send a loopback Host and Origin, as the lab's tab does.
"""
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request

from robot.utils import timestr_to_secs

ROBOT_LIBRARY_SCOPE = "GLOBAL"

APP_ID = "operations"
DEFAULT_URL = "http://localhost:9090"


def _base(base_url):
    return (base_url or os.environ.get("DEV_DASHBOARD_URL") or DEFAULT_URL).rstrip("/")


def _request(base_url, path, method="GET", payload=None):
    url = _base(base_url) + path
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    origin = urllib.parse.urlsplit(_base(base_url))
    req.add_header("Origin", f"{origin.scheme}://{origin.netloc}")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return resp.status, json.loads(resp.read() or b"null")
    except urllib.error.HTTPError as err:
        body = err.read()
        try:
            return err.code, json.loads(body or b"null")
        except ValueError:
            return err.code, body.decode(errors="replace")


def _get(base_url, path):
    status, body = _request(base_url, path)
    if status != 200:
        raise AssertionError(f"GET {path} answered {status}: {body}")
    return body


def _actor_path(actor_type, actor_id=None):
    path = f"/api/actors/{APP_ID}/{urllib.parse.quote(actor_type, safe='')}"
    if actor_id is not None:
        path += "/" + urllib.parse.quote(actor_id, safe="")
    return path


def _decode(text):
    try:
        return json.loads(text)
    except (TypeError, ValueError):
        return text


def wait_until_actor_type_count(actor_type, count, timeout="60s", base_url=None):
    """Poll the Actors page data until `actor_type` of app operations has `count` active actors."""
    deadline = time.monotonic() + timestr_to_secs(timeout)
    count = int(count)
    last = None
    while True:
        rows = _get(base_url, f"/api/actors?appId={APP_ID}") or []
        row = next((r for r in rows if r.get("type") == actor_type), None)
        last = None if row is None else row.get("count")
        if last == count:
            return
        if time.monotonic() >= deadline:
            seen = "not listed" if row is None else f"last count {last}"
            raise AssertionError(
                f"{actor_type} did not reach {count} active actors within {timeout}: {seen}")
        time.sleep(0.5)


def actor_ids(actor_type, base_url=None):
    """The actor IDs the actor type page lists, in its order."""
    return [i["id"] for i in _get(base_url, _actor_path(actor_type)).get("ids") or []]


def _state_entry(actor_type, actor_id, name, base_url):
    actor = _get(base_url, _actor_path(actor_type, actor_id))
    entries = actor.get("state") or []
    for entry in entries:
        if entry.get("name") == name:
            return entry
    names = ", ".join(e.get("name", "?") for e in entries) or "none"
    raise AssertionError(f"{actor_type} {actor_id} has no state named '{name}' (state: {names})")


def actor_state_value(actor_type, actor_id, name, base_url=None):
    """The value the actor page shows for one state entry, JSON-decoded (8, not "8")."""
    return _decode(_state_entry(actor_type, actor_id, name, base_url).get("preview"))


def actor_state_key(actor_type, actor_id, name, base_url=None):
    """The stored key the actor page shows for one state entry."""
    return _state_entry(actor_type, actor_id, name, base_url).get("key")


def actor_reminder_names(actor_type, actor_id, base_url=None):
    """The names in the actor page's Reminders section."""
    return [r["name"] for r in _get(base_url, _actor_path(actor_type, actor_id)).get("reminders") or []]


def actor_timer_names(actor_type, actor_id, base_url=None):
    """The names in the actor page's Timers section."""
    return [t["name"] for t in _get(base_url, _actor_path(actor_type, actor_id)).get("timers") or []]


def actor_timers(actor_type, actor_id, base_url=None):
    """The actor page's Timers section: one {"name", "period"} per timer."""
    timers = _get(base_url, _actor_path(actor_type, actor_id)).get("timers") or []
    return [{"name": t.get("name"), "period": t.get("period")} for t in timers]


def actor_reminders(actor_type, actor_id, base_url=None):
    """The actor page's Reminders section: one {"name", "period"} per reminder."""
    reminders = _get(base_url, _actor_path(actor_type, actor_id)).get("reminders") or []
    return [{"name": r.get("name"), "period": r.get("period")} for r in reminders]


def invoke_actor_via_dashboard(actor_type, actor_id, method, body="", base_url=None):
    """Call an actor method through the Dashboard's Invoke, as the dialog does (verb POST).

    Returns (status, body) where status is the sidecar's HTTP status and body is JSON-decoded.
    """
    path = _actor_path(actor_type, actor_id) + "/invoke"
    status, result = _request(base_url, path, "POST", {"method": method, "verb": "POST", "body": body or ""})
    if status != 200:
        raise AssertionError(f"Invoke {actor_type} {actor_id} {method} answered {status}: {result}")
    return result.get("status"), _decode(result.get("body"))


def state_value(key, base_url=None):
    """The value of app operations' plain state key `key`, as the State page shows it, JSON-decoded.

    Several stores named statestore can be listed (one per resources folder the Dashboard has
    seen); the key is looked up in the active ones.
    """
    full_key = f"{APP_ID}||{key}"
    stores = [s for s in _get(base_url, "/api/statestores") or [] if s.get("active")]
    for store in stores:
        query = urllib.parse.urlencode({"store": store["id"], "key": full_key})
        status, record = _request(base_url, f"/api/state/record?{query}")
        if status == 200 and record and record.get("key") == full_key:
            return _decode(record.get("value"))
    ids = ", ".join(s["id"] for s in stores) or "none"
    raise AssertionError(f"{full_key} not found in the active state stores ({ids})")


# --- Workflows and applications (dapr-agents suites) -------------------------------------------
# Endpoints and shapes recorded in the daily-work spike notes 2026-12-02-dapr-agents-spike.md
# (Dev Dashboard 0.0.32): GET /api/workflows?appId=..., GET /api/workflows/{appId}/{instanceId},
# GET /api/workflows/appids, GET /api/apps, GET /api/apps/{appId}.


def _workflow_items(app_id, base_url, extra=""):
    path = f"/api/workflows?appId={urllib.parse.quote(app_id, safe='')}&limit=200{extra}"
    body = _get(base_url, path) or {}
    return body.get("items") or []


def _app_ids_with_workflows(base_url):
    return _get(base_url, "/api/workflows/appids") or []


def _workflow_detail(instance_id, app_id, base_url):
    """The detail of one instance; with no app_id, the first app that knows the instance."""
    candidates = [app_id] if app_id else _app_ids_with_workflows(base_url)
    for candidate in candidates:
        status, body = _request(
            base_url, f"/api/workflows/{urllib.parse.quote(candidate, safe='')}/{urllib.parse.quote(instance_id, safe=':')}")
        if status == 200 and body:
            return body
    where = app_id or "any app"
    raise AssertionError(f"The Dashboard has no workflow instance {instance_id} for {where}")


def dashboard_workflow_status_of(instance_id, app_id=None, base_url=None):
    """The status pill for an instance, upper case as the Workflows page shows it (COMPLETED)."""
    return str(_workflow_detail(instance_id, app_id or None, base_url).get("status", "")).upper()


def dashboard_workflow_activity_names(instance_id, app_id=None, base_url=None):
    """The activity names in the instance's Events (TaskScheduled), in order.

    The Dashboard keeps the full name (dapr.agents.WeatherAgent.call_llm); the short name after the
    last dot is returned, which is what the pages say (call_llm, run_tool).
    """
    detail = _workflow_detail(instance_id, app_id or None, base_url)
    names = []
    for event in detail.get("history") or []:
        if event.get("type") == "TaskScheduled" and event.get("name"):
            names.append(event["name"].rsplit(".", 1)[-1])
    return names


def dashboard_workflow_instance_list(app_id, name_contains="", base_url=None):
    """The Workflows page's list for one app, newest first.

    One {"instanceId", "name", "status" (upper case), "parentInstanceId"} per instance, children
    included. `name_contains` keeps the instances whose workflow name contains it.
    """
    rows = []
    for item in _workflow_items(app_id, base_url):
        if name_contains and name_contains not in (item.get("name") or ""):
            continue
        rows.append({
            "instanceId": item.get("instanceId"),
            "name": item.get("name"),
            "status": str(item.get("status", "")).upper(),
            "parentInstanceId": item.get("parentInstanceId"),
            "appId": item.get("appId") or app_id,
        })
    return rows


def dashboard_child_workflow_instances(parent_id, app_id=None, base_url=None):
    """The child workflows of `parent_id`, from the app list's parentInstanceId links.

    A child may run in another app (demo 5's agents run in triage-agent and expert-agent, the
    parent in workflow), so with no app_id every app with workflows is searched.
    """
    apps = [app_id] if app_id else _app_ids_with_workflows(base_url)
    children = []
    for candidate in apps:
        for row in dashboard_workflow_instance_list(candidate, base_url=base_url):
            if row["parentInstanceId"] == parent_id:
                children.append(row)
    return children


def dashboard_app_component_names(app_id, base_url=None):
    """The component names the Components page lists for the app (llm-provider and so on)."""
    app = _get(base_url, f"/api/apps/{urllib.parse.quote(app_id, safe='')}")
    return [c["name"] for c in app.get("components") or []]


def wait_until_dashboard_app_is_healthy(app_id, timeout="120s", base_url=None):
    """Poll the Applications page data until the app is listed with health healthy."""
    deadline = time.monotonic() + timestr_to_secs(timeout)
    last = "not listed"
    while True:
        for app in _get(base_url, "/api/apps") or []:
            if app.get("appId") == app_id:
                last = f"health {app.get('health')}, app {app.get('appStatus')}"
                if app.get("health") == "healthy":
                    return
        if time.monotonic() >= deadline:
            raise AssertionError(f"{app_id} is not healthy on the Dashboard within {timeout}: {last}")
        time.sleep(1)


def wait_until_dashboard_app_subscribes(app_id, topic, timeout="120s", base_url=None):
    """Poll the Subscriptions page data until the app is listed as subscribed to the topic.

    The Applications page's health dot is green as soon as the sidecar is up (before the app has
    subscribed, and it never looks at the app when there is no app port), so it does not show that
    a published message will be delivered. The subscription appears only once the app has called
    runner.subscribe.
    """
    deadline = time.monotonic() + timestr_to_secs(timeout)
    seen = []
    while True:
        rows = _get(base_url, "/api/subscriptions") or []
        seen = sorted(f"{r.get('appId')}:{r.get('topic')}" for r in rows)
        if any(r.get("appId") == app_id and r.get("topic") == topic for r in rows):
            return
        if time.monotonic() >= deadline:
            raise AssertionError(
                f"{app_id} has no subscription to {topic} on the Dashboard within {timeout}; "
                f"subscriptions listed: {seen or 'none'}")
        time.sleep(1)

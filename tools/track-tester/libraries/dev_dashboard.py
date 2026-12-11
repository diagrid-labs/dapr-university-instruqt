"""Robot keywords that read the Dapr Dev Dashboard's API, for the dapr-actors and
dapr-workflows-actors suites.

The pages send learners to the Dapr Dev Dashboard to see their actors and workflows: the active count
per actor type, the IDs, each actor's state, reminders and timers, Invoke, a plain state key on the
State page, and on the Workflows page the instances, their status, custom status, event history
and the Waiting on list. These keywords read the same data from the Dashboard's own API, so a suite
fails when the Dashboard no longer shows what a page describes.

Every actor keyword takes `app_id`, the app whose actors it reads. The default is `operations`,
the app of the dapr-actors demos, so those suites need no change; the dapr-workflows-actors suites
pass `sensor-grid`. The workflow keywords take the app that hosts the workflows (`engineering`) as
their first argument.

The dapr-agents suites use the workflow and application functions at the end of the file
(dashboard_workflow_status_of and friends), which take any app ID.

The Dashboard URL comes from the DEV_DASHBOARD_URL environment variable, default
http://localhost:9090 (the sandbox's port; ci/setup-dapr-actors.sh and
ci/setup-dapr-workflows-actors.sh start it there too). Every keyword also takes `base_url`.
Requests send a loopback Host and Origin, as the lab's tab does.
"""
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request

from datetime import datetime

from robot.utils import timestr_to_secs

ROBOT_LIBRARY_SCOPE = "GLOBAL"

APP_ID = "operations"  # default `app_id` of the actor keywords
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


def _actor_path(actor_type, actor_id=None, app_id=APP_ID):
    path = f"/api/actors/{urllib.parse.quote(app_id, safe='')}/{urllib.parse.quote(actor_type, safe='')}"
    if actor_id is not None:
        path += "/" + urllib.parse.quote(actor_id, safe="")
    return path


def _decode(text):
    try:
        return json.loads(text)
    except (TypeError, ValueError):
        return text


def wait_until_actor_type_count(actor_type, count, timeout="60s", base_url=None, app_id=APP_ID):
    """Poll the Actors page data until `actor_type` of app `app_id` has `count` active actors."""
    deadline = time.monotonic() + timestr_to_secs(timeout)
    count = int(count)
    last = None
    while True:
        rows = _get(base_url, "/api/actors?" + urllib.parse.urlencode({"appId": app_id})) or []
        row = next((r for r in rows if r.get("type") == actor_type), None)
        last = None if row is None else row.get("count")
        if last == count:
            return
        if time.monotonic() >= deadline:
            seen = "not listed" if row is None else f"last count {last}"
            raise AssertionError(
                f"{actor_type} did not reach {count} active actors within {timeout}: {seen}")
        time.sleep(0.5)


def actor_ids(actor_type, base_url=None, app_id=APP_ID):
    """The actor IDs the actor type page lists, in its order."""
    return [i["id"] for i in _get(base_url, _actor_path(actor_type, app_id=app_id)).get("ids") or []]


def _state_entry(actor_type, actor_id, name, base_url, app_id):
    actor = _get(base_url, _actor_path(actor_type, actor_id, app_id))
    entries = actor.get("state") or []
    for entry in entries:
        if entry.get("name") == name:
            return entry
    names = ", ".join(e.get("name", "?") for e in entries) or "none"
    raise AssertionError(f"{actor_type} {actor_id} has no state named '{name}' (state: {names})")


def actor_state_value(actor_type, actor_id, name, base_url=None, app_id=APP_ID):
    """The value the actor page shows for one state entry, JSON-decoded (8, not "8")."""
    return _decode(_state_entry(actor_type, actor_id, name, base_url, app_id).get("preview"))


def actor_state_key(actor_type, actor_id, name, base_url=None, app_id=APP_ID):
    """The stored key the actor page shows for one state entry."""
    return _state_entry(actor_type, actor_id, name, base_url, app_id).get("key")


def actor_reminder_names(actor_type, actor_id, base_url=None, app_id=APP_ID):
    """The names in the actor page's Reminders section."""
    return [r["name"] for r in _get(base_url, _actor_path(actor_type, actor_id, app_id)).get("reminders") or []]


def actor_timer_names(actor_type, actor_id, base_url=None, app_id=APP_ID):
    """The names in the actor page's Timers section."""
    return [t["name"] for t in _get(base_url, _actor_path(actor_type, actor_id, app_id)).get("timers") or []]


def actor_timers(actor_type, actor_id, base_url=None, app_id=APP_ID):
    """The actor page's Timers section: one {"name", "period"} per timer."""
    timers = _get(base_url, _actor_path(actor_type, actor_id, app_id)).get("timers") or []
    return [{"name": t.get("name"), "period": t.get("period")} for t in timers]


def actor_reminders(actor_type, actor_id, base_url=None, app_id=APP_ID):
    """The actor page's Reminders section: one {"name", "period"} per reminder."""
    reminders = _get(base_url, _actor_path(actor_type, actor_id, app_id)).get("reminders") or []
    return [{"name": r.get("name"), "period": r.get("period")} for r in reminders]


def actor_reminder_due_times(actor_type, actor_id, base_url=None, app_id=APP_ID):
    """The Due column of the actor page's Reminders section: {name: dueTime}."""
    reminders = _get(base_url, _actor_path(actor_type, actor_id, app_id)).get("reminders") or []
    return {r.get("name"): r.get("dueTime") for r in reminders}


def invoke_actor_via_dashboard(actor_type, actor_id, method, body="", base_url=None, app_id=APP_ID):
    """Call an actor method through the Dashboard's Invoke, as the dialog does (verb POST).

    Returns (status, body) where status is the sidecar's HTTP status and body is JSON-decoded.
    """
    path = _actor_path(actor_type, actor_id, app_id) + "/invoke"
    status, result = _request(base_url, path, "POST", {"method": method, "verb": "POST", "body": body or ""})
    if status != 200:
        raise AssertionError(f"Invoke {actor_type} {actor_id} {method} answered {status}: {result}")
    return result.get("status"), _decode(result.get("body"))


def state_value(key, base_url=None, app_id=APP_ID):
    """The value of app `app_id`'s plain state key `key`, as the State page shows it, JSON-decoded.

    Several stores named statestore can be listed (one per resources folder the Dashboard has
    seen); the key is looked up in the active ones.
    """
    full_key = f"{app_id}||{key}"
    stores = [s for s in _get(base_url, "/api/statestores") or [] if s.get("active")]
    for store in stores:
        query = urllib.parse.urlencode({"store": store["id"], "key": full_key})
        status, record = _request(base_url, f"/api/state/record?{query}")
        if status == 200 and record and record.get("key") == full_key:
            return _decode(record.get("value"))
    ids = ", ".join(s["id"] for s in stores) or "none"
    raise AssertionError(f"{full_key} not found in the active state stores ({ids})")


# --- Workflows page (Dapr Dev Dashboard 0.0.32; field names from the workflows-actors notes) ---

def _workflow_path(app_id, instance_id):
    return (f"/api/workflows/{urllib.parse.quote(app_id, safe='')}"
            f"/{urllib.parse.quote(instance_id, safe='')}")


def workflow_instances(app_id, base_url=None):
    """The Workflows list for `app_id`, newest first as the Dashboard returns it.

    One {"instanceId", "name", "status"} per instance (status is the Dashboard's, capitalised:
    Running, Completed, ...). Follows `nextToken` (sent back as `page`) until the list ends.
    """
    rows, page = [], None
    while True:
        query = {"appId": app_id, "limit": "500"}
        if page:
            query["page"] = page
        body = _get(base_url, "/api/workflows?" + urllib.parse.urlencode(query)) or {}
        rows += [{"instanceId": i.get("instanceId"), "name": i.get("name"), "status": i.get("status")}
                 for i in body.get("items") or []]
        page = body.get("nextToken")
        if not page:
            return rows


def _workflow(app_id, instance_id, base_url):
    return _get(base_url, _workflow_path(app_id, instance_id))


def wait_until_workflow_status(app_id, instance_id, status, timeout="60s", base_url=None):
    """Poll the workflow page data until the instance has `status` (Running, Completed, ...; any case)."""
    deadline = time.monotonic() + timestr_to_secs(timeout)
    wanted = status.lower()
    while True:
        code, body = _request(base_url, _workflow_path(app_id, instance_id))
        last = None
        if code == 200 and isinstance(body, dict):
            last = body.get("status")
            if (last or "").lower() == wanted:
                return
        if time.monotonic() >= deadline:
            seen = "not found" if last is None else f"last status {last}"
            raise AssertionError(
                f"{app_id} workflow {instance_id} did not reach {status} within {timeout}: {seen}")
        time.sleep(0.5)


def purge_workflow_via_dashboard(app_id, instance_id, force=False, base_url=None):
    """Remove a finished workflow's history, as the workflow page's buttons do.

    `force=False` is **Purge via Dapr API**, which goes through the app's sidecar, so the app has to
    be running. `force=True` is **Force delete**, which writes to the state store itself and works
    without the app. Both post to the Dashboard's own purge endpoint, with the same body the
    browser sends.
    """
    payload = {"ids": [{"appId": app_id, "instanceId": instance_id}], "force": bool(force)}
    status, result = _request(base_url, "/api/workflows/purge", "POST", payload)
    if status != 200:
        raise AssertionError(f"purge of {instance_id} answered {status}: {result}")
    row = next((r for r in result or [] if r.get("instanceId") == instance_id), None)
    if row is None:
        raise AssertionError(f"purge of {instance_id} answered without a row for it: {result}")
    if not row.get("ok"):
        raise AssertionError(f"purge of {instance_id} failed: {row.get('error') or row}")
    return row


def workflow_history_event_types(app_id, instance_id, base_url=None):
    """The `type` of every event in the instance's history, in stored order (Event history rows)."""
    return [e.get("type") for e in _workflow(app_id, instance_id, base_url).get("history") or []]


def _unwrap_custom_status(raw):
    """The custom status text, without the protobuf wrapper the Dashboard API leaves on it.

    GET /api/workflows/.../{id} returns `customStatus` as the bytes the store holds: a serialized
    protobuf StringValue, 0x0A, a varint length, then the text (Dashboard 0.0.32 bug, store path;
    the sidecar path decodes it). Python gives "\\n\\u0013AWAITING_INSPECTION", the other SDKs store
    a JSON string and give "\\n\\u0015\\"AWAITING_INSPECTION\\"". This strips the framing when it
    parses cleanly (the length matches the rest) and unquotes a JSON string, so every language
    reads AWAITING_INSPECTION and an unset status or an empty string reads "". A value without the
    framing, which a fixed Dashboard returns, is returned as it is. Suites compare the result with
    equality instead of `contains`.
    """
    if not raw:
        return ""
    data = raw.encode("utf-8")
    text = raw
    if data[:1] == b"\x0a":
        length = shift = 0
        pos = 1
        while pos < len(data):
            byte = data[pos]
            length |= (byte & 0x7F) << shift
            pos += 1
            if not byte & 0x80:
                break
            shift += 7
        if pos <= len(data) and len(data) - pos == length:
            text = data[pos:].decode("utf-8", errors="replace")
    if text.startswith('"'):
        try:
            decoded = json.loads(text)
            if isinstance(decoded, str):
                return decoded
        except ValueError:
            pass
    return text


def workflow_custom_status(app_id, instance_id, base_url=None):
    """The instance's custom status as a plain string ("" when unset), wrapper bytes removed."""
    return _unwrap_custom_status(_workflow(app_id, instance_id, base_url).get("customStatus"))


_START_TYPES = {"TaskScheduled", "TimerCreated", "SubOrchestrationCreated"}
_END_TYPES = {"TaskCompleted", "TaskFailed", "TimerFired",
              "SubOrchestrationCompleted", "SubOrchestrationFailed"}


def _parse_time(value):
    return datetime.fromisoformat(value) if value else None


def workflow_waiting_on(app_id, instance_id, base_url=None):
    """The open items of the workflow page's Waiting on list, computed from the history.

    The Dashboard has no API field for it; its page derives it in the browser (web/src/lib/
    openItems.ts, pairing.ts), and this does the same. Empty unless the status is Running or
    Suspended, as on the page. An event is a start if it is a TaskScheduled, TimerCreated or
    SubOrchestrationCreated; it is closed by an end event (TaskCompleted, TaskFailed, TimerFired,
    SubOrchestrationCompleted, SubOrchestrationFailed) whose `scheduledId` is the start's
    `sequenceId`. A TimerCreated whose timerOrigin kind is externalEvent is also closed by the
    oldest unused EventRaised of the same name (any case, anywhere in the stored order).

    Returns one dict per open item, in history order: `kind` (activity, timer, externalEvent,
    activityRetry, childWorkflow or childWorkflowRetry), `name` (activity, event or child workflow
    name; "" for a plain timer), `fireAt` (the timer's ISO time or None) and `offsetSeconds`
    (fireAt minus that TimerCreated's own timestamp, or None). A timer with no fireAt, such as
    Python's event wait without a timeout, is open with offsetSeconds None.
    """
    wf = _workflow(app_id, instance_id, base_url)
    if (wf.get("status") or "").lower() not in ("running", "suspended"):
        return []
    history = wf.get("history") or []
    closed = {e.get("scheduledId") for e in history
              if e.get("type") in _END_TYPES and e.get("scheduledId") is not None}
    raised = [e for e in history if e.get("type") == "EventRaised"]
    used = set()
    activity_by_exec = {e.get("taskExecutionId"): e.get("name") for e in history
                        if e.get("type") == "TaskScheduled" and e.get("taskExecutionId")}
    child_by_id = {e.get("instanceId"): e.get("name") for e in history
                   if e.get("type") == "SubOrchestrationCreated" and e.get("instanceId")}
    items = []
    for event in history:
        kind_of_event = event.get("type")
        if kind_of_event not in _START_TYPES or event.get("sequenceId", -1) < 0:
            continue
        if event.get("sequenceId") in closed:
            continue
        origin = event.get("timerOrigin") or {}
        origin_kind = origin.get("kind")
        fire_at = event.get("fireAt")
        offset = None
        if fire_at and event.get("timestamp"):
            offset = (_parse_time(fire_at) - _parse_time(event["timestamp"])).total_seconds()
        if kind_of_event == "TaskScheduled":
            kind, name = "activity", event.get("name") or ""
        elif kind_of_event == "SubOrchestrationCreated":
            kind, name = "childWorkflow", event.get("name") or event.get("instanceId") or ""
        elif origin_kind == "externalEvent":
            wanted = (origin.get("eventName") or "").lower()
            match = next((i for i, r in enumerate(raised)
                          if i not in used and (r.get("name") or "").lower() == wanted), None)
            if match is not None:
                used.add(match)
                continue
            kind, name = "externalEvent", origin.get("eventName") or ""
        elif origin_kind == "activityRetry":
            kind, name = "activityRetry", activity_by_exec.get(origin.get("taskExecutionId"), "")
        elif origin_kind == "childWorkflowRetry":
            kind = "childWorkflowRetry"
            name = child_by_id.get(origin.get("instanceId")) or origin.get("instanceId") or ""
        else:
            kind, name = "timer", ""
        items.append({"kind": kind, "name": name, "fireAt": fire_at, "offsetSeconds": offset})
    return items


# --- Workflows and applications (dapr-agents suites) -------------------------------------------
# Endpoints and shapes recorded in the daily-work spike notes 2026-12-02-dapr-agents-spike.md
# (Dapr Dev Dashboard 0.0.32): GET /api/workflows?appId=..., GET /api/workflows/{appId}/{instanceId},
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

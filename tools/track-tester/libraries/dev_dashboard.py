"""Robot keywords that read the Dapr Dev Dashboard's API, for the dapr-actors suites.

The dapr-actors pages send learners to the Dev Dashboard to see their actors: the active count per
actor type, the IDs, each actor's state, reminders and timers, Invoke, and a plain state key on the
State page. These keywords read the same data from the Dashboard's own API, so a suite fails when
the Dashboard no longer shows what a page describes. The demos all run as the app `operations`.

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

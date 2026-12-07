"""Shared variables for the dapr-workflows-actors track suites.

TRACKS_SRC_DIR resolves (in order): the TRACKS_SRC_DIR environment variable if set
(used by CI and by local runs pointing at an existing checkout), otherwise
~/university-labs expanded to an absolute path (where ci/setup-dapr-workflows-actors.sh
and the module's sandbox setup clone the demo repo).
"""
import os

TRACKS_SRC_DIR = os.environ.get("TRACKS_SRC_DIR") or os.path.expanduser("~/university-labs")
WA_BASE = os.path.join(TRACKS_SRC_DIR, "workflows-actors")
# Every demo runs the same two apps on the same ports in every language: `sensor-grid` hosts the
# actors, `engineering` the workflows. .NET sensor-grid also listens on 5602, the actor channel
# its sidecar calls over gRPC.
SENSOR_URL = "http://localhost:5601"
ENG_URL = "http://localhost:5301"
SENSOR_DAPR_HTTP_PORT = 3560
SENSOR_DAPR_GRPC_PORT = 50360
ENG_DAPR_HTTP_PORT = 3530
ENG_DAPR_GRPC_PORT = 50330
DOTNET_ACTOR_PORT = 5602
# The Dapr Dev Dashboard the suites check (libraries/dev_dashboard.py reads the same variable). The
# actor keywords take app_id sensor-grid, the workflow keywords app engineering.
DEV_DASHBOARD_URL = os.environ.get("DEV_DASHBOARD_URL") or "http://localhost:9090"
SENSOR_APP = "sensor-grid"
ENG_APP = "engineering"
# The clean start every page runs first, in the Dapr CLI window: it deletes app sensor-grid's keys
# from the dapr init Redis and the HullRepair reminders from the Scheduler. Kept here verbatim so
# the suites run exactly what the pages show.
CLEAN_START_REDIS = (
    "docker exec dapr_redis sh -c \"redis-cli --scan --pattern 'sensor-grid||*' | xargs -r redis-cli DEL\""
)
CLEAN_START_SCHEDULER = "dapr scheduler delete-all actor/HullRepair"
# The workflow instance IDs this track starts begin with one of these. Suites clean up only these
# (never `purge --all`: the Dapr instance can be shared with other terminals or tracks).
TRACK_WF_PREFIXES = ["diag-", "rollout-", "repair-", "reading-"]
# Demo folders per language, relative to WA_BASE. They follow each language's own convention:
# PascalCase for .NET (matching the .csproj; apps SensorGrid and Engineering), kebab-case for
# Python, Java and TypeScript (apps sensor-grid and engineering). Use them as
# ${DEMO1}[${lang}], e.g. ${WA_BASE}/${DEMO1}[python].
DEMO1 = {
    "dotnet": "dotnet/Demo1-ThingAndProcess",
    "python": "python/demo1-thing-and-process",
    "java": "java/demo1-thing-and-process",
    "typescript": "typescript/demo1-thing-and-process",
}
DEMO2 = {
    "dotnet": "dotnet/Demo2-CrashHalfway",
    "python": "python/demo2-crash-halfway",
    "java": "java/demo2-crash-halfway",
    "typescript": "typescript/demo2-crash-halfway",
}
DEMO3 = {
    "dotnet": "dotnet/Demo3-TelemetryFirehose",
    "python": "python/demo3-telemetry-firehose",
    "java": "java/demo3-telemetry-firehose",
    "typescript": "typescript/demo3-telemetry-firehose",
}
DEMO4 = {
    "dotnet": "dotnet/Demo4-Waiting",
    "python": "python/demo4-waiting",
    "java": "java/demo4-waiting",
    "typescript": "typescript/demo4-waiting",
}
DEMO5 = {
    "dotnet": "dotnet/Demo5-BetterTogether",
    "python": "python/demo5-better-together",
    "java": "java/demo5-better-together",
    "typescript": "typescript/demo5-better-together",
}

"""Shared variables for the dapr-actors track suites.

TRACKS_SRC_DIR resolves (in order): the TRACKS_SRC_DIR environment variable if set
(used by CI and by local runs pointing at an existing checkout), otherwise
~/university-labs expanded to an absolute path (where ci/setup-dapr-actors.sh
and the module's sandbox setup clone the demo repo).
"""
import os

TRACKS_SRC_DIR = os.environ.get("TRACKS_SRC_DIR") or os.path.expanduser("~/university-labs")
ACTORS_BASE = os.path.join(TRACKS_SRC_DIR, "actors")
# Every demo runs the same app (ID operations) on the same ports in every language. .NET also
# listens on 5402, the actor channel its sidecar calls over gRPC.
APP_URL = "http://localhost:5401"
DAPR_HTTP_PORT = 3540
DAPR_GRPC_PORT = 50340
DOTNET_ACTOR_PORT = 5402
# The Dapr Dev Dashboard the suites check (libraries/dev_dashboard.py reads the same variable).
DEV_DASHBOARD_URL = os.environ.get("DEV_DASHBOARD_URL") or "http://localhost:9090"
# The clean start every page runs first, in the Dapr CLI window: it deletes app operations' keys
# from the dapr init Redis and the Demo 4 reminders from the Scheduler. Kept here verbatim so the
# suites run exactly what the pages show.
CLEAN_START_REDIS = (
    "docker exec dapr_redis sh -c \"redis-cli --scan --pattern 'operations||*' | xargs -r redis-cli DEL\""
)
CLEAN_START_SCHEDULER = "dapr scheduler delete-all actor/LifeSupport"
# Demo folders per language, relative to ACTORS_BASE. They follow each language's own convention:
# PascalCase for .NET (matching the .csproj), kebab-case for Python, Java and TypeScript. Use them
# as ${DEMO1}[${lang}], e.g. ${ACTORS_BASE}/${DEMO1}[python].
DEMO1 = {
    "dotnet": "dotnet/Demo1-CargoHolds",
    "python": "python/demo1-cargo-holds",
    "java": "java/demo1-cargo-holds",
    "typescript": "typescript/demo1-cargo-holds",
}
DEMO2 = {
    "dotnet": "dotnet/Demo2-LoadingFrenzy",
    "python": "python/demo2-loading-frenzy",
    "java": "java/demo2-loading-frenzy",
    "typescript": "typescript/demo2-loading-frenzy",
}
DEMO3 = {
    "dotnet": "dotnet/Demo3-Quartermaster",
    "python": "python/demo3-quartermaster",
    "java": "java/demo3-quartermaster",
    "typescript": "typescript/demo3-quartermaster",
}
DEMO4 = {
    "dotnet": "dotnet/Demo4-LifeSupport",
    "python": "python/demo4-life-support",
    "java": "java/demo4-life-support",
    "typescript": "typescript/demo4-life-support",
}
# The get-crates method as each SDK registers it, for the Dashboard's Invoke (page 3).
GET_CRATES_METHOD = {
    "dotnet": "GetCrates",
    "python": "get_crates",
    "java": "getCrates",
    "typescript": "getCrates",
}

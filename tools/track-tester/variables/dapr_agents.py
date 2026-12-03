"""Shared variables for the dapr-agents track suites.

TRACKS_SRC_DIR resolves (in order): the TRACKS_SRC_DIR environment variable if set (used by CI and
by local runs pointing at an existing checkout), otherwise ~/university-labs expanded to an
absolute path (where ci/setup-dapr-agents.sh and the module's sandbox setup clone the demo repo).
"""
import os

TRACKS_SRC_DIR = os.environ.get("TRACKS_SRC_DIR") or os.path.expanduser("~/university-labs")
AGENTS_BASE = os.path.join(TRACKS_SRC_DIR, "agents", "python")
# Demo folders, relative to AGENTS_BASE (and the folder each page's `cd` goes to).
DEMO1 = "demo1-llm-client"
DEMO2 = "demo2-durable-agent-http"
DEMO3 = "demo3-durable-agent-pubsub"
DEMO4 = "demo4-workflow-llm"
DEMO5 = "demo5-workflow-agents"
# Demos 2 and 5 serve the agent's HTTP endpoints on this port (demo 5: the triage agent; the
# expert agent uses 5502). The Dapr HTTP ports are 3550-3552.
AGENT_URL = "http://localhost:5501"
# The Dev Dashboard the suites check (libraries/dev_dashboard.py reads the same variable).
DEV_DASHBOARD_URL = os.environ.get("DEV_DASHBOARD_URL") or "http://localhost:9090"
# The clean start pages 2, 3 and 5 run first, in the Dapr CLI window: it deletes the agents'
# entries from the agent-registry store (Redis keys agents:*), so agents of an earlier demo are not
# loaded as tools. Kept here verbatim so the suites run exactly what the pages show.
CLEAN_START_REGISTRY = (
    "docker exec dapr_redis sh -c \"redis-cli --scan --pattern 'agents:*' | xargs -r redis-cli DEL\""
)

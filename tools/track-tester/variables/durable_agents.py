"""Shared variables for the durable-agents track suites.

**The folder dicts here are keyed by FRAMEWORK, not by language.** Every other variables file in
this directory is per-language (dotnet/python/java/typescript), and a reader will assume this one
is too. This track is Python only, and what varies instead is the agent framework: crewai,
langgraph or strands. The learner picks one on page 1 and stays with it.

TRACKS_SRC_DIR resolves (in order): the TRACKS_SRC_DIR environment variable if set (used by CI
and by local runs pointing at an existing checkout), otherwise ~/university-labs expanded to an
absolute path (where ci/setup-durable-agents.sh and the module's sandbox setup clone the demo
repo).
"""
import os

TRACKS_SRC_DIR = os.environ.get("TRACKS_SRC_DIR") or os.path.expanduser("~/university-labs")
DA_BASE = os.path.join(TRACKS_SRC_DIR, "durable-agents")

# All three frameworks run the same app ID on the same port, on purpose: the track is about the
# agent being the same shape everywhere. It also means a learner switching framework must delete
# the agent first -- page 2 says so.
APP_URL = "http://localhost:5601"
APP_ID = "damage-control"

# The line to wait for before posting anything. NOT "Uvicorn running": uvicorn listens 2 to 6
# seconds before the workflow backend accepts work, and posting on the uvicorn line failed 9 of 9
# times in Part A. The app prints this one from a probe that creates a workflow through Diagrid,
# waits for it to be accepted, then terminates and purges it.
READY_LINE = "READY: damage-control accepts runs"

# The instance ID the learner chooses on pages 3 and 4, and the repair order ID derived from the
# deck 7 fault. ORDER_ID is derived from the fault ID rather than generated, which is what makes
# order_repair idempotent and so safe to replay.
INSTANCE_ID = "fault-4471"
FAULT_ID = "deck7-plating"
ORDER_ID = "RO-6812"

# Demo folders per framework, relative to DA_BASE. The app folder is always
# <framework>/<demo>/damage-control; the run file sits one level above it, next to the app folder.
# Use them as ${DEMO1}[${framework}], e.g. ${DA_BASE}/${DEMO1}[langgraph].
DEMO1 = {
    "crewai": "crewai/demo1-damage-control",
    "langgraph": "langgraph/demo1-damage-control",
    "strands": "strands/demo1-damage-control",
}
DEMO2 = {
    "crewai": "crewai/demo2-crash-recovery",
    "langgraph": "langgraph/demo2-crash-recovery",
    "strands": "strands/demo2-crash-recovery",
}

# The run file inside each demo folder. Identical in every framework.
RUN_FILE_DEMO1 = "dev-damage-control.yaml"
RUN_FILE_DEMO2 = "dev-crash-recovery.yaml"

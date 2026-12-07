#!/usr/bin/env bash
# Spike setup. Two jobs, both of which are also Part C questions:
# does the Diagrid CLI install unattended in this image, and how long does uv sync take
# with the warmed cache.
set -euo pipefail

echo "dev-run-spike: installing the Diagrid CLI"
# The command catalyst-101 gives learners, run unattended here instead. The real lab will
# not do this at all -- Part C bakes the CLI into the image -- so treat a failure here as
# information about the image, not as a lab bug.
curl -fsSL -o- https://downloads.diagrid.io/cli/install.sh | bash
mv ./diagrid /usr/local/bin/diagrid
chmod +x /usr/local/bin/diagrid
/usr/local/bin/diagrid version || true

# A placeholder key, on purpose. The app refuses to start without OPENAI_API_KEY set, but
# the thing this spike measures -- the READY line -- costs no OpenAI call: the readiness
# probe creates and purges a workflow through Diagrid and never reaches the model. A real
# key is only needed for the optional POST /agent/run at the end.
DEMO=/root/university-labs/durable-agents/langgraph/demo1-damage-control/damage-control
echo 'OPENAI_API_KEY=sk-placeholder-not-a-real-key' > "$DEMO/.env"

echo "dev-run-spike: pre-building the LangGraph demo 1 app"
( cd "$DEMO" && uv sync ) >/var/log/lab-prebuild.log 2>&1 &

echo "dev-run-spike: setup done"

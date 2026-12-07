# shellcheck shell=bash
# Lab-specific setup for dapr-agents. The dapr-sandbox module builds the VM startup script as
# `( export <inputs>; source /usr/local/lib/dapr-sandbox/sandbox-setup.sh; <this lab script> )`
# under `set -euo pipefail`, and writes the ready marker itself once the subshell succeeds. So the
# module's shared setup has already run when this file starts: Docker is up, DNS and outbound HTTPS
# work, the demo repo is cloned at the pinned ref, the Editor and Dapr Dev Dashboard run, and
# `dapr init` is done. Available here: the functions `log`, `die`, `bounded`, `wait_for_docker`
# and the variables HOME, TRACKS_SRC_DIR, LAB_SETUP_LOG. -e/-u/pipefail are inherited, `exit` only
# leaves the subshell, and nothing here may touch the marker.
#
# Two jobs:
#   1. Write agents/python/secrets.json from the OpenAI key, which the Instruqt team secret
#      supplies through the template placeholder on the OPENAI_KEY line (versions.hcl renders it
#      with `template_file`; Handlebars, so this file may contain no other double-brace text).
#      The key is never printed, logged or traced. If it is empty, the lab still starts: a warning
#      is logged, no secrets.json is written and a marker file is left for page 1 to point at.
#   2. Pre-build the demo apps in the background (`uv sync`).
# Safe to re-run.
: "${TRACKS_SRC_DIR:?TRACKS_SRC_DIR must be set (set by the module sandbox-setup.sh)}"

AGENTS_BASE="$TRACKS_SRC_DIR/agents/python"
if [ ! -d "$AGENTS_BASE" ]; then
    die "$AGENTS_BASE not found. Is $TRACKS_SRC_DIR a current clone of diagrid-labs/university-labs?"
fi

set +x
OPENAI_KEY='{{OPENAI_API_KEY}}'
KEY_MARKER="${LAB_OPENAI_KEY_MARKER:-/var/lib/lab-setup/openai-key-missing}"
if [ -n "$OPENAI_KEY" ]; then
    # The key goes through stdin, never through an argument or the environment of a logged command.
    (umask 077 && printf '%s' "$OPENAI_KEY" | python3 -c '
import json, sys
with open(sys.argv[1], "w") as f:
    json.dump({"openai-api-key": sys.stdin.read()}, f)
' "$AGENTS_BASE/secrets.json")
    rm -f "$KEY_MARKER" 2>/dev/null || true
    log "wrote $AGENTS_BASE/secrets.json"
else
    log "WARNING: the OPENAI_API_KEY team secret is empty, so secrets.json was not written. The demos cannot call OpenAI."
    mkdir -p "$(dirname "$KEY_MARKER")" 2>/dev/null || true
    : >"$KEY_MARKER" 2>/dev/null || log "WARNING: could not write the marker $KEY_MARKER"
fi
OPENAI_KEY=''

# Pre-build every app of demos 1 to 5 in a fully detached background job (own stdin, stdout and
# stderr), so the sandbox reports ready without waiting for the builds: demo 1 first (page 1),
# then the demos in page order. Each demo folder holds one app folder per app (demo 5 has three).
# A learner who runs `dapr run -f .` before a build has finished only waits for that build. A
# failed build is logged and never fails the lab.
# Progress: `tail -f /var/log/lab-prebuild.log`.
PREBUILD_LOG="${LAB_PREBUILD_LOG:-/var/log/lab-prebuild.log}"
touch "$PREBUILD_LOG" 2>/dev/null || PREBUILD_LOG=/dev/null
nohup bash -s -- "$AGENTS_BASE" >>"$PREBUILD_LOG" 2>&1 <<'PREBUILD' &
base="$1"
for demo in "$base"/demo*/; do
    for app in "$demo"*/; do
        if [ -f "${app}pyproject.toml" ]; then
            echo "$(date -u +%H:%M:%S) == ${app%/}: uv sync"
            (cd "${app%/}" && uv sync </dev/null) || echo "WARN: build failed in ${app%/}"
        fi
    done
done
echo "$(date -u +%H:%M:%S) == prebuild done"
PREBUILD
log "demo pre-build started in the background (/var/log/lab-prebuild.log)"
log "done after ${SECONDS}s"

# shellcheck shell=bash
# Lab-specific setup for durable-agents. The dapr-sandbox module builds the VM startup script as
# `( export <inputs>; source /usr/local/lib/dapr-sandbox/sandbox-setup.sh; <this lab script> )`
# under `set -euo pipefail`, and writes the ready marker itself once the subshell succeeds. So the
# module's shared setup has already run when this file starts: DNS and outbound HTTPS work, the
# demo repo is cloned at the pinned ref, and the Editor runs. Available here: the functions `log`,
# `die`, `bounded`, `wait_for_docker` and the variables HOME, TRACKS_SRC_DIR, LAB_SETUP_LOG.
# -e/-u/pipefail are inherited, `exit` only leaves the subshell, and nothing here may touch the
# marker.
#
# This lab is in the module's `diagrid` mode, so there is no Docker wait, no Dapr Dev Dashboard
# and no `dapr init`: the workflow backend is the managed one in the learner's own Diagrid
# project. The module also sets DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK there, so this script
# must not set it again.
#
# Two jobs, and nothing else: put the OpenAI key in the learner's environment, and pre-build the
# six demo apps in the background. Safe to re-run.
: "${TRACKS_SRC_DIR:?TRACKS_SRC_DIR must be set (set by the module sandbox-setup.sh)}"

DA_BASE="$TRACKS_SRC_DIR/durable-agents"
if [ ! -d "$DA_BASE" ]; then
    die "$DA_BASE not found. Is $TRACKS_SRC_DIR a current clone of diagrid-labs/university-labs?"
fi

# --- 1. The OpenAI key ---------------------------------------------------------------------
#
# The six demo apps call os.environ.get("OPENAI_API_KEY") directly. None of them imports
# python-dotenv, so writing a .env file in the app folder does nothing at all -- the DEV-1032
# spike did exactly that and the app still stopped with "OPENAI_API_KEY is not set". The 1.0
# agent tracks' setup.sh pattern does not carry over.
#
# It has to reach the learner's INTERACTIVE shell, because the command the track's README
# documents is a plain `diagrid dev run -f <file> --approve` with nothing in front of it.
# Measured in DEV-1032: /etc/profile.d does NOT reach a lab terminal (the terminal resource
# launches /bin/bash without -l, so it is a non-login shell), while $HOME/.bashrc does.
#
# The source is read in exactly one place, here: the placeholder on the next line. versions.hcl
# renders this file with `template_file`, resolving the Instruqt team secret OPENAI_API_KEY at
# session start, so the key is never in the repository. The renderer is Handlebars, so this file
# may contain no other double-brace text.
#
# It does NOT come from the VM environment. An Instruqt secret is an HCL value; the platform does
# not export it into the sandbox, so `${OPENAI_API_KEY:-}` here is always empty.
set +x
key='{{OPENAI_API_KEY}}'
if [ -n "$key" ]; then
    # Idempotent: a re-run must not append a second export.
    if ! grep -q '^export OPENAI_API_KEY=' "$HOME/.bashrc" 2>/dev/null; then
        printf '\n# The agents call OpenAI. See durable-agents/scripts/lab-setup.sh.\nexport OPENAI_API_KEY='%s'\n' \
            "$key" >>"$HOME/.bashrc"
    fi
    log "OPENAI_API_KEY exported for the lab terminals"
else
    # Deliberately not fatal. Page 1 needs no key at all, so a learner can still create their
    # account and project; the apps on pages 2 to 4 stop with their own clear line
    # ("OPENAI_API_KEY is not set. The damage-control agent calls OpenAI, so export
    # OPENAI_API_KEY and start it again."). Failing the whole sandbox here would replace that
    # with a lab that never starts and says nothing.
    log "WARNING: the OPENAI_API_KEY team secret is empty. Pages 2 to 4 will not run."
    log "WARNING: check the secret in Instruqt (docs/instruqt-2-runbook.md, durable-agents)."
fi
key=''

# --- 2. The pre-build ----------------------------------------------------------------------
#
# `uv sync` in each of the six app folders, in a fully detached background job (own stdin, stdout
# and stderr), so the sandbox reports ready without waiting: demo 1 of each framework first,
# because page 2 needs those three, then the demo 2 folders for page 3. The image's warmed uv
# cache (modules/dapr-sandbox/scripts/prewarm.sh) is what keeps this short. A learner who runs
# `diagrid dev run` before a sync has finished only waits for that one. A failed sync is logged
# and never fails the lab.
# Progress: `tail -f /var/log/lab-prebuild.log`.
PREBUILD_LOG="${LAB_PREBUILD_LOG:-/var/log/lab-prebuild.log}"
touch "$PREBUILD_LOG" 2>/dev/null || PREBUILD_LOG=/dev/null
nohup bash -s -- "$DA_BASE" >>"$PREBUILD_LOG" 2>&1 <<'PREBUILD' &
base="$1"
sync_app() { # sync_app <app dir>
    local dir="$1"
    if [ -d "$dir" ]; then
        echo "$(date -u +%H:%M:%S) == $dir: uv sync"
        (cd "$dir" && uv sync </dev/null) || echo "WARN: uv sync failed in $dir"
    fi
}
# Demo 1 of every framework first (page 2), then demo 2 (page 3). The app folder is always
# <framework>/<demo>/damage-control.
for demo in demo1-damage-control demo2-crash-recovery; do
    for framework in crewai langgraph strands; do
        sync_app "$base/$framework/$demo/damage-control"
    done
done
echo "$(date -u +%H:%M:%S) == prebuild done"
PREBUILD
log "demo pre-build started in the background (/var/log/lab-prebuild.log)"
log "done after ${SECONDS}s"

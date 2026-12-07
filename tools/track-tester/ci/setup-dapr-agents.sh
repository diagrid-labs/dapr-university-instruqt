#!/usr/bin/env bash
# Reproduce the dapr-agents lab environment in CI: same pins, same demo checkout, and the same
# secrets.json from $OPENAI_API_KEY as
# dapr-agents/scripts/lab-setup.sh (the shared boot setup lives in
# modules/dapr-sandbox/scripts/sandbox-setup.sh).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
LAB_DIR="$REPO_ROOT/dapr-agents"
READ_PIN="$REPO_ROOT/tools/track-tester/ci/read_pin.py"
TRACKS_SRC_DIR="${TRACKS_SRC_DIR:-$HOME/university-labs}"

# 0. Syntax-check the lab and module scripts. CI cannot run them (they init Dapr on the VM) and
# runs only its own sequence below, so this is the one CI signal that a bad edit to any of them
# would otherwise kill the lab at launch.
bash -n "$REPO_ROOT/modules/dapr-sandbox/scripts/sandbox-setup.sh"
for script in "$LAB_DIR"/scripts/*.sh; do
  bash -n "$script"
done

# 1. Read the pins (single source of truth, see read_pin.py) and export them for the suites.
DAPR_CLI_VERSION="$(python3 "$READ_PIN" "$REPO_ROOT/modules/dapr-sandbox/versions.hcl" dapr_cli_version)"
DAPR_RUNTIME_VERSION="$(python3 "$READ_PIN" "$LAB_DIR/versions.hcl" dapr_runtime_version)"
TRACKS_SRC_REF="$(python3 "$READ_PIN" "$LAB_DIR/versions.hcl" tracks_src_ref)"
{
  echo "DAPR_CLI_VERSION=$DAPR_CLI_VERSION"
  echo "DAPR_RUNTIME_VERSION=$DAPR_RUNTIME_VERSION"
  echo "TRACKS_SRC_REF=$TRACKS_SRC_REF"
  echo "TRACKS_SRC_DIR=$TRACKS_SRC_DIR"
} >> "${GITHUB_ENV:-/dev/stdout}"

# 2. Clone the demo repo (source of truth for the demo apps and resources) at the pinned commit.
# -e, not -d: in a git worktree the .git entry is a file, not a directory. Full clone: a commit
# SHA cannot be checked out of a shallow one.
if [ ! -e "$TRACKS_SRC_DIR/.git" ]; then
  git clone https://github.com/diagrid-labs/university-labs.git "$TRACKS_SRC_DIR"
  git -C "$TRACKS_SRC_DIR" checkout "$TRACKS_SRC_REF"
  # Only checked after our own clone: a pre-existing checkout (actions/checkout) is already pinned.
  if [ "$(git -C "$TRACKS_SRC_DIR" rev-parse HEAD)" != "$TRACKS_SRC_REF" ]; then
    echo "WARNING: $TRACKS_SRC_DIR is at $(git -C "$TRACKS_SRC_DIR" rev-parse HEAD), not the pinned ref $TRACKS_SRC_REF." >&2
  fi
fi

# 2b. secrets.json for the agents' local-secret-store, as lab-setup.sh writes it: from
# $OPENAI_API_KEY, without echoing it (no `set -x`, never printed). An empty key skips the write
# with a notice; the demos that call the LLM then fail, so the workflow's guard step ends the job
# before this script runs without a key.
SECRETS_FILE="$TRACKS_SRC_DIR/agents/python/secrets.json"
if [ -n "${OPENAI_API_KEY:-}" ]; then
  mkdir -p "$(dirname "$SECRETS_FILE")"
  (umask 077; python3 -c 'import json, os, sys; json.dump({"openai-api-key": os.environ["OPENAI_API_KEY"]}, open(sys.argv[1], "w"))' "$SECRETS_FILE")
  echo "Wrote $SECRETS_FILE from OPENAI_API_KEY (value not shown)."
else
  echo "NOTICE: OPENAI_API_KEY is empty; $SECRETS_FILE was not written and the LLM demos will fail." >&2
fi

# 3. Install uv (used by the Python demos and to run robot).
# curl (not wget) so this runs on macOS too - macOS ships curl but not wget.
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
  echo "$HOME/.local/bin" >> "${GITHUB_PATH:-/dev/null}"
fi

# Pre-build every demo app's environment (uv sync from its committed uv.lock), outside the timed
# suites, as the sandbox's lab-setup.sh does. Found by glob so a new app is built too.
for project in "$TRACKS_SRC_DIR"/agents/python/demo*/*/pyproject.toml; do
  [ -e "$project" ] || { echo "ERROR: no demo app found under $TRACKS_SRC_DIR/agents/python" >&2; exit 1; }
  (cd "$(dirname "$project")" && uv sync --frozen --quiet)
done

# jq: the suites run the assignments' `curl -s ... | jq` commands. GitHub's Ubuntu
# runners ship it; on the VM, the sandbox image ships it (jq_version in modules/dapr-sandbox/versions.hcl).
if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq is not installed (brew install jq / apt-get install jq)." >&2
  exit 1
fi

# 4. Install the Dapr CLI and initialize Dapr exactly as the assignments tell the learner to:
# the unpinned install script from `master`, then a bare `dapr init`.
#
# Deliberately NOT pinned to $DAPR_CLI_VERSION / $DAPR_RUNTIME_VERSION, for the same reason as
# setup-dapr-secrets.sh: a pinned install could only prove this script did what it was told, and a
# runner's own `dapr` earlier on PATH would shadow it. Unpinned, the suites assert what a learner
# gets.
#
# There is no `dapr uninstall --all` first: that would wipe containers on a developer machine,
# and `dapr init` is skipped if the containers are already running so this script stays idempotent.
if ! command -v dapr >/dev/null 2>&1; then
  curl -fsSL https://raw.githubusercontent.com/dapr/cli/master/install/install.sh | /bin/bash
fi
if [ -z "$(docker ps -f "name=dapr_placement" -f "status=running" -q)" ] || \
   [ -z "$(docker ps -f "name=dapr_scheduler" -f "status=running" -q)" ] || \
   [ -z "$(docker ps -f "name=dapr_redis" -f "status=running" -q)" ]; then
  # Retries in CI when a container's host port is briefly taken on the runner (see dapr-init.sh).
  # shellcheck source=dapr-init.sh
  source "$REPO_ROOT/tools/track-tester/ci/dapr-init.sh"
  dapr_init_with_retry
fi

# 5. Fail loudly if the Dapr runtime that is actually running is not the pinned MAJOR.MINOR.
# Step 4 deliberately reuses an existing install (never uninstalls it), so an older runtime on a
# developer machine would otherwise pass silently and the suites would run against the wrong
# runtime. Only MAJOR.MINOR is compared, as in setup-dapr-secrets.sh.
RUNNING_RUNTIME="$(dapr --version | awk '/Runtime version/ {print $NF}')"
if [ "${RUNNING_RUNTIME%.*}" != "${DAPR_RUNTIME_VERSION%.*}" ]; then
  echo "ERROR: running Dapr runtime is $RUNNING_RUNTIME but this track pins $DAPR_RUNTIME_VERSION (the runtime has moved past the pin, or an older one is running)." >&2
  echo "Run 'dapr uninstall --all && dapr init' (this removes your Dapr containers) and re-run." >&2
  exit 1
fi

# 6. Install and start the Dapr Dev Dashboard at the image's pin, with the sandbox's arguments
# (modules/dapr-sandbox/scripts/sandbox-setup.sh), so the suites' Dashboard checks read what a
# learner sees. DEV_DASHBOARD_PORT moves it off 9090 on a machine where 9090 is taken; the suites
# read DEV_DASHBOARD_URL (libraries/dev_dashboard.py).
DEV_DASHBOARD_VERSION="$(python3 "$READ_PIN" "$REPO_ROOT/modules/dapr-sandbox/versions.hcl" dev_dashboard_version)"
DEV_DASHBOARD_PORT="${DEV_DASHBOARD_PORT:-9090}"
DEV_DASHBOARD_URL="http://localhost:$DEV_DASHBOARD_PORT"
echo "DEV_DASHBOARD_URL=$DEV_DASHBOARD_URL" >> "${GITHUB_ENV:-/dev/stdout}"
running="$(curl -s "$DEV_DASHBOARD_URL/api/version" 2>/dev/null || true)"
if [ -n "$running" ]; then
  if ! grep -q "\"$DEV_DASHBOARD_VERSION\"" <<<"$running"; then
    echo "ERROR: something else answers on port $DEV_DASHBOARD_PORT ($running); set DEV_DASHBOARD_PORT to a free port." >&2
    exit 1
  fi
else
  os="$(uname -s | tr '[:upper:]' '[:lower:]')"
  arch="$(uname -m)"; case "$arch" in x86_64) arch=amd64 ;; aarch64) arch=arm64 ;; esac
  dd_dir="$HOME/.local/dev-dashboard-$DEV_DASHBOARD_VERSION"
  if [ ! -x "$dd_dir/diagrid-dev-dashboard" ]; then
    mkdir -p "$dd_dir"
    curl -fsSL "https://github.com/diagridio/dev-dashboard/releases/download/v${DEV_DASHBOARD_VERSION}/diagrid-dev-dashboard_${DEV_DASHBOARD_VERSION}_${os}_${arch}.tar.gz" \
      | tar -xz -C "$dd_dir"
    dd_bin="$(find "$dd_dir" -name diagrid-dev-dashboard -type f | head -n 1)"
    [ "$dd_bin" = "$dd_dir/diagrid-dev-dashboard" ] || mv "$dd_bin" "$dd_dir/diagrid-dev-dashboard"
  fi
  nohup "$dd_dir/diagrid-dev-dashboard" --port "$DEV_DASHBOARD_PORT" --bind 0.0.0.0 --no-open --mode dapr-run \
    --no-promotion --resources-collapsed >"${DEV_DASHBOARD_LOG:-/tmp/dev-dashboard.log}" 2>&1 </dev/null &
  for _ in $(seq 1 30); do
    curl -s -o /dev/null "$DEV_DASHBOARD_URL/api/apps" && break
    sleep 1
  done
  curl -fs -o /dev/null "$DEV_DASHBOARD_URL/api/apps" || { echo "ERROR: the Dapr Dev Dashboard did not start on $DEV_DASHBOARD_URL" >&2; exit 1; }
fi

echo "Setup complete. TRACKS_SRC_DIR=$TRACKS_SRC_DIR, expecting Dapr ${DAPR_CLI_VERSION%.*}.x"
dapr --version
echo "Dapr Dev Dashboard $DEV_DASHBOARD_VERSION on $DEV_DASHBOARD_URL"

#!/usr/bin/env bash
# Reproduce the durable-agents lab environment in CI, and give the leg a Diagrid project of its
# own to run in. The shared boot setup lives in modules/dapr-sandbox/scripts/sandbox-setup.sh and
# the lab's own steps in durable-agents/scripts/lab-setup.sh; neither can run here, so this
# script does the parts CI needs and syntax-checks the rest.
#
# **There is no Dapr here, and no dapr_runtime_version.** This lab is in the sandbox module's
# `diagrid` mode: the workflow backend is the managed one that comes with the project, so there is
# no `dapr init`, no sidecar, no Redis and no runtime guard. Every other setup-*.sh in this folder
# has one; this one deliberately does not. (test_diagrid_mode_labs_are_absent_from_the_runtime_pin_
# check in ci/tests/test_read_pin.py keeps that deliberate.)
#
# Usage:
#   setup-durable-agents.sh setup <framework>      # crewai | langgraph | strands
#   setup-durable-agents.sh teardown               # delete the project this run created
#
# The two halves live in one file on purpose: the project name is built in exactly one place and
# the teardown deletes that one name. See "Deleting" below -- the org is shared with colleagues.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
LAB_DIR="$REPO_ROOT/durable-agents"
READ_PIN="$REPO_ROOT/tools/track-tester/ci/read_pin.py"
TRACKS_SRC_DIR="${TRACKS_SRC_DIR:-$HOME/university-labs}"

# The project name, and the only shape the teardown will delete. `ci-durable-agents-` is
# deliberately unmistakable in a shared org about who owns a project and what it is for (track
# design spec section 8.2). GITHUB_RUN_ID keeps two runs apart; the framework keeps the three
# legs of one run apart, which page 3 needs for more than tidiness (see below). The pattern lives in
# its own file because the scheduled sweeper reads the same one: the shape this teardown deletes
# and the shape the sweeper deletes cannot drift apart.
PROJECT_RE="$(cat "$REPO_ROOT/tools/track-tester/ci/durable-agents-project-pattern.txt")"

# Outside CI there is no GITHUB_RUN_ID, so the shell's PID stands in -- still numeric, so a local
# run's project is torn down by the same guard. A re-run of a failed workflow reuses the run ID: if
# that collides, the previous run's teardown did not happen, and failing loudly here is the right
# answer (the report job says to look for leaked projects).
project_name() { # project_name <framework>
  printf 'ci-durable-agents-%s-%s' "${GITHUB_RUN_ID:-$$}" "$1"
}

# --- Deleting ------------------------------------------------------------------------------
#
# **Only ever the one project this run created, by its exact name.** The Diagrid organisation CI
# logs into is a real, shared one: colleagues' projects live beside ours. A delete by pattern or
# prefix here would destroy their work, so there is none -- not as a convenience, not as a
# cleanup, not behind a flag. `diagrid project delete` takes a list of names, and this passes
# exactly one, from the variable the setup half wrote.
#
# The guard below is belt and braces: it refuses an empty name (the usual way a teardown turns
# into "delete everything" is an unset variable) and one that does not have the shape this script
# creates. If a project is ever leaked by a runner dying between create and teardown, it is
# removed by hand or by the scheduled sweeper, .github/workflows/sweep-durable-agents-projects.yml
# (track design spec section 8.2 rule 4) -- that sweeper is the ONLY place a pattern delete is
# allowed, and it is deliberately not in this file.
teardown_project() {
  local name="${DURABLE_AGENTS_CI_PROJECT:-}"
  if [ -z "$name" ]; then
    echo "NOTICE: DURABLE_AGENTS_CI_PROJECT is empty, so there is nothing to delete. If a project was created, delete it by hand." >&2
    return 0
  fi
  if ! [[ $name =~ $PROJECT_RE ]]; then
    echo "ERROR: refusing to delete '$name': it is not a name this script creates ($PROJECT_RE)." >&2
    return 1
  fi
  echo "Deleting the project this run created, by its exact name: $name"
  if ! diagrid project delete "$name" --yes --wait; then
    # The name is written to the environment BEFORE `project create` runs, so a failure here can
    # equally mean the project was never created (the create itself failed, or the leg died
    # between the two). Check before assuming something is leaked.
    echo "::warning::could not delete $name. Either it was never created (the setup step failed before or during 'project create'), or it is leaked: check with 'diagrid project get $name' and, if it exists, delete it by hand with 'diagrid project delete $name --yes --wait'."
    return 0
  fi
}

case "${1:-setup}" in
  teardown)
    teardown_project
    exit 0
    ;;
  setup) ;;
  *) echo "usage: $0 [setup <framework>|teardown]" >&2; exit 2 ;;
esac

FRAMEWORK="${2:-${DURABLE_AGENTS_FRAMEWORK:-}}"
case "$FRAMEWORK" in
  crewai|langgraph|strands) ;;
  *) echo "ERROR: framework must be crewai, langgraph or strands (got '${FRAMEWORK:-}')." >&2; exit 2 ;;
esac

# 0. Syntax-check the lab and module scripts. CI cannot run them (they set up the VM) and runs
# only its own sequence below, so this is the one CI signal that a bad edit to either would
# otherwise kill the lab at launch.
bash -n "$REPO_ROOT/modules/dapr-sandbox/scripts/sandbox-setup.sh"
for script in "$LAB_DIR"/scripts/*.sh; do
  bash -n "$script"
done

# 1. Read the pins (single source of truth, see read_pin.py) and export them for the suites.
# No dapr_runtime_version: see the header.
DIAGRID_CLI_VERSION="$(python3 "$READ_PIN" "$REPO_ROOT/modules/dapr-sandbox/versions.hcl" diagrid_cli_version)"
TRACKS_SRC_REF="$(python3 "$READ_PIN" "$LAB_DIR/versions.hcl" tracks_src_ref)"
PROJECT="$(project_name "$FRAMEWORK")"
{
  echo "DIAGRID_CLI_VERSION=$DIAGRID_CLI_VERSION"
  echo "TRACKS_SRC_REF=$TRACKS_SRC_REF"
  echo "TRACKS_SRC_DIR=$TRACKS_SRC_DIR"
  # The name page 1's suite can assert on. Its `A Project Is Selected` currently infers selection
  # from an unqualified `diagrid agent list` exiting 0, because the page's project is
  # `meridian-repair` and CI's is per-run; with this variable the suite can check the selected
  # project by name instead of inferring it. It is also what `teardown` reads.
  echo "DURABLE_AGENTS_CI_PROJECT=$PROJECT"
  echo "DURABLE_AGENTS_FRAMEWORK=$FRAMEWORK"
  # The sandbox sets this for the learner (modules/dapr-sandbox/scripts/sandbox-setup.sh, diagrid
  # mode): Dapr's security provider refuses to build `diagrid dev run`'s tunnel listener as UID 0.
  # A GitHub runner is not root, so this should never be the thing that matters -- it is set
  # because CI runs the same command the lab does, in the same environment the lab gives it.
  echo "DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true"
} >> "${GITHUB_ENV:-/dev/stdout}"
export DURABLE_AGENTS_CI_PROJECT="$PROJECT"
export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true

# 2. Clone the demo repo at the pinned commit, the same one the lab clones. -e, not -d: in a git
# worktree the .git entry is a file, not a directory. Full clone: a commit SHA cannot be checked
# out of a shallow one.
if [ ! -e "$TRACKS_SRC_DIR/.git" ]; then
  git clone https://github.com/diagrid-labs/university-labs.git "$TRACKS_SRC_DIR"
  git -C "$TRACKS_SRC_DIR" checkout "$TRACKS_SRC_REF"
  # Only checked after our own clone: a pre-existing checkout (actions/checkout) is already pinned.
  if [ "$(git -C "$TRACKS_SRC_DIR" rev-parse HEAD)" != "$TRACKS_SRC_REF" ]; then
    echo "WARNING: $TRACKS_SRC_DIR is at $(git -C "$TRACKS_SRC_DIR" rev-parse HEAD), not the pinned ref $TRACKS_SRC_REF." >&2
  fi
fi
if [ ! -d "$TRACKS_SRC_DIR/durable-agents/$FRAMEWORK" ]; then
  echo "ERROR: $TRACKS_SRC_DIR/durable-agents/$FRAMEWORK not found. Is $TRACKS_SRC_DIR at $TRACKS_SRC_REF?" >&2
  exit 1
fi

# 3. uv: the demo apps run as `uv run python app.py` (the run file's command) and robot runs under
# it too. curl, not wget, so this also works on a developer's macOS.
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
  echo "$HOME/.local/bin" >> "${GITHUB_PATH:-/dev/null}"
fi

# jq: pages 2, 3 and 4 pipe their `curl` through it, and the suites run those commands as the
# pages print them. GitHub's Ubuntu runners ship it; on the VM the sandbox image does.
if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq is not installed (brew install jq / apt-get install jq)." >&2
  exit 1
fi

# 4. The Diagrid CLI at the image's pin, installed the same way image.sh installs it, so CI runs
# the CLI the lab ships rather than whatever the installer calls current today. Skipped when a
# matching CLI is already on PATH (a developer running this locally).
cli_version() { { diagrid version 2>/dev/null | awk '/^Version:/ {print $2}'; } || true; }
if [ "$(cli_version)" != "$DIAGRID_CLI_VERSION" ]; then
  tmp="$(mktemp -d)"
  (cd "$tmp" && curl -fsSL -o- https://downloads.diagrid.io/cli/install.sh |
    RELEASE_VERSION="v$DIAGRID_CLI_VERSION" bash)
  sudo mv "$tmp/diagrid" /usr/local/bin/diagrid
  sudo chmod 0755 /usr/local/bin/diagrid
  rm -rf "$tmp"
fi
if [ "$(cli_version)" != "$DIAGRID_CLI_VERSION" ]; then
  echo "ERROR: the Diagrid CLI on PATH is '$(cli_version)', but the sandbox image pins $DIAGRID_CLI_VERSION." >&2
  exit 1
fi
diagrid version

# 5. Log in. The lab's page 1 uses `diagrid login --no-browser` and a device code, which needs a
# human and a browser; CI uses the API key instead. Same connection, different login -- and page
# 1's suite says so rather than pretending it covers the page's command.
#
# The key is never printed: only whether it is empty. The workflow's `guard` job has already
# decided this leg may run, so an empty key here is a misconfiguration, not a fork's PR.
if [ -z "${DIAGRID_API_KEY:-}" ]; then
  echo "ERROR: DIAGRID_API_KEY is empty. CI authenticates with an API key; set the repository secret." >&2
  exit 1
fi
diagrid login --api-key "$DIAGRID_API_KEY" >/dev/null
diagrid whoami

# 6. A project for this leg, created with page 1's flags and selected with `--use`, so every
# command the pages print afterwards carries no `--project`.
#
# Page 1 prints `diagrid project create meridian-repair --wait --use`. The line below differs from
# it in the NAME ALONE, so a flag renamed on the page (or removed from the CLI) is caught here
# rather than only in a lab a learner is sitting in. The name cannot be the page's: the org is
# shared, a stray `meridian-repair` would outlive the run and the teardown is forbidden to delete
# anything but its own.
#
# A project per FRAMEWORK, not per run: pages 3 and 4 use the fixed instance ID `fault-4471` that
# the page tells the learner to choose. Two frameworks in one project would collide on it -- the
# second leg's crash run would attach to the first leg's finished run and the crash arithmetic
# would be measured on the wrong execution.
echo "Creating $PROJECT (and selecting it with --use) in $(diagrid whoami | awk '/Organization:/ {print $2}')"
if ! diagrid project create "$PROJECT" --wait --use; then
  echo "ERROR: could not create the project $PROJECT." >&2
  echo "ERROR: if the organisation is at its project cap, that is the cause: the cap is per organisation, the org is shared with colleagues, and leaked ci-durable-agents-* projects are the first thing to look at. Do NOT work around this by deleting projects from this job." >&2
  exit 1
fi

# 7. Confirm the selection is real, with the two commands the pages rely on it for. Both take an
# optional `--project` and fall back to the selected one, and neither page passes it -- so if
# `--use` ever stopped selecting, every page from 2 on would fail in a way that reads like a
# product bug. Both commands below NAME the project they resolved, so the check is that the name
# they print is this leg's, not merely that they exited 0.
#
#   * `diagrid workflow list`, the command pages 3 and 4 build on. **Without `--id`**: `--id` is an
#     optional filter, and the agent does not exist yet -- page 1's suite creates it with the
#     page's own command, and that is the only pass on which that command is tested. Whether an
#     unknown `--id` takes the empty-list path or errors is not something this probe should be
#     betting the whole run on, and it does not need to: the plain form prints the same line. So
#     this is expected to find nothing, and finding nothing is not an error -- the CLI answers
#     `No workflow executions found in project "<name>"` and exits 0, and that line carries the
#     project name, which is the only thing being checked here.
#   * `diagrid dev run -f dev-damage-control.yaml --dry-run` is page 2's start command with
#     `--dry-run` in place of `--approve`: it resolves the run file against the selected project,
#     names it (`... project: <name>`) and changes nothing. The real `diagrid dev run` is what the
#     suites do next.
echo "Confirming the selected project is honoured by the commands the pages run unqualified:"
diagrid project get "$PROJECT" >/dev/null

list_out="$(diagrid workflow list </dev/null 2>&1)" || {
  echo "ERROR: 'diagrid workflow list' failed with no --project flag, so the selected project is not being honoured." >&2
  echo "$list_out" >&2
  exit 1
}
case "$list_out" in
  *"$PROJECT"*) echo "  diagrid workflow list      -> $PROJECT" ;;
  *) echo "ERROR: 'diagrid workflow list' did not resolve $PROJECT. It said:" >&2; echo "$list_out" >&2; exit 1 ;;
esac

# `</dev/null` because a GitHub runner has no TTY. This was measured in Git Bash, which has one;
# if the command ever asks a question, a runner would block on it or die on EOF with nothing to
# say why. Costs nothing, and removes the whole class.
dry_out="$(cd "$TRACKS_SRC_DIR/durable-agents/$FRAMEWORK/demo1-damage-control" &&
  diagrid dev run -f dev-damage-control.yaml --dry-run </dev/null 2>&1)" || {
  echo "ERROR: 'diagrid dev run -f dev-damage-control.yaml --dry-run' failed with no --project flag, so the selected project is not being honoured." >&2
  echo "$dry_out" >&2
  exit 1
}
case "$dry_out" in
  *"$PROJECT"*) echo "  diagrid dev run --dry-run  -> $PROJECT" ;;
  *) echo "ERROR: 'diagrid dev run --dry-run' did not resolve $PROJECT. It said:" >&2; echo "$dry_out" >&2; exit 1 ;;
esac

# The agent is NOT created here. `diagrid agent create damage-control --wait` is page 1's command
# and page 1's suite runs it for real against this fresh project -- that is the only pass on which
# it is tested. Creating it here would turn that test green without exercising anything.

echo "Setup complete. TRACKS_SRC_DIR=$TRACKS_SRC_DIR, framework=$FRAMEWORK, project=$PROJECT, Diagrid CLI $DIAGRID_CLI_VERSION"

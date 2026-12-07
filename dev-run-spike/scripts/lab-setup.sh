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
#
# It must be an ENVIRONMENT VARIABLE. The first version of this script wrote a .env file
# in the app folder; nothing read it. The apps call os.environ.get("OPENAI_API_KEY")
# directly and no demo imports python-dotenv, and the README documents
# `export OPENAI_API_KEY=sk-...`. So it goes through the same four delivery mechanisms as
# the UID override below, and the same probe says which one arrived.
DEMO=/root/university-labs/durable-agents/langgraph/demo1-damage-control/damage-control

echo "dev-run-spike: pre-building the LangGraph demo 1 app"
( cd "$DEMO" && uv sync ) >/var/log/lab-prebuild.log 2>&1 &

# `diagrid dev run` fails on this VM without this:
#
#   error creating diagrid security provider: current user UID(0) is root.
#   Dapr must be run as a non-root user in Kubernetes environments.
#
# The Instruqt sandbox gives the learner a root shell, and Dapr's security provider
# refuses to build a tunnel listener as UID 0. The check is aimed at containers in
# Kubernetes, which this is not -- it is a single-user throwaway VM -- so the documented
# override is the right answer here rather than reworking the sandbox to run as a
# non-root user.
#
# It has to reach the learner's INTERACTIVE shell, because the command the university-labs
# README documents is a plain `diagrid dev run -f <file> --approve` with nothing in front
# of it.
#
# /etc/profile.d alone did NOT work (measured 2026-12-07): the terminal resource launches
# `/bin/bash` without -l, so it is a non-login shell and profile.d is never read. Rather
# than guess which file does get read, set it from every plausible place at once and give
# each one its own probe marker. The assignment greps for the markers, so one run tells
# Part C which mechanism actually works and the rest can be dropped.

# 1. profile.d -- login shells. Known not to reach the terminal; kept as the control.
cat > /etc/profile.d/diagrid-dev-run.sh <<'PROFILE'
# See scripts/lab-setup.sh for why. Sandbox VMs run as root; Dapr's UID check is for K8s.
export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true
export OPENAI_API_KEY=sk-placeholder-not-a-real-key
export LAB_PROBE_PROFILED=1
PROFILE
chmod 0644 /etc/profile.d/diagrid-dev-run.sh

# 2. /etc/bash.bashrc -- interactive non-login bash, but only on builds compiled with
#    -DSYS_BASHRC (Debian and Ubuntu do; others ignore the file entirely).
cat >> /etc/bash.bashrc <<'BASHRC'

# dev-run spike: see scripts/lab-setup.sh
export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true
export OPENAI_API_KEY=sk-placeholder-not-a-real-key
export LAB_PROBE_BASHRC=1
BASHRC

# 3. /root/.bashrc -- bash reads this for every interactive non-login shell regardless of
#    how it was compiled, so it is the most likely of the four to land.
cat >> /root/.bashrc <<'ROOTRC'

# dev-run spike: see scripts/lab-setup.sh
export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true
export OPENAI_API_KEY=sk-placeholder-not-a-real-key
export LAB_PROBE_ROOTRC=1
ROOTRC

# 4. The module's `lab_environment` (see versions.hcl) sets it on the VM resource itself.
#    That definitely reaches this script; whether it also reaches a terminal attached to
#    the VM is the open question, and LAB_PROBE_VM_ENV answers it.

echo "dev-run-spike: setup done"

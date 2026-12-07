# shellcheck shell=bash
# Sourced by the setup-dapr-*.sh scripts. Defines dapr_init_with_retry.
#
# On GitHub runners, `dapr init` sometimes fails because a host port one of its containers
# publishes is already in use ("failed to bind host port 0.0.0.0:58080/tcp: address already in
# use"). Nothing else in the job wants that port. It is in Linux's ephemeral range
# (net.ipv4.ip_local_port_range, 32768-60999 on the runners), so the kernel can give it to an
# outgoing connection - including one `dapr init` itself makes while pulling its images - and
# docker then cannot bind it.
#
# Two defences, in this order:
#   1. dapr_reserve_host_ports takes those ports out of the ephemeral range before `dapr init`
#      starts, so the kernel stops handing them out. CI only: it changes a kernel setting.
#   2. dapr_init_with_retry retries, for a port already taken by the time step 1 ran. CI only
#      as well: the cleanup between attempts runs `dapr uninstall --all`, which would also
#      remove a developer's own Dapr containers.
#
# Settings: DAPR_RESERVED_PORTS, DAPR_INIT_ATTEMPTS (default 3) and DAPR_INIT_RETRY_DELAY
# (seconds, default 30, doubled after each failed attempt).

# The host ports `dapr init` publishes that fall inside the ephemeral range (pkg/standalone in
# dapr/cli): placement on 50005 with health 58080 and metrics 59090, scheduler on 50006 with
# health 58081 and metrics 59091. The ports it publishes below the range - etcd 2379, Redis 6379,
# Zipkin 9411 - are never handed out as ephemeral ports, so they are left out.
DAPR_RESERVED_PORTS="${DAPR_RESERVED_PORTS:-50005,50006,58080,58081,59090,59091}"

# Reserves those ports so no outgoing connection can be given one while `dapr init` is starting
# its containers. Linux and CI only: it changes a kernel setting, and a developer machine is left
# as it is. Never fatal - the retry is the fallback - and it cannot free a port that is already
# taken, only stop something else taking one.
dapr_reserve_host_ports() {
  [ -n "${CI:-}" ] || return 0
  [ "$(uname -s)" = "Linux" ] || return 0
  command -v sysctl >/dev/null 2>&1 || return 0

  local sysctl_cmd="sysctl"
  if [ "$(id -u)" -ne 0 ]; then
    command -v sudo >/dev/null 2>&1 || return 0
    sysctl_cmd="sudo sysctl"
  fi

  # The setting is the whole list, so anything reserved already has to be carried over. Re-running
  # on a runner that already has them is harmless: the kernel merges the list and normalises it to
  # ranges, so appending the same ports again leaves the setting unchanged.
  local current merged
  current="$(sysctl -n net.ipv4.ip_local_reserved_ports 2>/dev/null || true)"
  merged="$DAPR_RESERVED_PORTS"
  [ -z "$current" ] || merged="$current,$DAPR_RESERVED_PORTS"

  # shellcheck disable=SC2086  # $sysctl_cmd is one or two words by design
  if $sysctl_cmd -q -w "net.ipv4.ip_local_reserved_ports=$merged"; then
    echo "Reserved Dapr's host ports ($DAPR_RESERVED_PORTS): the kernel will not hand them to an outgoing connection."
  else
    echo "WARNING: could not reserve Dapr's host ports ($DAPR_RESERVED_PORTS); relying on the retry instead." >&2
  fi
}

# Printed when `dapr init` fails, so the next failure says what holds the port (a TIME_WAIT socket
# from a finished connection, or a real listener) instead of leaving it to be inferred from the
# error message. Process names need root, so without it only the socket's state shows.
dapr_report_port_holders() {
  command -v ss >/dev/null 2>&1 || return 0
  local pattern
  pattern="$(printf '%s' "$DAPR_RESERVED_PORTS" | tr ',' '|')"
  echo "Sockets on Dapr's host ports ($DAPR_RESERVED_PORTS):" >&2
  ss -tanp 2>/dev/null | grep -E ":($pattern)[[:space:]]" >&2 || echo "  (none)" >&2
}

dapr_init_with_retry() {
  local attempts="${DAPR_INIT_ATTEMPTS:-3}"
  # Doubling from 30s puts the last of three attempts 90s after the first. The first version of
  # this retry started from 10s, so all three attempts fell inside the 60s a socket stays in
  # TIME_WAIT and all three failed on the same port.
  local delay="${DAPR_INIT_RETRY_DELAY:-30}"
  local attempt=1
  dapr_reserve_host_ports
  while true; do
    if dapr init; then
      return 0
    fi
    dapr_report_port_holders
    if [ -z "${CI:-}" ]; then
      echo "ERROR: dapr init failed. Not retrying outside CI, because the cleanup runs 'dapr uninstall --all'." >&2
      return 1
    fi
    if [ "$attempt" -ge "$attempts" ]; then
      echo "ERROR: dapr init failed $attempt times." >&2
      return 1
    fi
    echo "dapr init failed (attempt $attempt of $attempts); removing the Dapr containers and retrying in ${delay}s." >&2
    dapr uninstall --all >/dev/null 2>&1 || true
    sleep "$delay"
    delay=$((delay * 2))
    attempt=$((attempt + 1))
  done
}

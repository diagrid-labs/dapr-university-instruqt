# dapr-sandbox module

Shared Instruqt 2.0 module that gives a lab one sandbox VM with the Dapr toolchain preinstalled.
Published as `diagrid/dapr-sandbox`.

## What it provides

A `vm` built from a custom image containing Docker Engine, .NET SDK, JDK + Maven, Python 3 + uv
(on `/usr/local/bin`), Node.js + npm, the Dapr CLI, code-server (VS Code in the browser) and
Diagrid's Dapr Dev Dashboard, with package caches (NuGet, Maven, uv and npm, filled from the
secrets, pubsub, bindings and workflow demos) and container images pre-pulled (the `dapr init`
images, Vault for the secrets lab, RabbitMQ for the pubsub lab and Postgres for the bindings lab;
the list is `PREWARM_IMAGES` in `scripts/prewarm.sh`). code-server and
the Dapr Dev Dashboard are only installed; the lab setup starts them for the Editor and Dapr Dev Dashboard
tabs. Versions are pinned in `versions.hcl`. The module runs a shared setup first
(`sandbox-setup.sh`, below); the lab adds its own steps through `lab_startup_script`.

## Inputs

| Variable | Default | Purpose |
| --- | --- | --- |
| `cpu` | `4` | vCPUs |
| `memory` | `8192` | memory in MB |
| `mode` | `"dapr"` | `"dapr"` boots Dapr: it waits for Docker, starts the Dev Dashboard and runs `dapr init`. `"diagrid"` does none of those -- for labs whose workflow backend is Diagrid's managed one. See [Diagrid mode](#diagrid-mode) |
| `dapr_runtime_version` | `""` | Dapr runtime version for `dapr init` (the lab's pin); setup fails when empty **in `dapr` mode**, and is not required in `diagrid` mode |
| `demo_repo_url` | the `diagrid-labs/university-labs` URL | demo repo cloned to `/root/university-labs` |
| `demo_repo_ref` | `""` | commit SHA (or ref) to check out; setup fails when empty |
| `editor_folder` | `""` | folder in the clone the Editor tab opens, e.g. `pubsub`; setup fails when empty |
| `lab_startup_script` | `""` | script content run on VM boot, usually `file("scripts/setup.sh")` from the lab |
| `lab_environment` | `{}` | env vars for that script (readable by learners, never credentials) |

## Diagrid mode

`mode = "diagrid"` is for a lab that runs its workflows on Diagrid rather than on a local
Dapr sidecar. It skips four things the default does, because none of them has anything to
act on:

| Skipped | Why |
| --- | --- |
| the Docker wait | nothing in such a lab runs in Docker, and the wait costs up to 60s of the learner's clock |
| the Dev Dashboard | it shows local `dapr run` apps and sidecars; there are none |
| `dapr init` | the workflow backend is Diagrid's managed one |
| the Docker half of the DNS fallback | restarting a daemon nothing uses only adds time and a way to fail |

DNS, the demo clone and code-server are shared with `dapr` mode.

It also appends `DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true` to `$HOME/.bashrc`. Without
it `diagrid dev run` fails outright: a sandbox VM gives the learner a root shell, and Dapr's
security provider refuses to build a tunnel listener as UID 0. `/etc/profile.d` does **not**
work for this -- a lab `terminal` launches `/bin/bash` without `-l`, so it is a non-login
shell and the file is never read. Measured in DEV-1032.

### What the lab still has to provide

**A `network` resource, with a subnet.** A Diagrid-mode lab usually shows the Diagrid Console
in a `virtual_browser` tab, which runs in a container, and a container with no lab network
fails at launch with `virtual browser container has no assigned address`. The module does not
declare one: it would land in every lab using this module to serve the few that need it.

So each Diagrid-mode lab declares its own, and they must not collide. **The convention is
`10.42.<n>.0/24`, one `<n>` per lab**, recorded here:

| Subnet | Lab |
| --- | --- |
| `10.42.0.0/24` | `durable-agents` |

Add a row when you add a lab. If this table reaches three or four, move the `network` into
the module and delete it.

**The OpenAI key, or any other credential, in the environment** -- never through
`lab_environment`, whose value is committed in the lab's `versions.hcl`. The lab's own setup
script appends an `export` to `$HOME/.bashrc`, next to the UID override above.

## Shared setup (`sandbox-setup.sh`)

Every lab needs the same boot steps, so the module does them before the lab script, in this order:
`HOME=/root`, logging (`/var/log/lab-setup.log`), wait for Docker, the DNS workaround (public
resolvers when the VM's resolver does not answer; overridable with `LAB_RESOLV_CONF` and
`LAB_DOCKER_DAEMON_JSON` for tests), an HTTPS probe of github.com, the clone of `demo_repo_url`
at `demo_repo_ref` into `/root/university-labs` (only when absent), code-server on port
8888 opened on `/root/university-labs/<editor_folder>`, the Dapr Dev Dashboard on port 9090,
and `dapr init --runtime-version <dapr_runtime_version>` (skipped when the Dapr containers already
run). The script lives in the image at `/usr/local/lib/dapr-sandbox/sandbox-setup.sh` and the
startup script exports the four inputs as `DAPR_RUNTIME_VERSION`, `DEMO_REPO_URL`,
`DEMO_REPO_REF` and `EDITOR_FOLDER`, then sources it. After it, these are available to the lab
script: the functions `log`, `die`, `bounded` and `wait_for_docker`, and the variables `HOME`,
`TRACKS_SRC_DIR` and `LAB_SETUP_LOG`.

The file is shipped in the image (`render-image-script.sh` embeds it), so **a change to
`scripts/sandbox-setup.sh` needs an image rebuild and a new module version**.

## Readiness marker

The module owns the readiness marker. Its startup script runs the shared setup and then the lab
script in a subshell (`set -euo pipefail`), then creates `/var/lib/lab-setup/ready`. Instruqt keeps the sandbox in
"Creating sandbox" until that startup script has finished, so the lab is only playable once the
lab script succeeded; the marker is there for a manual check (`ls /var/lib/lab-setup/ready`).
There is no VM health check: an exec health check on the marker timed out on a VM even after the
script had written it (module 1.0.0), so 1.0.1 removed it. Consequences for lab scripts:

- Do not create the marker yourself.
- A failing command (with `set -e`) fails the whole startup, so the sandbox never becomes ready.
- An early `exit 0` only leaves the subshell, so the marker is still written.
- The lab script runs inline, so it must background any long work itself if the learner should
  not wait for it.
- The embedded lab script inherits `set -euo pipefail` from the module's startup script, so write
  it for strict mode (guard `grep` and other commands that may exit non-zero).
- A background job must redirect stdout and stderr, for example `nohup cmd >log 2>&1 &`. Otherwise
  the job keeps the startup script's pipe open and the startup waits on it until the job ends.
- With the default empty script the module still becomes ready.

The toolchain pins in `versions.hcl` (`image_ref`, `dotnet_sdk_channel`, `java_version`,
`node_major`, `dapr_cli_version`, `code_server_version`, `dev_dashboard_version`,
`prewarm_dapr_runtime_version`) are declared as `variable`
blocks only so `read_pin.py` can read them. Labs must not override them: the image is prebuilt,
so overriding a toolchain pin changes nothing (`image_ref` is the one exception, it picks the
image). Only `cpu`, `memory`, `dapr_runtime_version`, `demo_repo_url`, `demo_repo_ref`, `editor_folder`,
`lab_startup_script` and `lab_environment` are inputs.

## Output

`vm`: use `module.<name>.output.vm` as the target of terminals, editors and tasks.

## Image build

`versions.hcl` is the single source for the toolchain. To build the image:

1. In the Instruqt UI, start an Image Builder session from base `ubuntu:24.04`.
2. Run `modules/dapr-sandbox/scripts/render-image-script.sh` locally. It writes
   `scripts/image.sh` (a path argument writes elsewhere, `-` prints to stdout). Commit it with any
   change to a pin or an inlined script; a harness test fails when it is stale. Run it in the
   session terminal with `bash image.sh`. The terminal's shell is `sh` (dash), which can't run
   it: type `bash` first, and never use `sh image.sh`. It is self-contained and also installs
   `sandbox-setup.sh` to `/usr/local/lib/dapr-sandbox/`. Before publishing, check that it ended
   with exit code 0 and that `/usr/local/lib/dapr-sandbox/sandbox-setup.sh` exists. The runbook
   (`docs/instruqt-2-runbook.md`, section 2) has the exact commands.
3. Publish the image, then set `image_ref` in `versions.hcl` to `diagrid/<image-name>:<tag>`.

The scripts install software and pull container images only. They never run `dapr init` or start
a container, because the Image Builder saves the state of running services into the image.

`prewarm_dapr_runtime_version` decides which `daprio/dapr` tag is pre-pulled. It must match the
lab's `dapr_runtime_version` (in the lab's `versions.hcl`) for the pre-pull to help.

## Bumping the toolchain

Edit `versions.hcl`, rebuild the image per the steps above, then publish a new module version and
bump the version the labs reference.

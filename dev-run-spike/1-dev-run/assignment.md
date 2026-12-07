# diagrid dev run from a sandbox VM

This lab is not a lesson. It answers one question, and everything in the Durable Agents track assumes the answer is yes:

**Does `diagrid dev run` establish a local app connection from inside an Instruqt sandbox VM?**

Outbound HTTPS works in the sandbox. A Diagrid local app connection is a different thing and has never been exercised here. If it does not work, the track does not work as designed.

Delete this lab once the question is answered.

## What the setup already did

Two things, both of which are also [Part C](https://linear.app/diagrid/issue/DEV-1033) questions:

- **Installed the Diagrid CLI** with the command `catalyst-101` gives learners, run unattended. The real lab will not do this — Part C bakes the CLI into the image — so if it failed, that is information about the image rather than a bug here.
- **Wrote a placeholder `OPENAI_API_KEY`** into the demo's `.env`, and started `uv sync` in the background.

The placeholder is deliberate. Read the next section before assuming it is a mistake.

## Why this costs no OpenAI calls

The app refuses to start without `OPENAI_API_KEY` set, but it never has to be a *real* key for this spike.

The thing being measured is the line `READY: damage-control accepts runs`. The app prints it from a probe that creates a workflow through Diagrid, waits for it to be accepted, then terminates and purges it. That round trip goes app → Diagrid → app and never reaches a model.

So **the READY line appearing is exactly the proof this spike wants**: it means the local app connection is established and the backend is accepting work. A real key is needed only for the optional step at the end.

## 1. Check the CLI

In the **Diagrid CLI** window:

```bash
diagrid version
```

If that fails, stop and record it — the install in `scripts/lab-setup.sh` did not work in this image, which Part C needs to know.

## 2. Log in

```bash
diagrid login --no-browser
```

It prints a URL and a device code. The flow leaves the lab and comes back:

1. **Click the URL in the terminal.** It opens a tab in your own browser, outside Instruqt — not the Console tab.
2. Confirm the code and sign in there.
3. **Come back to the Instruqt tab** and acknowledge the code in the terminal.

The Console tab is not used for this. Record anything that differs from the above, because page 1 of the real lab is written from it.

Then:

```bash
diagrid whoami
```

## 3. Create a project and an agent

Use a name you will recognise and delete afterwards.

```bash
diagrid project create spike-dev-run --wait --use
diagrid agent create damage-control --wait
```

No `--deploy-managed-kv` and no `--deploy-managed-pubsub`. The managed workflow store is on by default and is all this needs.

## 4. Confirm the root override is in place

The first run of this spike failed here, and the second one found out why.

`diagrid dev run` builds a tunnel listener, and Dapr's security provider refuses to do that as UID 0:

```
error creating diagrid security provider: current user UID(0) is root.
Dapr must be run as a non-root user in Kubernetes environments.
```

The sandbox gives you a root shell. The check is aimed at containers in Kubernetes, which this is not, so the override is the right answer. Setting it from `/etc/profile.d` did **not** work: this terminal runs `/bin/bash` without `-l`, so it is a non-login shell and `profile.d` is never read.

So the setup now sets it from four places at once, each with its own marker. **This is the measurement — run it before anything else:**

```bash
env | grep -E 'LAB_PROBE|DAPR_UNSAFE' | sort
```

Copy the whole output onto the issue. Each marker means a different thing:

| Marker | Set from | What it tells Part C |
|---|---|---|
| `LAB_PROBE_VM_ENV` | the module's `lab_environment` | terminals inherit the VM environment — the module can set it, nothing else needed |
| `LAB_PROBE_ROOTRC` | `/root/.bashrc` | bash reads the user rc file; a lab script can set it per-image |
| `LAB_PROBE_BASHRC` | `/etc/bash.bashrc` | this image's bash is built with `-DSYS_BASHRC` |
| `LAB_PROBE_PROFILED` | `/etc/profile.d` | the control. Expected absent; if it is present, something changed |

`DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true` in that output means you are good — carry on to the next section.

**If it is missing entirely,** all four failed, which is itself the finding. Record it, then set it by hand and continue:

```bash
export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true
```

## 5. The actual test

```bash
cd /root/university-labs/durable-agents
cd langgraph/demo1-damage-control
diagrid dev run -f dev-damage-control.yaml --approve
```

**Watch for two lines, in this order:**

1. `Uvicorn running on http://0.0.0.0:5601` — the app is listening. This does **not** mean the connection works; it is the line Part A proved is a lie.
2. `READY: damage-control accepts runs` — **this is the answer.** The connection is established and Diagrid is accepting work.

**Record the gap between them.** On a developer machine it was 2 to 6 seconds. If it is much longer here, that is a number page 2 of the real lab has to prepare the learner for.

### If READY never appears

The app prints a `STILL WAITING:` line every 30 seconds with the last error on it. Record that error verbatim — it is the whole finding. Likely candidates:

- the connection is blocked outbound, which is the answer this spike exists to find
- the login did not carry into the `diagrid dev run` process
- the project or app ID is wrong

Leave it running for a few minutes before concluding. Then stop with a single `Ctrl+C` and let the 10-second grace period finish.

## 6. Optional: a real run

Only if you have an OpenAI key to hand. It proves the whole path rather than just the connection.

Replace the placeholder, in the **Diagrid CLI** window, with the app stopped:

```bash
cd /root/university-labs/durable-agents/langgraph/demo1-damage-control/damage-control
printf 'OPENAI_API_KEY=%s\n' "YOUR_KEY_HERE" > .env
cd ..
diagrid dev run -f dev-damage-control.yaml --approve
```

Wait for READY, then in the **curl** window:

```bash
curl -s -X POST http://localhost:5601/agent/run \
  -H 'Content-Type: application/json' \
  -d '{"task": "Hull plating alarm on deck 7, fault deck7-plating"}' | jq
```

Expect `TOOL 1`, `TOOL 2`, `TOOL 3` in the app window and a repair order in the answer.

## 7. Clean up

```bash
diagrid project delete spike-dev-run
```

Delete only the project you created. The org is shared.

## 8. The other half of this spike

The issue also asks for the same proof on a **GitHub-hosted runner**, with `diagrid login --api-key`.

`.github/workflows/spike-dev-run.yml` on this branch does exactly that and is `workflow_dispatch` only. It cannot run until the `DIAGRID_API_KEY` and `OPENAI_API_KEY` repository secrets exist — which is an owner step that also gates Part A's smoke tests and Part B's CI, so it is worth doing early.

## What to record on DEV-1032

- Did `diagrid version` work after an unattended install?
- The full `env | grep -E 'LAB_PROBE|DAPR_UNSAFE'` output from section 4. Which of the four delivery mechanisms reached the terminal decides where Part C sets this.
- Did READY appear, and how long after the uvicorn line?
- If not, the `STILL WAITING:` error verbatim.
- Whether the optional real run completed.
- Anything the sandbox did that a developer machine does not.

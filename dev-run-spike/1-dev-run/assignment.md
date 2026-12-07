# diagrid dev run from a sandbox VM

This lab is not a lesson. It answers one question, and everything in the Durable Agents track assumes the answer is yes:

**Does `diagrid dev run` establish a local app connection from inside an Instruqt sandbox VM?**

Outbound HTTPS works in the sandbox. A Diagrid local app connection is a different thing and has never been exercised here. If it does not work, the track does not work as designed.

Delete this lab once the question is answered.

## The tests

Each one below is a **single self-contained block**: it carries its own `cd` and its own `export`, so you can paste any one of them into a fresh terminal and it will run. Where a test genuinely needs an earlier one, the test says so in a line above the block.

| | Test | Needs |
|---|---|---|
| **T1** | The CLI installed | — |
| **T2** | Login works from the sandbox | T1 |
| **T3** | Project and agent create | T2 |
| **T4** | Which env delivery reaches the terminal | — |
| **T5** | **`diagrid dev run` connects** — the actual question | T3 |
| **T6** | A real run, end to end (optional, needs your own key) | T5 |
| **T7** | Clean up | T3 |

T4 is independent of all the others. Run it first if you like — it costs nothing and it explains T5's failure mode before you hit it.

## What the setup already did

Two things, both of which are also [Part C](https://linear.app/diagrid/issue/DEV-1033) questions:

- **Installed the Diagrid CLI** with the command `catalyst-101` gives learners, run unattended. The real lab will not do this — Part C bakes the CLI into the image — so if it failed, that is information about the image rather than a bug here.
- **Exported a placeholder `OPENAI_API_KEY`**, and started `uv sync` in the background.

It is set as an **environment variable**, not a `.env` file. The first version of this spike wrote `.env` in the app folder and the app still stopped with `OPENAI_API_KEY is not set`: the demos read `os.environ` and none of them imports `python-dotenv`. The README documents `export OPENAI_API_KEY=sk-...` and that is the only thing that works.

## Why a placeholder key is enough

The app refuses to start without `OPENAI_API_KEY` set, but it never has to be a *real* key for this spike.

The thing being measured is the line `READY: damage-control accepts runs`. The app prints it from a probe that creates a workflow through Diagrid, waits for it to be accepted, then terminates and purges it. That round trip goes app → Diagrid → app and never reaches a model.

So **the READY line appearing is exactly the proof this spike wants**: it means the local app connection is established and the backend is accepting work. A real key is needed only for T6.

---

## T1. The CLI installed

In the **Diagrid CLI** window:

```bash
diagrid version
```

If that fails, stop and record it — the install in `scripts/lab-setup.sh` did not work in this image, which Part C needs to know.

---

## T2. Login works from the sandbox

```bash
diagrid login --no-browser && diagrid whoami
```

It prints a URL and a device code. The flow leaves the lab and comes back:

1. **Click the URL in the terminal.** It opens a tab in your own browser, outside Instruqt — not the Console tab.
2. Confirm the code and sign in there.
3. **Come back to the Instruqt tab** and acknowledge the code in the terminal.

The Console tab is not used for this. `diagrid whoami` runs straight after and prints who you are. Record anything that differs from the above, because page 1 of the real lab is written from it.

---

## T3. Project and agent create

Needs T2.

```bash
diagrid project create spike-dev-run --wait --use && diagrid agent create damage-control --wait
```

No `--deploy-managed-kv` and no `--deploy-managed-pubsub`. The managed workflow store is on by default and is all this needs.

---

## T4. Which env delivery reaches the terminal

Independent of every other test.

```bash
env | grep -E 'LAB_PROBE|DAPR_UNSAFE|OPENAI' | sort
```

**Copy the whole output onto the issue.** This is a measurement, not a check.

Background: `diagrid dev run` builds a tunnel listener, and Dapr's security provider refuses to do that as UID 0:

```
error creating diagrid security provider: current user UID(0) is root.
Dapr must be run as a non-root user in Kubernetes environments.
```

The sandbox gives you a root shell, and the check is aimed at containers in Kubernetes, which this is not — so the documented override is the right answer. Setting it from `/etc/profile.d` did **not** work: this terminal runs `/bin/bash` without `-l`, so it is a non-login shell and `profile.d` is never read.

The setup now sets it from four places at once, each with its own marker:

| Marker | Set from | What it tells Part C |
|---|---|---|
| `LAB_PROBE_VM_ENV` | the module's `lab_environment` | terminals inherit the VM environment — the module can set it, nothing else needed |
| `LAB_PROBE_ROOTRC` | `/root/.bashrc` | bash reads the user rc file; a lab script can set it per-image |
| `LAB_PROBE_BASHRC` | `/etc/bash.bashrc` | this image's bash is built with `-DSYS_BASHRC` |
| `LAB_PROBE_PROFILED` | `/etc/profile.d` | the control. Expected absent; if it is present, something changed |

`OPENAI_API_KEY` rides the same four mechanisms, so whichever markers appear tells you about both.

You do not need to act on the result — **T5 sets both variables itself** so it runs either way.

---

## T5. `diagrid dev run` connects

This is the question the spike exists to answer. Needs T3.

The two `export` lines are deliberate belt-and-braces: they make this block work whatever T4 reported.

```bash
cd /root/university-labs/durable-agents/langgraph/demo1-damage-control && \
  export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true && \
  export OPENAI_API_KEY=sk-placeholder-not-a-real-key && \
  diagrid dev run -f dev-damage-control.yaml --approve
```

**Watch for three lines, in this order:**

1. `Connected App ID "damage-control" to http://localhost:5601` — the CLI's tunnel is up.
2. `Uvicorn running on http://0.0.0.0:5601` — the app is listening. This does **not** mean the backend accepts work; it is the line Part A proved is a lie.
3. `READY: damage-control accepts runs` — **this is the answer.** A workflow was created, accepted and purged through Diagrid.

**Record the gap between lines 2 and 3.** On a developer machine it was 2 to 6 seconds. If it is much longer here, that is a number page 2 of the real lab has to prepare the learner for.

### If READY never appears

The app prints a `STILL WAITING:` line every 30 seconds with the last error on it. Record that error verbatim — it is the whole finding. Likely candidates:

- the connection is blocked outbound, which is the answer this spike exists to find
- the login did not carry into the `diagrid dev run` process
- the project or app ID is wrong

Leave it running for a few minutes before concluding. Then stop with a single `Ctrl+C` and let the 10-second grace period finish.

---

## T6. A real run, end to end

Optional, and only if you have an OpenAI key to hand. It proves the whole path rather than just the connection. Needs T5 to have reached READY.

Stop the app from T5 first, then, in the **Diagrid CLI** window:

```bash
cd /root/university-labs/durable-agents/langgraph/demo1-damage-control && \
  export DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true && \
  export OPENAI_API_KEY=YOUR_KEY_HERE && \
  diagrid dev run -f dev-damage-control.yaml --approve
```

Wait for READY, then in the **curl** window:

```bash
curl -s -X POST http://localhost:5601/agent/run \
  -H 'Content-Type: application/json' \
  -d '{"task": "Hull plating alarm on deck 7, fault deck7-plating"}' | jq
```

Expect `TOOL 1`, `TOOL 2`, `TOOL 3` in the app window and a repair order in the answer.

---

## T7. Clean up

```bash
diagrid project delete spike-dev-run
```

Delete only the project you created. The org is shared.

---

## The other half of this spike

The issue also asks for the same proof on a **GitHub-hosted runner**, with `diagrid login --api-key`.

`.github/workflows/spike-dev-run.yml` on this branch does exactly that and is `workflow_dispatch` only. It cannot run until the `DIAGRID_API_KEY` and `OPENAI_API_KEY` repository secrets exist — which is an owner step that also gates Part A's smoke tests and Part B's CI, so it is worth doing early.

## What to record on DEV-1032

- **T1:** did `diagrid version` work after an unattended install?
- **T4:** the full `env | grep` output. Which of the four delivery mechanisms reached the terminal decides where Part C sets this.
- **T5:** did READY appear, and how long after the uvicorn line? If not, the `STILL WAITING:` error verbatim.
- **T6:** whether the real run completed.
- Anything the sandbox did that a developer machine does not.

Already answered, on 2026-12-07:

- `diagrid dev run` **does** connect from the sandbox — `Connected App ID "damage-control" to http://localhost:5601`, with the UID override exported by hand.
- `/etc/profile.d` does not reach an Instruqt terminal; it is a non-login shell.
- A `.env` file does nothing. The README sentence "the lab's setup script puts your `OPENAI_API_KEY` in place" is only true if the lab **exports** it — and a real key cannot go in `lab_environment`, because learners can read it.

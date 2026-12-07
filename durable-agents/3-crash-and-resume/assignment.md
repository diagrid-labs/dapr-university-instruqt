# Crash it and watch it resume

*Ship's log, Meridian.* The deck 7 fault is filed and the officer handled it without complaint. Nothing has gone wrong yet, which is the problem: a run that completes proves very little. The bridge wants to know what the ship loses when the officer's worker dies halfway through the job.

In this lab you'll start a second version of the officer, kill it four seconds into the ten-second routing check, and start it again without posting anything. The run you never restarted finishes on its own, and the rest of the lab is counting what ran twice and what didn't. This hands-on lab takes about 8 minutes to complete.

## 1. Before you start

The app you're about to start registers as `damage-control` on port 5601 — the same app ID and the same port as the previous lab's. The two cannot run at once.

So look at the **Diagrid CLI** window. If the previous lab's app is still running there, press `Ctrl+C` and wait until the shell prompt is back. If the prompt is already there, you're ready.

> [!IMPORTANT]
> Press `Ctrl+C` **once**, and give it the time it asks for. `diagrid dev run` has a grace period of about ten seconds: it stops the app and disconnects the app ID from your project, so the next `diagrid dev run` gets a clean connection rather than one the project still thinks is in use. Don't press it a second time to hurry it along — wait for the prompt.

## 2. A second app, built to be killed

Demo 2 is the same officer. Same three tools, same slow one in the middle, same prompt, same model. What's different is the HTTP surface, and it's different on purpose.

| Request | What it does |
| --- | --- |
| `POST /crash/run` | Starts a run **under a workflow instance ID you choose**, and waits for its answer. Post the same ID again and it attaches to the run that is already there and hands back the answer that run recorded, rather than starting a second one. |
| `POST /crash/kill` | Kills the process outright, the way a crashing worker goes. One log line, no response — the process is gone before a response can be written. |

> [!IMPORTANT]
> **Those two are the whole of this demo.** `POST /agent/run` and `GET /agent/run/{id}` from the previous lab are *not* here. Those two routes come from `runner.serve()`, and demo 2 is the one demo in this track that doesn't call it: `serve()` builds a FastAPI app of its own with no room on it for the `/crash` routes, so this demo builds its app by hand instead.
>
> That leaves **nothing to poll**. There is no `GET` here to ask how a run is getting on. The Console is where you watch a run, and posting the same `id` again is how you collect its answer at the end.

**Nothing is armed.** The crash is something you ask for. `POST /crash/run` takes a `kill_after_seconds` field, and the clock it starts runs *inside* `check_power_routing`, so the crash lands at a known point in the slow tool instead of wherever your reflexes put it. Leave the field out and nothing is armed at all; the run waits for you and you crash the app yourself with `POST /crash/kill`.

This lab arms it, for a plain reason: `POST /crash/run` blocks until the run answers, so the **curl** window is busy for as long as the run lasts, and there is no third terminal to send the kill from. Letting the app kill itself is the same crash without the race.

The working range for `kill_after_seconds` is **1 to 9**. The crash has to land while `check_power_routing` is still running or there is nothing in flight to resume, and that tool runs for ten seconds. Ask for 10 or more and the app clamps the value and says so, rather than letting the crash land after the tool has already returned:

```text,nocopy
NOTE: kill_after_seconds=12 is not inside check_power_routing, which runs for 10s. Arming 9s instead, so the crash lands while the tool is still in flight and there is a run to resume.
```

> [!NOTE]
> **Don't reach for `Ctrl+C` as the crash.** `Ctrl+C` asks for an orderly shutdown, and an orderly shutdown is the one thing this lab is not about: the server's handler lets the in-flight request finish first, and the in-flight request here is the `/crash/run` that is waiting on the whole run. The likely outcome is the run completing normally. `kill_after_seconds` and `/crash/kill` both go through `os._exit`, which is a crash rather than a controlled exit wearing a crash's name. Keep `Ctrl+C` for stopping an app you're finished with.

## 3. Start it

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Diagrid CLI** window, and go to the track folder first:

```bash,run
cd /root/university-labs/durable-agents
```

Then start your framework's second demo. Same framework as the last lab — the project still has that framework's agent registered.

<details>
   <summary><b>CrewAI</b></summary>

Navigate to the *crewai/demo2-crash-recovery* folder:

```bash,run
cd crewai/demo2-crash-recovery
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-crash-recovery.yaml --approve
```

</details>

<details>
   <summary><b>LangGraph</b></summary>

Navigate to the *langgraph/demo2-crash-recovery* folder:

```bash,run
cd langgraph/demo2-crash-recovery
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-crash-recovery.yaml --approve
```

</details>

<details>
   <summary><b>Strands</b></summary>

Navigate to the *strands/demo2-crash-recovery* folder:

```bash,run
cd strands/demo2-crash-recovery
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-crash-recovery.yaml --approve
```

</details>

Different run file, `dev-crash-recovery.yaml`, same app ID and same port. Wait for the same line as before:

```text,nocopy
== APP - damage-control == READY: damage-control accepts runs
```

Not `Uvicorn running`, which comes earlier and means less. You'll wait for `READY:` twice in this lab, and the second time is more interesting than the first.

## 4. Run it under an ID you own, and let it die

Use the **curl** window. This starts the run as `fault-4471` — a name you chose, so it's the name you'll look up — and arms the crash four seconds into the ten-second routing check:

```bash,run
curl -s -X POST localhost:5601/crash/run -H "Content-Type: application/json" -d '{"id": "fault-4471", "prompt": "Hull plating alarm on deck 7", "kill_after_seconds": 4}'
```

The **curl** window prints nothing and the command exits non-zero (56, "connection reset"). That's not an error to fix: the connection died with the process it was talking to, which is what a crash looks like from the outside.

The **Diagrid CLI** window stops in the middle:

```text,nocopy
🔁 Workflow dapr.langgraph.DamageControl.workflow run fault-4471 started on damage-control: https://catalyst.diagrid.io/workflows/damage-control/fault-4471?project=meridian-repair
== APP - damage-control == TOOL 1 read_sensor_log fault_id=deck7-plating
== APP - damage-control == TOOL 2 check_power_routing fault_id=deck7-plating (10s) -- this process kills itself 4s from here, as kill_after_seconds asked
== APP - damage-control == CRASH killing this process 4s into check_power_routing, as asked by kill_after_seconds
❌ App process "damage-control" exited with exit code: 1
ℹ️  App already stopped: damage-control
✅ Disconnected App ID "damage-control"
ℹ️  Shutting down...
Dev session failed: App process "damage-control" exited with exit code: 1
```

`TOOL 1` finished. `TOOL 2` announced itself and never came back. `TOOL 3` never ran at all. The workflow name carries your framework, so yours reads `dapr.crewai.…`, `dapr.langgraph.…` or `dapr.strands.…`, and the instance ID is the one you asked for rather than a generated one.

The dev session ended with the app, so there's nothing left to `Ctrl+C` — the prompt is already back.

## 5. Look at the Console before you restart

Everything the officer had done is gone from this sandbox: the process that held it is dead and nothing is listening on 5601. The run, though, was never in the app. It is in your project, waiting for a worker.

The **Diagrid CLI** window is free now, so ask the project directly:

```bash,run
diagrid workflow list --id damage-control
```

```text,nocopy
APP ID            WORKFLOW ID    NAME                                     START AT                          END AT    STATUS
damage-control    fault-4471     dapr.langgraph.DamageControl.workflow    2026-12-04T16:26:30.519714236Z              running
```

A start time, no end time, and a status of `running` — for a run whose worker died a minute ago. Nothing is executing it; it is simply unfinished, and it will stay unfinished until something connects that can carry on.

Now open the **Diagrid Console** tab, go to **Agents**, select `damage-control` and open **Executions**. `fault-4471` is at the top, and it has not completed. Select it and the step graph is drawn as far as the run got: the steps that finished are there with their timings, and the run stops at the slow tool.

**This is the part a local Redis can't show you.** A crashed agent on a developer machine leaves you with a terminal that stopped and a store you'd have to read by hand to find out whether anything survived. Here the unfinished run is a thing you can look at, by the name you gave it, from a browser tab, while nothing at all is running.

## 6. Restart the app

Go back to the **Diagrid CLI** window and start the app again. Same folder, same command, same run file:

```bash,run
diagrid dev run -f dev-crash-recovery.yaml --approve
```

**Post nothing.** The scheduler hands the unfinished run to the new worker as soon as it connects, which can be *before* the app's `READY:` line — the resumed activity doesn't wait for the readiness probe, which is only there for runs you start yourself. The terminal you never touched shows:

```text,nocopy
== APP - damage-control == TOOL 2 check_power_routing fault_id=deck7-plating (10s) -- kill the app now (POST /crash/kill) to watch the run resume
== APP - damage-control == READY: damage-control accepts runs
== APP - damage-control == TOOL 3 order_repair fault_id=deck7-plating order_id=RO-6812
```

The second `TOOL 2` line reads differently from the first because nothing is armed this time. The value you sent lived in the memory of the process that died, so the restarted app read none and armed nothing — and the tool offers you the manual crash instead.

**That is the lesson, and it's arithmetic.** Count the `TOOL` lines across both terminals, the one that died and the one that finished:

| Tool | Times it ran | Why |
| --- | --- | --- |
| `TOOL 1 read_sensor_log` | **once in total** | It had finished. Its result was replayed from the workflow's history, not worked out a second time. |
| `TOOL 2 check_power_routing` | **twice in total** | It was in flight when the process died, so the activity ran again from the start. |
| `TOOL 3 order_repair` | **once in total** | It hadn't started yet. It ran for the first time after the restart. |

Nothing finished was repeated, nothing was lost, and no model call was paid for twice.

> [!NOTE]
> **You're counting out of a scrolling terminal, and it has other things in it.** Diagrid probes the app with `GET /` every few seconds, no demo in this track serves a `/` route, and so a 404 line lands between the `TOOL` lines often enough that at least one usually falls right in the middle of them. The log is where you *see* this happen, immediately and where you already are. Section 7 is where the count is settled.

<details>
   <summary><b>Strands: the warning that lands in a different place</b></summary>

Your restarted process logs this line once, somewhere after `TOOL 3`:

```text,nocopy
== APP - damage-control == No state store configured for runner 'damage-control': conversation history is kept in this process only and will not survive a restart or be shared between replicas. Add a Dapr state component named 'agent-memory' (or pass state_store) for durable history.
```

It's the SDK's own line, **it is true**, and on the face of it it is the exact opposite of what you just watched happen. It isn't. Read it closely: it is about **conversation history between runs** — what the officer remembers of an *earlier* conversation that shared its session. That isn't configured here, so it lives in the process and dies with it. One run's own progress is a different thing, it lives in the workflow, and the workflow is durable whether any history is stored or not.

**Where the line appears is this lab's lesson showing up in the logging.** The warning is printed the first time a process touches the history store, and the two ends of the conversation are two different steps in the graph you read on the previous lab:

- On the **fresh** run in section 4, the first step is `strands_load_history`, so the line landed right after `READY:`, before `TOOL 1`.
- On the **restarted** process, `strands_load_history` never ran. It had completed before the crash, so it was replayed from history rather than executed again — exactly as `TOOL 1` was. The first history call this process makes is `strands_save_history`, at the end of the run, so the warning comes **after `TOOL 3`**.

Read only the fresh case and you'd conclude the warning marks the start of a run. It marks the first history access, and on a resumed run that is the save at the end.

</details>

<details>
   <summary><b>LangGraph: if you see TOOL 1 twice</b></summary>

If the arithmetic above comes out as `TOOL 1` **twice** rather than once, nothing is broken and the test for it is working. Here is what happened.

The prompt asks the officer to call one tool at a time, but a model is free to ask for two in one turn. LangGraph runs every tool call in the model's last message inside one `tools` node, and one graph node is **one durable step**. So two tools in one turn sit in a single activity, and a crash inside the second takes the first down with it: when the run resumes, that one step runs again and both tools run with it.

Durable execution did exactly what it promises — it re-ran the step that was interrupted, and only that step. What changed is that the step held two tools instead of one, so the arithmetic reads differently. It is also precisely why `order_repair` is written the way section 8 describes.

CrewAI and Strands can't show this, whatever the model asks for: their runners issue one activity per tool call, always.

</details>

## 7. Read the step graph

Open the **Diagrid Console** tab again and the same execution, `fault-4471`. This is where the count stops depending on a terminal that scrolls.

The graph is drawn from the workflow's history — the record the crash couldn't touch, because it was never in the app. It has the **same shape as the clean run you read on the previous lab**: the same step names, the same number of them, one continuous run from `start` to `end`. The crash did not add a step, restart the graph, or begin a second execution. There is one execution here and it is the one you started before the app died.

Find your framework's shape:

<details>
   <summary><b>CrewAI</b></summary>

```text,nocopy
start → call_llm_activity → execute_tool_activity    TOOL 1
      → call_llm_activity → execute_tool_activity    TOOL 2, the ten-second one
      → call_llm_activity → execute_tool_activity    TOOL 3
      → call_llm_activity → end
```

The crash landed in the **second `execute_tool_activity`**. One `execute_tool_activity` per tool call, always, so each of the three tools is its own step.

</details>

<details>
   <summary><b>LangGraph</b></summary>

```text,nocopy
start → officer → evaluate_condition_activity → tools    TOOL 1
      → officer → evaluate_condition_activity → tools    TOOL 2, the ten-second one
      → officer → evaluate_condition_activity → tools    TOOL 3
      → officer → evaluate_condition_activity → end
```

The crash landed in the **second `tools` step**. One `tools` step covers every tool call in that turn, which is what the LangGraph note in section 6 is about.

</details>

<details>
   <summary><b>Strands</b></summary>

```text,nocopy
start → strands_load_history
      → strands_call_model → strands_execute_tool    TOOL 1
      → strands_call_model → strands_execute_tool    TOOL 2, the ten-second one
      → strands_call_model → strands_execute_tool    TOOL 3
      → strands_call_model                           the assessment, no tool call
      → strands_save_history → end
```

The crash landed in the **second `strands_execute_tool`**. One `strands_execute_tool` per tool call, always, so each of the three tools is its own step. `strands_load_history` at the front is the step the warning in section 6 is about — it completed before the crash and was replayed, not re-run.

</details>

**One step per tool, and three tool steps for three tools.** That is the reading the page turns on, and it is what the terminal could not quite settle for you. `read_sensor_log` is one step and it was done once. `order_repair` is one step and it was done once. And the extra `TOOL 2` line in your log is not an extra step in this graph: it is **one step that was executed twice**.

That distinction is the whole of the next section.

## 8. At least once

Durable execution does not repeat completed steps. A step that was *interrupted* is a different case: the platform cannot know how far it got, so it runs it again. A Dapr activity therefore runs **at least once**, not exactly once — and a tool with a side effect has to be written for that.

`order_repair` is this demo's example, and the demo is written to survive it. Its order ID is *derived* from the fault rather than generated:

```text,nocopy
deck7-plating       →  RO-6812
deck3-coolant       →  RO-0984
deck9-sensor-array  →  RO-1736
```

`order_id_for` takes a SHA-256 digest of the fault ID and reduces it to four digits. The same fault always files the same repair order, so a second call produces the first call's answer and a replay changes nothing. (It uses `hashlib` rather than Python's built-in `hash()` on purpose: `hash()` is salted per process, so it would have handed the restarted app a different answer than the one that crashed — the very bug it guards against.)

The crash in this lab landed in `check_power_routing`, which only reads, so the tool that visibly ran twice was the safe one. That was luck, not design. `order_repair` is one step away from where the app died, and a crash three seconds later would have landed in it. **Write the tool so it doesn't matter which one the crash picks**, or the ship ends up with two repair orders for one crack in the hull.

## 9. Collect the answer the crash took with it

The run finished, but the request that was waiting for its answer died with the first process. So ask again, from the **curl** window — same ID, and no `kill_after_seconds` this time:

```bash,run
curl -s -X POST localhost:5601/crash/run -H "Content-Type: application/json" -d '{"id": "fault-4471", "prompt": "Hull plating alarm on deck 7"}' | jq
```

This does not start a second run. The app finds `fault-4471` already there, attaches to it, and hands back the answer that run recorded — saying exactly that, so a recorded answer can never be read as a fresh one. This is a CrewAI answer, with the assessment cut short:

```json,nocopy
{
  "id": "fault-4471",
  "result": "The hull plating on deck 7 shows 0.42 kPa of stress above nominal at frame 12 ... Repair order RO-6812 has been filed.",
  "message": "run fault-4471 already exists and is WorkflowStatus.COMPLETED; this is the answer it recorded, not a new run"
}
```

**`result` is the officer's answer in your framework's own shape**, not this track's — CrewAI and Strands hand back a string, LangGraph the whole message history, as the previous lab's table describes. What doesn't vary is the repair order: the assessment names **`RO-6812`**, the same order an uncrashed run would have filed, from a run that was killed halfway through.

## 10. Leave the app running

**Don't stop the app this time.** The next lab uses the same one, and starting it again costs you a minute you don't need to spend. Leave `diagrid dev run` running in the **Diagrid CLI** window and move on.

---

The officer was killed mid-repair and finished the job anyway. You started a run under a name you chose, killed the process four seconds into the slow tool, and started it again without posting anything: the completed work replayed from the workflow's history, the interrupted tool ran a second time, and the repair order came out as `RO-6812` either way.

## What's next?

The run recovered on its own, which is the good case. The next lab is the other one: a run that is going wrong, and what you can do about it from the Console and the CLI — find it, stop it, run it again, and throw its history away.

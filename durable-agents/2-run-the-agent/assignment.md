# Run the agent on Diagrid

*Ship's log, stardate 47659.7.* The fault on deck 7 is still open. The damage-control officer is on disk and has never been run, so nothing has read the sensor log yet.

In this lab you'll start the officer against the project you created, report the deck 7 fault, and watch it work through its three tools. Then you'll find that same run in the Diagrid Console and read it step by step. This hands-on lab takes about 7 minutes to complete.

## 1. The damage-control officer

The officer is an agent with three tools, and the tools are plain Python functions in `tools.py`. No framework, no model client and no Dapr in that file, which is why all three versions of this demo can share it unchanged:

- **`read_sensor_log`** returns the recent readings for a fault. The log holds three faults: `deck7-plating`, `deck3-coolant` and `deck9-sensor-array`.
- **`check_power_routing`** works out whether power has to be rerouted. It takes ten seconds on purpose. That's the window the next lab crashes the app in.
- **`order_repair`** files the repair order and returns its ID.

Each tool prints one line when it runs, and those three lines are how you follow a run from the terminal:

```text,nocopy
TOOL 1 read_sensor_log fault_id=deck7-plating
TOOL 2 check_power_routing fault_id=deck7-plating (10s)
TOOL 3 order_repair fault_id=deck7-plating order_id=RO-6812
```

The system prompt asks for those three in that order, one at a time, and names the fault IDs on file so the officer picks one rather than inventing one. Everything after that is the ordinary agent loop: the model decides, a tool runs, the result goes back, and the loop ends when the model answers in prose instead of calling a tool.

## 2. The code

Open the **Editor** tab and the folder for the framework you picked on the previous lab. The app is `app.py` in `<your framework>/demo1-damage-control/damage-control/`, next to the `tools.py` all three share.

Every version registers the same agent name, listens on the same port, serves the same two endpoints and sends the same words to the model. What differs is the wiring around the loop, and one thing that matters more than it looks: **what counts as one durable step.**

<details>
   <summary><b>CrewAI</b></summary>

`crewai/demo1-damage-control/damage-control/app.py`.

CrewAI drives the agent loop itself, so there is nothing to wire up: you declare the agent and CrewAI runs it. It is a `role`, a `goal`, a `backstory` and its three tools, with `LLM(model="gpt-4.1-mini")` as the model behind it. Those first three fields are what CrewAI builds the system prompt out of, so the instructions you would otherwise write as one block of text are split across three here.

`DaprWorkflowAgentRunner(agent=agent, name="damage-control")` is what makes it durable, and `runner.serve(port=...)` puts it behind HTTP.

**One durable step here is one LLM call or one tool call.** The runner has two activities, `call_llm_activity` and `execute_tool_activity`, and it uses one per model turn and one per tool call.

</details>

<details>
   <summary><b>LangGraph</b></summary>

`langgraph/demo1-damage-control/damage-control/app.py`.

This one is an explicit graph: a node called `officer` that asks the model what to do, a node called `tools` that runs what it asked for, and a conditional edge that goes back to `officer` or ends the run. Those two names are this demo's own, chosen in `builder.add_node(...)`.

`DaprWorkflowGraphRunner(graph=builder.compile(), name="damage-control")` is what makes it durable, and `runner.serve(port=...)` puts it behind HTTP.

**One durable step here is one graph node.** `ToolNode` runs every tool call in the model's last message, so a turn that asks for two tools is still one step.

</details>

<details>
   <summary><b>Strands</b></summary>

`strands/demo1-damage-control/damage-control/app.py`.

Strands drives the loop itself, so the agent is a model, a system prompt and three tools. The one piece of real setup is the model: it is built by hand here (`OpenAIModel(model_id="gpt-4.1-mini", ...)`) because Strands defaults to Amazon Bedrock, so pointing it at OpenAI has to be said out loud.

`DaprWorkflowAgentRunner(agent=agent, name="damage-control")` is what makes it durable, and `runner.serve(port=...)` puts it behind HTTP.

**One durable step here is one model call or one tool call**, with a step for loading and a step for saving the agent's conversation history around the loop.

</details>

These are not three translations of one file. The frameworks wrap different things, so the runner has different joints to cut the loop at, and the step grain you just read is the result. You'll see it as three different shapes in the Console in section 5.

![One agent, three step graphs. CrewAI: call_llm_activity then execute_tool_activity, two steps per tool call and nine in the run. LangGraph: officer, evaluate_condition_activity and tools, three per tool call and thirteen in the run, where officer and tools are this demo's own node names. Strands: strands_call_model then strands_execute_tool, two per tool call and eleven in the run.](https://www.diagrid.io/university-images/durable-agents/2-run-the-agent/step-graphs-v1.png)

## 3. Start the agent

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Diagrid CLI** window. Terminals keep their folder when you move between labs, so go to the track folder first:

```bash,run
cd /root/university-labs/durable-agents
```

Then start your framework's demo.

<details>
   <summary><b>CrewAI</b></summary>

Navigate to the *crewai/demo1-damage-control* folder:

```bash,run
cd crewai/demo1-damage-control
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-damage-control.yaml --approve
```

</details>

<details>
   <summary><b>LangGraph</b></summary>

Navigate to the *langgraph/demo1-damage-control* folder:

```bash,run
cd langgraph/demo1-damage-control
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-damage-control.yaml --approve
```

</details>

<details>
   <summary><b>Strands</b></summary>

Navigate to the *strands/demo1-damage-control* folder:

```bash,run
cd strands/demo1-damage-control
```

Start the app and connect it to your project:

```bash,run
diagrid dev run -f dev-damage-control.yaml --approve
```

</details>

`diagrid dev run` starts the app here in the sandbox and connects it to your project as `damage-control`. The run file in the demo folder says how: `uv run python app.py` from the `damage-control/` app folder beside it, on port 5601. The sandbox installed the dependencies in the background while you were reading the first lab, so this is usually quick; if you got here fast, the first start waits for that to finish.

**Wait for this line before you post anything:**

```text,nocopy
== APP - damage-control == READY: damage-control accepts runs
```

> [!IMPORTANT]
> `Uvicorn running on http://0.0.0.0:5601` appears earlier and means less. The port is open a few seconds before Diagrid has finished wiring the app connection, and a run posted into that gap comes back `HTTP 500 failed to create workflow instance: context canceled`. The app prints `READY:` once a run will really be accepted, so that's the line to wait for.

> [!NOTE]
> **This window is noisier than you'd expect, and some of it is nothing.** Once the app is connected, Diagrid probes it every few seconds with `GET /`, and no demo in this track serves a `/` route, so each probe answers with a 404 line. There's a single `GET /dapr/config` 404 at startup too. Both are normal. Read past them and look for the `TOOL` lines.
>
> On Strands you'll also see one `No state store configured for runner 'damage-control'` warning. It's true, and it's about the agent's memory of *earlier* runs rather than about this run. The next lab comes back to it.

On LangGraph, some of it is not nothing. Its runner prints a pair of lines per graph node, so about a dozen of them across a run, in among the 404s:

```text,nocopy
== APP - damage-control ==   [WORKFLOW] Step 3, pending_nodes=['tools']
== APP - damage-control ==   [ACTIVITY] Executing node 'tools' as Dapr activity
```

That is the graph being walked one node at a time, and those nodes are the durable steps you'll see drawn in the Console in section 5. CrewAI and Strands print nothing of their own between the `TOOL` lines.

## 4. Report the fault

Use the **curl** window. This posts the fault report the officer has been waiting for:

```bash,run
curl -s -X POST localhost:5601/agent/run -H "Content-Type: application/json" -d '{"task": "Hull plating alarm on deck 7"}' | tee /tmp/deck7-run.json | jq
```

The call blocks for 15 to 20 seconds, because it returns when the run is finished. (`tee` keeps a copy of the answer in `/tmp/deck7-run.json`, so the next command can read the run's ID out of it without starting a second run.)

While you wait, watch the **Diagrid CLI** window. The whole story is there:

```text,nocopy
🔁 Workflow dapr.langgraph.DamageControl.workflow run graph-6c190342-281c6199 started on damage-control: https://catalyst.diagrid.io/workflows/damage-control/graph-6c190342-281c6199?project=meridian-repair
== APP - damage-control == TOOL 1 read_sensor_log fault_id=deck7-plating
== APP - damage-control == TOOL 2 check_power_routing fault_id=deck7-plating (10s)
== APP - damage-control == INFO:     10.0.84.181:0 - "GET / HTTP/1.1" 404 Not Found
== APP - damage-control == TOOL 3 order_repair fault_id=deck7-plating order_id=RO-6812
== APP - damage-control == INFO:     127.0.0.1:60176 - "POST /agent/run HTTP/1.1" 200 OK
```

Three tools, once each, in the order the prompt asked for, with one of those probe 404s landing in the middle of them. The run above is a LangGraph one, with its `[WORKFLOW]` and `[ACTIVITY]` pairs left out to keep the shape visible: the workflow name carries the framework, so yours reads `dapr.crewai.…`, `dapr.langgraph.…` or `dapr.strands.…`. That `🔁` line is a link straight to the run in the Console, but clicking it opens a tab in your own browser, outside this lab. Section 5 gets to the same place through the **Diagrid Console** tab.

The answer is JSON, and **its shape belongs to the framework, not to this track.** All three carry `instance_id`, `workflow_id` and `type`, and then:

| Framework | Instance ID | The officer's assessment is in | Also carries |
|---|---|---|---|
| CrewAI | `crewai-…` | `final_response` | `iterations` (model turns, 4 on a clean run), `status` |
| LangGraph | `graph-…` | `output.messages[-1].content` | `steps` (graph nodes run, 7 on a clean run), `status` |
| Strands | `strands-…` | `result` | `tool_calls`, one entry per tool call with its arguments |

This is a CrewAI answer, from a different run than the log above, with the assessment cut short:

```json,nocopy
{"instance_id":"crewai-b5d0b23c-eb78a6b5","type":"workflow_completed","workflow_id":"crewai-b5d0b23c-eb78a6b5","final_response":"The recent sensor readings for deck 7's hull plating indicate a hull stress of 0.42 kPa above nominal at frame 12 ... A repair order has been successfully filed, with the ID RO-6812.","iterations":4,"status":"completed"}
```

The prose changes from run to run. The repair order doesn't: `deck7-plating` always files `RO-6812`, because `order_repair` derives the ID from the fault instead of generating one. That is not decoration, and the next lab is where it pays off.

Ask the app for the run's status, by the ID it just handed back. The answer below belongs to the LangGraph run from the terminal log, so its ID is that one's and not the CrewAI body's:

```bash,run
curl -s localhost:5601/agent/run/$(jq -r '.instance_id' /tmp/deck7-run.json) | jq
```

```json,nocopy
{
  "workflow_id": "graph-6c190342-281c6199",
  "status": "WorkflowStatus.COMPLETED",
  "custom_status": null,
  "created_at": "2026-12-04 16:23:33.249172",
  "last_updated_at": "2026-12-04 16:23:48.587433"
}
```

`status` is the stringified Dapr enum, so it reads `WorkflowStatus.COMPLETED` rather than `COMPLETED`.

A run that *failed* also answers HTTP 200, with `"type":"workflow_failed"` in the body. The status is what tells you how it went, not the HTTP code.

## 5. Find the run in the Diagrid Console

Open the **Diagrid Console** tab. Your project `meridian-repair` should be selected; if it isn't, pick it from the project list.

Go to **Agents**. There is one row, `damage-control`, and the framework you picked is on it.

Diagrid had nothing to say about the framework until a few minutes ago. `diagrid agent create` on the first lab registered an identity, and an identity has no framework at all; the framework is something the app says about itself when it connects, which is what `diagrid dev run` did in section 3. Diagrid keeps it on that runtime registration — it is what `diagrid agent list` can sort the agents by. So if you looked at this list between the two labs and found the row with no framework on it, nothing was broken: the officer simply hadn't reported for duty yet.

How the Console labels it — the heading over that value, and the exact word it prints for your framework — is one thing this track leaves you to read rather than quoting in advance. The list, the project and the commands are the same whichever of the three you chose. This row is the one place the choice shows, and it is the whole "any agent framework" claim in one word.

Select `damage-control` and the agent's detail page opens. What it has to draw on is the registration your app made rather than the file you read in section 2: the three tools the officer can call (`read_sensor_log`, `check_power_routing`, `order_repair`), the model behind it (`gpt-4.1-mini`) and the instructions it was registered with. Which of those this page puts on screen, and how, is worth the look — none of it was typed into the Console by anyone.

What those instructions are is your framework's doing, not Diagrid's. CrewAI registers a role, a goal and a backstory, and lets CrewAI build the prompt out of them. Strands registers one system prompt. LangGraph registers a compiled graph, and the prompt lives inside the `officer` node rather than beside it.

Now open **Executions**. The run you just made is at the top, marked completed, with its duration: 15 to 20 seconds, most of which is the ten-second routing check. Select it, and the **step graph** is drawn below: the agent loop, one node per checkpoint, start to end, with the timings on each step. The ten-second tool is the one you can spot without reading the labels.

Depending on your organization's data-sharing setting, a step's input and output may be withheld (`"withheld": true`) rather than stored. The graph and the timings are there either way; it is the payloads that the setting governs.

**The three frameworks do not draw the same graph**, and that's the point of having run your own. Open the one that matches your framework:

<details>
   <summary><b>CrewAI</b></summary>

Nine steps, start and end included:

```text,nocopy
start → call_llm_activity → execute_tool_activity    TOOL 1
      → call_llm_activity → execute_tool_activity    TOOL 2, the ten-second one
      → call_llm_activity → execute_tool_activity    TOOL 3
      → call_llm_activity → end
```

One `call_llm_activity` per model turn and one `execute_tool_activity` per tool call, always: the runner issues one activity at a time, however the model groups its requests. The last `call_llm_activity` is the turn where the model wrote the assessment instead of asking for a fourth tool, which is what ends the run.

These step names come from the framework's runner and are fixed. Any CrewAI agent you run on Diagrid draws its graph out of these two.

</details>

<details>
   <summary><b>LangGraph</b></summary>

Thirteen steps, start and end included:

```text,nocopy
start → officer → evaluate_condition_activity → tools    TOOL 1
      → officer → evaluate_condition_activity → tools    TOOL 2, the ten-second one
      → officer → evaluate_condition_activity → tools    TOOL 3
      → officer → evaluate_condition_activity → end
```

> [!IMPORTANT]
> **`officer` and `tools` are this demo's own graph node names, not LangGraph's and not Diagrid's.** The runner registers one activity per graph node and names it after the node, so these steps read back the names you saw in `builder.add_node(...)` in section 2. A LangGraph agent whose nodes were called something else would draw a graph with those names instead.

`evaluate_condition_activity` is the conditional edge after `officer` being evaluated: carry on to `tools`, or end. One `tools` step covers every tool call in that turn, which is why this graph has three of them for three tools and would still have one for a turn that asked for two.

**Thirteen here, `"steps": 7` in the answer in section 4, and both are right.** The seven are the graph's own nodes — four `officer` and three `tools` — which is what LangGraph counts. The Console draws the durable steps, and those are the same seven plus `start`, `end` and a conditional-edge check after each `officer`.

</details>

<details>
   <summary><b>Strands</b></summary>

Eleven steps, start and end included:

```text,nocopy
start → strands_load_history
      → strands_call_model → strands_execute_tool    TOOL 1
      → strands_call_model → strands_execute_tool    TOOL 2, the ten-second one
      → strands_call_model → strands_execute_tool    TOOL 3
      → strands_call_model                           the assessment, no tool call
      → strands_save_history → end
```

One `strands_call_model` per model turn and one `strands_execute_tool` per tool call. These names come from the framework's runner and are fixed, so any Strands agent on Diagrid draws its graph out of them.

> [!IMPORTANT]
> **The two history steps are not the run's own progress.** `strands_load_history` and `strands_save_history` are the agent's conversation history *across* runs that share a `session_id` — what it remembers of an earlier conversation. That's the memory the warning in section 3 is about, and it's the only framework of the three that keeps it in the graph.
>
> This run's own progress lives in the workflow itself, and the workflow is durable whether any history is stored or not. The next lab is built on exactly that difference.

</details>

Whichever shape you got, every step in it is a checkpoint: Diagrid recorded its result as it finished. That is the whole mechanism behind the next lab.

## 6. Stop the application

Go back to the **Diagrid CLI** window and press `Ctrl+C` to stop the app. The next lab starts a second app with the same name on the same port, so this one has to be out of the way.

> [!IMPORTANT]
> **Press it once, and wait for the prompt.** `diagrid dev run` takes about ten seconds to stop the app and disconnect the app ID from your project, and a terminal that looks stuck is usually one in the middle of doing that. A second `Ctrl+C` cuts it short rather than hurrying it along.

### Trying a second framework?

Only if you want to run this lab again with another one. All three register as `damage-control` on purpose, so the next framework would connect as an identity the last one has already registered under its own name. Delete the agent and create it again, so the one you switch to starts from a clean registration.

> [!IMPORTANT]
> **Deleting the agent takes its workflow runs with it**, so the Console has nothing left to show for the framework you were on. Read the run you care about before you switch, not after.

Delete the agent in the **Diagrid CLI** window:

```bash,run
diagrid agent delete damage-control --wait --yes
```

Then create it again, and start from section 3 with the other framework's folder:

```bash,run
diagrid agent create damage-control --wait
```

---

The officer handled the fault: three tools, in order, and a repair order filed under `RO-6812`. You started your framework's agent against your own project, reported the deck 7 fault, and read the finished run back in the Console as a graph of checkpoints rather than as a line of log output.

## What's next?

Nothing has gone wrong yet, and a run that completes proves very little about durability. In the next lab you'll start a second version of the officer, kill it four seconds into the ten-second routing check, and start it again — and the run you never restarted will finish on its own.

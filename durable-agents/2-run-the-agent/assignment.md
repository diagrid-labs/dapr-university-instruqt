# Run the agent on Diagrid

*Ship's log, stardate 47659.7.* The fault on deck 7 is still open. The damage-control officer is on disk and has never been run, so nothing has read the sensor log yet.

In this lab you'll start the officer against the project you created, report the deck 7 fault, and watch it work through its three tools. Then you'll find that same run in the Diagrid Console and read it step by step. This hands-on lab takes about 7 minutes to complete.

## 1. The damage-control officer

The officer is an AI agent with three tools, and it works a fault in the same order every time:

- **`read_sensor_log`** returns the recent readings for a fault. The log holds three faults: `deck7-plating`, `deck3-coolant` and `deck9-sensor-array`.
- **`check_power_routing`** works out whether power has to be rerouted. It takes ten seconds on purpose. That's the window the next lab crashes the app in.
- **`order_repair`** files the repair order and returns its ID.

The system prompt asks for those three in that order, one at a time, and names the fault IDs on file so the officer picks one rather than inventing one. Everything after that is the ordinary agent loop: the model decides, a tool runs, the result goes back, and the loop ends when the model answers in prose instead of calling a tool. Each tool prints a line as it runs, so a run can be followed while it happens.

## 2. The code

Open the **Editor** tab and the folder for the framework you picked on the previous lab. The app is `app.py` in `<your framework>/demo1-damage-control/damage-control/`, next to `tools.py`.

`tools.py` holds the three tools from section 1, as plain Python functions. There is no framework, no model client and no Dapr in that file, which is why all three versions of this demo share it unchanged.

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

It can take a minute to appear, so give it time before you decide something has gone wrong.

> [!NOTE]
> **Not everything that scrolls past here is yours.** Your framework may add lines of its own, and where those trace the steps it is running, they are the durable steps you'll see drawn in the Console in section 5. Look for the `TOOL` lines.

<details>
   <summary><b>Strands: a WARNING to read past</b></summary>

Your app logs this line once, just after `READY:` and before the first `TOOL` line:

```text,nocopy
== APP - damage-control == No state store configured for runner 'damage-control': conversation history is kept in this process only and will not survive a restart or be shared between replicas. Add a Dapr state component named 'agent-memory' (or pass state_store) for durable history.
```

It comes from the Strands SDK, and **it is accurate**. It is just not about the thing this track is teaching.

What it's about is **conversation history**: what the officer would remember, in a later run, of what was said in an earlier one. This track never sets that up, so each run starts with a clean slate and nothing the officer remembers outlives the app process. That costs you nothing here, because every run in these four labs reports one fault and ends.

**How far a single run has got is a different thing, and that is the part Diagrid keeps.** It's recorded as the run's workflow, whether a conversation history store exists or not. The next lab is where you kill the app in the middle of a run and watch it carry on regardless.

You'll see this same warning again on that lab, printed at a different moment in the log, and that page explains why it moves.

CrewAI and LangGraph don't print it. Only Strands keeps conversation history this way.

</details>

## 4. Report the fault

The hull plating alarm on deck 7 has been open since the top of this lab, and the officer is on duty now. This is the report it has been waiting for.

Use the **curl** window to put the officer to work. **This command is what starts a run of the agent**: it posts the fault to `/agent/run`, the endpoint the app serves on port 5601, and whatever you put in `task` is the report the officer is given. It then does the job you read in the code — reads the sensor log, checks the power routing, files a repair order — and answers with what it found.

```bash,run
curl -s -X POST localhost:5601/agent/run -H "Content-Type: application/json" -d '{"task": "Hull plating alarm on deck 7"}' | tee /tmp/deck7-run.json | jq
```

The call blocks for 15 to 20 seconds, because it only answers once the run has finished. (The two commands after the `|` are housekeeping: `tee` keeps a copy of the answer in `/tmp/deck7-run.json`, so the next command can read the run's ID out of it without starting a second run, and `jq` prints the JSON so you can read it.)

While you wait, watch the **Diagrid CLI** window. The whole story is there:

```text,nocopy
🔁 Workflow dapr.langgraph.DamageControl.workflow run graph-6c190342-281c6199 started on damage-control: https://catalyst.diagrid.io/workflows/damage-control/graph-6c190342-281c6199?project=meridian-repair
== APP - damage-control == TOOL 1 read_sensor_log fault_id=deck7-plating
== APP - damage-control == TOOL 2 check_power_routing fault_id=deck7-plating (10s)
== APP - damage-control == TOOL 3 order_repair fault_id=deck7-plating order_id=RO-6812
== APP - damage-control == INFO:     127.0.0.1:60176 - "POST /agent/run HTTP/1.1" 200 OK
```

Three tools, once each, in the order the prompt asked for. The run above is a LangGraph one, with the lines its runner prints per graph node left out to keep the shape visible: the workflow name carries the framework, so yours reads `dapr.crewai.…`, `dapr.langgraph.…` or `dapr.strands.…`. That `🔁` line is a link straight to the run in the Console, but clicking it opens a tab in your own browser, outside this lab. Section 5 gets to the same place through the **Diagrid Console** tab.

The `curl` you just ran printed the officer's answer, as JSON. Every framework returns `instance_id`, `workflow_id` and `type`, because those come from the Diagrid runner. **Everything after that is the framework's own shape.** Open the one you picked and read your answer with it.

<details>
   <summary><b>CrewAI</b></summary>

The instance ID starts with `crewai-`. The officer's assessment is in **`final_response`**, and the answer also carries `iterations` (model turns, 4 on a clean run) and `status`.

A recorded answer, from a different run than the log above, with the assessment cut short:

```json,nocopy
{"instance_id":"crewai-b5d0b23c-eb78a6b5","type":"workflow_completed","workflow_id":"crewai-b5d0b23c-eb78a6b5","final_response":"The recent sensor readings for deck 7's hull plating indicate a hull stress of 0.42 kPa above nominal at frame 12 ... A repair order has been successfully filed, with the ID RO-6812.","iterations":4,"status":"completed"}
```

</details>

<details>
   <summary><b>LangGraph</b></summary>

The instance ID starts with `graph-`. The officer's assessment is in **`output.messages[-1].content`**, the last message the graph produced, and the answer also carries `steps` (graph nodes run, 7 on a clean run) and `status`.

</details>

<details>
   <summary><b>Strands</b></summary>

The instance ID starts with `strands-`. The officer's assessment is in **`result`**, and the answer also carries `tool_calls`, one entry per tool call with its arguments.

</details>

The officer's wording changes from run to run. The repair order doesn't: `deck7-plating` always files `RO-6812`, because `order_repair` derives the ID from the fault instead of generating one. That is not decoration, and the next lab is where it pays off.

Ask the app for the run's status, by the ID it just handed back. The answer below belongs to the LangGraph run from the terminal log, so its ID is that one's rather than yours:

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

Open the **Diagrid Console** tab, with your project `meridian-repair` selected.

Go to **Agents**. One row, `damage-control`, and your framework is on it. Nobody typed that in: the app says which framework it is when it connects, so this row was blank until `diagrid dev run` in section 3. It is the one place in the Console where your choice of framework shows.

Select `damage-control` for the agent's detail page: the three tools, the model (`gpt-4.1-mini`) and the instructions the officer runs on. All of it comes from what the app registered on connecting, not from the file you read in section 2.

Now open **Executions**. Your run is at the top, completed, 15 to 20 seconds of which ten is the routing check. Select it and the **step graph** is drawn below: one node per checkpoint, start to end, with each step's timing. The ten-second tool is the one you can spot without reading the labels. A step's input and output may read `"withheld": true` rather than the payload, which is your organization's data-sharing setting; the graph and the timings are there either way.

**The three frameworks do not draw the same graph.** Open yours:

<details>
   <summary><b>CrewAI</b></summary>

Nine steps, start and end included:

```text,nocopy
start → call_llm_activity → execute_tool_activity    TOOL 1
      → call_llm_activity → execute_tool_activity    TOOL 2, the ten-second one
      → call_llm_activity → execute_tool_activity    TOOL 3
      → call_llm_activity → end
```

One `call_llm_activity` per model turn, one `execute_tool_activity` per tool call. The last `call_llm_activity` is the turn where the model wrote the assessment instead of asking for a fourth tool, which ends the run.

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
> **`officer` and `tools` are this demo's own node names**, not LangGraph's and not Diagrid's. One activity per graph node, named after the node, so these read back the names from `builder.add_node(...)` in section 2.

`evaluate_condition_activity` is the conditional edge after `officer`: carry on to `tools`, or end. One `tools` step covers every tool call in that turn.

**Thirteen here and `"steps": 7` in the answer are both right.** The seven are the graph's own nodes; the Console adds `start`, `end` and a condition check after each `officer`.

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

One `strands_call_model` per model turn, one `strands_execute_tool` per tool call. Both names come from the runner and are fixed.

> [!IMPORTANT]
> **The two history steps are not this run's progress.** They are what the agent remembers *across* runs. This run's own progress lives in the workflow, which is durable whether any history is stored or not. The next lab is built on that difference.

</details>

Whichever shape you got, every step in it is a checkpoint: Diagrid recorded its result as it finished. That is the mechanism behind the next lab.

## 6. Stop the application

Go back to the **Diagrid CLI** window and press `Ctrl+C` to stop the app. The next lab starts a second app with the same name on the same port, so this one has to be out of the way.

---

The officer handled the fault: three tools, in order, and a repair order filed under `RO-6812`. You started your framework's agent against your own project, reported the deck 7 fault, and read the finished run back in the Console as a graph of checkpoints rather than as a line of log output.

## What's next?

Nothing has gone wrong yet, and a run that completes proves very little about durability. In the next lab you'll start a second version of the officer, kill it four seconds into the ten-second routing check, and start it again — and the run you never restarted will finish on its own.

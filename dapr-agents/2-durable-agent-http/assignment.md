# A durable agent with an HTTP endpoint

In this lab, you'll run a `DurableAgent` with a weather tool behind an HTTP endpoint, start a task with `curl`, and follow its workflow on the Dev Dashboard. Then you'll stop the agent halfway through a task and see it finish after a restart. This hands-on lab takes about 9 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. If an application is still running in the **Dapr CLI** window, stop it by pressing `Ctrl+C`, and wait until the prompt is back.

Agents register themselves in a Dapr state store, and that registry survives restarts. An agent from an earlier lab would show up as a tool for the agent in this lab, so clear the registry first. Use the **Dapr CLI** window:

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'agents:*' | xargs -r redis-cli DEL"
```

The command prints the number of registry entries it deleted. It prints nothing if there were none, and that is fine. Agents register again when they start.

## 1. What is a durable agent?

A `DurableAgent` runs every task as a Dapr workflow. The agent loop is split into steps, and each step is a workflow activity: a call to the LLM, a call to a tool, saving the tool result. After each activity Dapr saves the progress in a state store. If the process stops, the workflow can continue from the last saved step instead of starting over.

![A POST to /agent/run starts the dapr.agents.WeatherAgent.workflow: call_llm, run_tool with slow_weather_func, and call_llm again. The Dapr sidecar saves every step: the conversation in agent-memory and the workflow state in agent-workflow.](https://www.diagrid.io/university-images/dapr-agents/2-durable-agent-http/loop-v1.png)

The agent has two kinds of state, and each lives in its own Dapr state store:

- **Memory** is the conversation: the messages between the user, the LLM and the tools.
- **Workflow state** is the progress of the task: which activities have run and what they returned.

The demo exposes the agent over HTTP. A task starts with `POST /agent/run`, which returns an instance ID right away, and you read the progress with `GET /agent/instances/<instance-id>`.

## 2. The code

The demo app is `durable-agent`. Use the **Editor** tab and open `03_durable_agent_http.py` in the `agents/python/demo2-durable-agent-http/durable-agent` folder:

```python,nocopy
weather_agent = DurableAgent(
    name="WeatherAgent",
    role="Weather Assistant",
    instructions=["Help users with weather information"],
    tools=[slow_weather_func],
    llm=DaprChatClient(component_name="llm-provider"),
    memory=AgentMemoryConfig(
        store=ConversationDaprStateMemory(
            store_name="agent-memory",
        )
    ),
    state=AgentStateConfig(
        store=StateStoreService(store_name="agent-workflow"),
    ),
)

runner = AgentRunner()
runner.serve(weather_agent, port=5501)
```

- `llm` is the same `DaprChatClient` for the `llm-provider` component from the previous lab. The agent itself has no OpenAI code.
- `memory` stores the conversation in the Dapr state store `agent-memory`.
- `state` stores the workflow progress in the state store `agent-workflow`. Both are Redis components in the `resources` folder.
- `tools` holds `slow_weather_func`. Open `function_tools.py` in the same folder: it's a Python function with a `@tool` decorator that returns a random temperature for a location. It waits 5 seconds first, to simulate a slow service. That wait gives you time to interrupt the agent later in this lab.
- `AgentRunner.serve` starts a web server on port 5501 with the endpoints for starting a task and reading its status.

## 3. Run the agent

Use the **Dapr CLI** window to go to the demo folder:

```bash,run
cd /root/university-labs/agents/python/demo2-durable-agent-http
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder, `demo2-durable-agent-http`. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

> [!IMPORTANT]
> Wait until the `durable-agent` application is running before continuing. This application keeps running until you stop it.
>
> Open the **Dev Dashboard** tab and check the application health on the **Applications** page: `durable-agent` is ready when the **Health** column shows a green dot. You can also inspect the output of the **Dapr CLI** window.

The output is similar to:

```text,nocopy
Started Dapr with app id "durable-agent". HTTP Port: 3550
```

## 4. Start a task

Use the **curl** window to start a task. The command keeps the instance ID that comes back in a variable:

```bash,run
INSTANCE_ID=$(curl -s -X POST localhost:5501/agent/run -H "Content-Type: application/json" -d '{"task": "What is the weather in London?"}' | jq -r '.instance_id')
```

The request returns right away, while the agent keeps working in the background. Print the ID:

```bash,run
echo $INSTANCE_ID
```

The output is similar to:

```text,nocopy
5c5534554db04e4f8c8b437c8e4fef9d
```

Now look at the **Dapr CLI** window. The agent logs its conversation, and the output is similar to:

```text,nocopy
user:
What is the weather in London?

--------------------------------------------------------------------------------

WeatherAgent(assistant):
Function name: slow_weather_func (Call Id: call_d2t4ejru)
Arguments: {"location":"London"}

--------------------------------------------------------------------------------

slow_weather_func(tool) (Id: call_d2t4ejru):
London: 63F.

--------------------------------------------------------------------------------

WeatherAgent(assistant):
The current temperature in London is 63°F.
```

The words of the answer and the temperature will differ. What matters is the structure: the LLM asked for the tool `slow_weather_func`, the tool ran, and the LLM turned its result into an answer. The agent may print a short summary after that as well.

## 5. Read the status

Use the **curl** window to read the status of the instance:

```bash,run
curl -s localhost:5501/agent/instances/$INSTANCE_ID | jq
```

A run takes about 10 seconds. If `runtime_status` says `RUNNING`, wait a moment and run the command again. The output is similar to:

```json,nocopy
{
  "instance_id": "5c5534554db04e4f8c8b437c8e4fef9d",
  "name": "dapr.agents.WeatherAgent.workflow",
  "runtime_status": "COMPLETED",
  "created_at": "2026-12-02T17:07:43.392543",
  "last_updated_at": "2026-12-02T17:07:51.728727",
  "serialized_input": "{\"task\": \"What is the weather in London?\"}",
  "serialized_output": "{\"content\": \"The current temperature in London is 63°F.\", \"role\": \"assistant\", \"name\": \"WeatherAgent\"}",
  "serialized_custom_status": null,
  "pending_inputs": []
}
```

The agent's task is a workflow named `dapr.agents.WeatherAgent.workflow`, and `runtime_status` is `COMPLETED`.

## 6. See the workflow on the Dev Dashboard

Open the **Dev Dashboard** tab and go to the **Workflows** page. The **Workflow executions** list has a row for the `dapr.agents.WeatherAgent.workflow` instance, with the app `durable-agent` and the status `COMPLETED`. If you ran an earlier task, it is in the list too: pick the row with the instance ID you printed above, or the newest one.

Select the instance. The details show the **Input** (your task), the **Output** (the answer) and the **Events**, the history of the workflow. The activities run in this order:

1. `record_initial_entry` and `load_tools` prepare the task and load the tool.
2. `call_llm` asks the LLM what to do. It answers with a call to `slow_weather_func`.
3. `run_tool` runs the tool.
4. `save_tool_results` stores the tool result.
5. `call_llm` again: the LLM turns the result into an answer.
6. `summarize` and `finalize_workflow` write the final output.

The activity names start with `dapr.agents.WeatherAgent.`. This is the history Dapr saved at each step, and it's what makes the agent durable.

## 7. Interrupt the agent

Now see that durability for yourself. You'll stop the agent while the tool is running, and start it again.

You have to be quick, so read this first. Right after you run the `curl` command below, click into the **Dapr CLI** window and watch the log. As soon as the line `Function name: slow_weather_func` appears, press `Ctrl+C` straight away. The tool takes 5 seconds, so you have a moment, but not much more. Wait until the prompt is back.

Use the **curl** window to start a new task:

```bash,run
INSTANCE_ID=$(curl -s -X POST localhost:5501/agent/run -H "Content-Type: application/json" -d '{"task": "What is the weather in London?"}' | jq -r '.instance_id')
```

> [!NOTE]
> If you are too late and the answer is already printed, the task finished before you stopped it. If you press `Ctrl+C` before the `Function name` line, the agent had not asked for the tool yet. In both cases, run `dapr run -f .` again in the **Dapr CLI** window and wait until the application is running. Then start a new task in the **curl** window with the command above and try the `Ctrl+C` again.

Run the application again in the **Dapr CLI** window, with the same command as before:

```bash,run
dapr run -f .
```

Wait until it's running again: the log shows `slow_weather_func(tool)`, which means the agent picked up the interrupted instance. You didn't send a new request, but the agent continues with it. The log in the **Dapr CLI** window is similar to:

```text,nocopy
slow_weather_func(tool) (Id: call_d2t4ejru):
London: 77F.

--------------------------------------------------------------------------------

WeatherAgent(assistant):
The current temperature in London is 77°F.
```

There is no `user:` block and no new `Function name: slow_weather_func` line. The log starts at the tool result, so the first LLM call was not repeated. Only the interrupted tool call ran again.

![After the restart, the first call_llm comes from the history, run_tool runs again, and the second call_llm runs for the first time.](https://www.diagrid.io/university-images/dapr-agents/2-durable-agent-http/resume-v1.png)

Use the **curl** window to check that the same instance has completed:

```bash,run
curl -s localhost:5501/agent/instances/$INSTANCE_ID | jq
```

The `runtime_status` is `COMPLETED` (wait a few seconds and run it again if it says `RUNNING`). On the Dev Dashboard **Workflows** page, open the instance: it has only one `call_llm` before `run_tool`, and one after. The LLM wasn't asked the same question twice.

## 8. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

You ran a `DurableAgent` behind an HTTP endpoint: each step of a task is a workflow activity that Dapr saves, so the agent picked up an interrupted task after a restart without repeating the LLM call.

## What's next?

In the next lab you'll run the same agent without the HTTP endpoint: a message on a pub/sub topic starts the task.

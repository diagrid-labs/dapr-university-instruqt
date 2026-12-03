# A durable agent triggered by pub/sub

In this lab, you'll run the same `DurableAgent` as in the previous lab, but without an HTTP endpoint: it listens to a pub/sub topic, and a message on that topic starts a task. You'll publish a message with `dapr publish` and follow the workflow on the Dev Dashboard. This hands-on lab takes about 6 minutes to complete.

## Before you start

If an application is still running in the **Dapr CLI** window, stop it by pressing `Ctrl+C`, and wait until the prompt is back.

As in the previous lab, clear the agent registry first, so that an agent from an earlier lab doesn't show up as a tool for the agent in this lab. Use the **Dapr CLI** window:

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'agents:*' | xargs -r redis-cli DEL"
```

The command prints the number of registry entries it deleted. It prints nothing if there were none, and that is fine. Agents register again when they start.

## 1. How this differs from the previous lab

The agent is the same: the same `WeatherAgent`, the same `slow_weather_func` tool, the same memory and workflow state stores. Two things change:

- The agent gets an `AgentPubSubConfig`: the pub/sub component and the topic it listens to.
- The app calls `runner.subscribe` instead of `runner.serve`. There is no web server and no `POST /agent/run`. Nobody calls the agent: it waits for messages, so it's an *ambient agent*.

When a message arrives on the topic, the runner starts a workflow for it, and each step is a workflow activity that Dapr saves, just like before.

## 2. The code

The demo app is `durable-agent-subscriber`. Use the **Editor** tab and open `04_durable_agent_pubsub.py` in the `agents/python/demo3-durable-agent-pubsub/durable-agent-subscriber` folder:

```python,nocopy
pubsub=AgentPubSubConfig(
    pubsub_name="agent-pubsub",
    agent_topic="weather.requests",
    broadcast_topic="agents.broadcast",
),

...

runner = AgentRunner()
try:
    runner.subscribe(weather_agent)
    await wait_for_shutdown()
finally:
    runner.shutdown()
```

- `pubsub_name` is the Dapr pub/sub component, `agent-pubsub` (a Redis component in the `resources` folder).
- `agent_topic` is the topic the agent listens to for tasks. A message on `weather.requests` starts a task.
- `broadcast_topic` is a topic for messages meant for all agents. This lab doesn't use it.
- `runner.subscribe` subscribes the agent to its topics. `wait_for_shutdown` keeps the app alive until you stop it.

## 3. Run the agent

Use the **Dapr CLI** window to go to the demo folder:

```bash,run
cd /root/university-labs/agents/python/demo3-durable-agent-pubsub
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder, `demo3-durable-agent-pubsub`. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

> [!IMPORTANT]
> Wait until the agent has subscribed to its topic before continuing. This application keeps running until you stop it.
>
> Open the **Dev Dashboard** tab, go to the **Subscriptions** page and look for a row with App `durable-agent-subscriber` and Topic `weather.requests`. The row appears a few seconds after you start the app, once the app has called `runner.subscribe`. The `Started Dapr with app id "durable-agent-subscriber"` line in the **Dapr CLI** window and a green dot on the **Applications** page only mean that the Dapr sidecar is up, not that the agent is listening yet.

## 4. Publish a message

The **Dapr CLI** window is busy running the app, so use the **curl** window to publish a message to the `weather.requests` topic:

```bash,run
dapr publish --publish-app-id durable-agent-subscriber --pubsub agent-pubsub --topic weather.requests --data '{"task": "What is the weather in London?"}'
```

The output is similar to:

```text,nocopy
✅  Event published successfully
```

Now look at the **Dapr CLI** window. The message started a task, and the agent logs its conversation. The output is similar to:

```text,nocopy
on-behalf-of durable-agent-subscriber(user):
What is the weather in London?

--------------------------------------------------------------------------------

WeatherAgent(assistant):
Function name: slow_weather_func (Call Id: call_d2t4ejru)
Arguments: {"location":"London"}

--------------------------------------------------------------------------------

slow_weather_func(tool) (Id: call_d2t4ejru):
London: 73F.

--------------------------------------------------------------------------------

WeatherAgent(assistant):
The current temperature in London is 73°F.
```

The words of the answer and the temperature will differ. What matters is the structure: the task came in as a message, the LLM asked for the tool `slow_weather_func`, the tool ran, and the LLM turned its result into an answer. The agent may print a short summary after that as well. The first block starts with `on-behalf-of durable-agent-subscriber(user):` instead of `user:`, because the task came from a message instead of an HTTP request. The whole run takes about 10 seconds. You can also follow the same conversation on the **Logs** page of the Dev Dashboard: select the app `durable-agent-subscriber`.

## 5. See the workflow on the Dev Dashboard

Open the **Dev Dashboard** tab and go to the **Workflows** page. The **Workflow executions** list has a row for the `dapr.agents.WeatherAgent.workflow` instance that the message started, with the app `durable-agent-subscriber` and the status `COMPLETED`. If it says `RUNNING`, refresh the page after a few seconds.

Select the instance. The details show the **Input** (your task), the **Output** (the answer) and the **Events**: the same activities as in the previous lab, from `record_initial_entry` to `finalize_workflow`, with a `run_tool` for the weather tool in between.

You never started this workflow yourself. The message on the topic did, and the agent runs it as a durable workflow, so the task would survive a restart of the app the same way as in the previous lab.

## 6. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

You ran a `DurableAgent` as an ambient agent: it subscribes to a topic, a message started a workflow, and the workflow ran the LLM and tool activities with their state saved at every step.

## What's next?

In the next lab you'll use a workflow that chains together multiple LLM calls.

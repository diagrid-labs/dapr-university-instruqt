# A workflow of agents

In this final lab, you'll run a workflow that calls two agents as child workflows: a triage agent that looks up the customer, and an expert agent that writes a recommendation. You'll follow the parent workflow and both child workflows on the Dev Dashboard. This hands-on lab takes about 8 minutes to complete. At the end of the lab, you can claim the Dapr University Holopin badge for this track.

## Before you start

If an application is still running in the **Dapr CLI** window, stop it by pressing `Ctrl+C`, and wait until the prompt is back.

As in the earlier agent labs, clear the agent registry first. An agent from an earlier lab would otherwise show up as a tool for the agents in this lab. Use the **Dapr CLI** window:

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

```bash,run
docker exec dapr_redis sh -c "redis-cli --scan --pattern 'agents:*' | xargs -r redis-cli DEL"
```

The command prints the number of registry entries it deleted. It prints nothing if there were none, and that is fine. Agents register again when they start.

## 1. Multi-agent systems

A multi-agent system has several specialized agents that work on a problem together. Each agent has its own role, instructions and tools, and something coordinates them. In Dapr Agents, that coordinator can be a Dapr workflow:

1. **Specialized agents:** each agent does one job.
2. **Orchestration:** the workflow decides the order and passes the output of one agent to the next.
3. **Durability:** the workflow engine saves the progress, so a restart continues with the next step.

Here the workflow calls each agent as a *child workflow*. An agent runs as a workflow in its own Dapr app, and the parent workflow starts it with a call to that app and waits for its answer.

![support_workflow in the workflow app calls triage_agent in the triage-agent app as a child workflow first, then expert_agent in the expert-agent app. The triage agent has the tool get_customer_info.](https://www.diagrid.io/university-images/dapr-agents/5-workflow-agents/children-v1.png)

## 2. The code

The demo has three apps, and they start from one `dapr.yaml`: `triage-agent`, `expert-agent` and `workflow`. Use the **Editor** tab and open `06_workflow_agents.py` in the `agents/python/demo5-workflow-agents/workflow` folder:

```python,nocopy
@wfr.workflow(name="support_workflow")
def support_workflow(ctx: wf.DaprWorkflowContext, request: dict) -> str:
    triage_result = yield call_agent(
        ctx,
        "triage_agent",
        input={"task": f"Assist with the following support request:\n\n{request}"},
        app_id="triage-agent",
    )

    recommendation = yield call_agent(
        ctx,
        "expert_agent",
        input={"task": triage_result.get("content", "")},
        app_id="expert-agent",
    )

    return recommendation.get("content", "") if recommendation else ""
```

- `call_agent` starts the agent as a child workflow in the Dapr app named in `app_id` and returns its answer.
- The triage agent runs first. Its answer is the task of the expert agent.
- The workflow app has no endpoint. When it starts, it schedules one `support_workflow` for customer Alice and prints the result.

The agents are in the `triage-agent` and `expert-agent` folders. Open `06_triage_agent.py`: it's a `DurableAgent` with one tool, `get_customer_info`, that returns the plan of a customer. The expert agent has no tools.

Both agents also have this line:

```python,nocopy
registry=AgentRegistryConfig(
    store=StateStoreService(store_name="agent-registry"), team_name="triage"
),
```

Agents register themselves in the `agent-registry` state store, and an agent can use the agents in its team as tools. The `team_name` puts each agent in its own team (`triage` and `expert`), so the agents don't find each other as tools and don't call each other in a loop. The workflow is the only thing that connects them.

## 3. Run the workflow of agents

Use the **Dapr CLI** window to go to the demo folder:

```bash,run
cd /root/university-labs/agents/python/demo5-workflow-agents
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder, `demo5-workflow-agents`. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

Run the three applications using the Dapr CLI:

```bash,run
dapr run -f .
```

The workflow starts by itself a few seconds after the apps are up, and takes about 15 to 20 seconds. The Editor may show a popup about an application running on port 5501 or 5502. Close the popup: there is no UI to open.

## 4. Follow the workflow

In the **Dapr CLI** window, the output of the three apps is mixed. The output is similar to:

```text,nocopy
== APP - workflow == Workflow started: bc777b5415ed43678b86ccaa0c9ac194
== APP - triage-agent == user:
== APP - triage-agent == Assist with the following support request: ...
== APP - triage-agent == triage_agent(assistant):
== APP - triage-agent == Function name: get_customer_info (Call Id: call_B4ro54xYfMps7RUH02T5xXCX)
== APP - triage-agent == Arguments: {"customer_name":"alice"}
== APP - triage-agent == get_customer_info(tool) (Id: call_B4ro54xYfMps7RUH02T5xXCX):
== APP - triage-agent == Customer: Alice, Premium Plan, 5 active services
== APP - workflow == Triage result: Triage Summary: ...
== APP - expert-agent == expert_agent(assistant):
== APP - workflow == Recommendation: ...
== APP - workflow == ✅ Final Recommendation:
```

The words will differ. What matters is the structure:

- The triage agent asked the LLM, the LLM asked for the tool `get_customer_info`, and the tool returned the customer details.
- The workflow printed `Triage result`, and only then did the expert agent run and the workflow print `Recommendation`.
- The workflow finished with `Final Recommendation`. The `Triage result` line can show up twice, because Dapr replays the workflow code to rebuild its state.

## 5. See the workflows on the Dev Dashboard

Open the **Dev Dashboard** tab and go to the **Workflows** page. The **Workflow executions** list shows the parent, `support_workflow`, with the app `workflow` and the status `COMPLETED`. If you ran the workflow before, each run has its own rows: pick the newest `support_workflow` row. Switch on **Show child workflows** to see the other two rows:

- `dapr.agents.triage_agent.workflow` in the app `triage-agent`
- `dapr.agents.expert_agent.workflow` in the app `expert-agent`

Select the `support_workflow` instance. The **Events** show the two child workflows being created, one after the other, and completing. Select a child to see the agent's own steps: the LLM calls and the `get_customer_info` tool call.

In the newest run there are exactly two child workflows, one per agent. That's the workflow doing the orchestration, and not the agents deciding to call each other.

## 6. Stop the applications

Use the **Dapr CLI** window to stop the applications by pressing `Ctrl+C`.

---

You used a Dapr workflow to orchestrate two agents. Each agent ran as a child workflow in its own app, and the workflow engine kept the order and the progress.

Here is what you did in this track:

1. **Call an LLM through Dapr:** you called an LLM with `DaprChatClient`, with the provider and its key in Dapr components.
2. **A durable agent with an HTTP endpoint:** you ran a `DurableAgent` with a tool, started a task with `curl`, and saw it finish after a restart.
3. **A durable agent triggered by pub/sub:** you ran the same agent as an ambient agent that a message on a topic put to work.
4. **An LLM workflow:** you ran a workflow that chains two LLM calls in a fixed order.
5. **A workflow of agents:** you ran a workflow that calls a triage agent and an expert agent as child workflows.

## Collect your badge & provide feedback

Congratulations! 🎉 You've completed the Dapr University Dapr Agents learning track! Click **Finish & Exit** below to finish the lab 🚀. Please take a moment to rate this training and provide feedback in the next step, so we can keep improving it.

All code samples in this track come from the [Dapr Agents](https://github.com/dapr/dapr-agents/) repository, in the `quickstarts` folder. Give the repo a star and clone it to use as reference material for your next Dapr Agents project.

Collect the Dapr University badge for this track by following [this link to the Holopin platform](https://holopin.io/collect/cmcnbixyg090907l820ki10nd). You'll need a GitHub account to claim the badge.

[![Dapr University Dapr Agents badge](https://www.diagrid.io/university-images/dapr-agents/5-workflow-agents/Diagrid-Dapr-Uni-Agents_x500-v1.png)](https://holopin.io/collect/cmcnbixyg090907l820ki10nd)

## Next steps

We have more opportunities for you to learn and share knowledge:

**Try another university track**
- [Dapr Agents Advanced: add automatic web context with hooks](https://www.diagrid.io/university/dapr-agents-advanced)
- [Make MAF agents reliable with Dapr Workflow](https://www.diagrid.io/university/ai-agents-maf)

**Try these Dapr tools**
- [Dapr Dev Dashboard](https://docs.diagrid.io/dapr-open-source/dapr-dev-dashboard/), a free & OSS companion tool for local Dapr development.
- [Dapr Ops Dashboard](https://docs.diagrid.io/dapr-open-source/dapr-ops-dashboard/), a free SaaS solution that automates the operational management of Dapr on Kubernetes.

**Join the community**
- Join the [Dapr Discord](https://diagrid.ws/dapr-discord) where thousands of developers share knowledge about Dapr. There are dedicated *#workflow*, *#agents* and language channels.
- Register for one of [our webinars](https://www.diagrid.io/webinars) to learn more about building reliable applications.

<instruqt-completion text="You've completed Dapr Agents!"></instruqt-completion>

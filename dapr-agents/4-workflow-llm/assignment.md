# An LLM workflow

In this lab, you'll run a Dapr workflow that chains two LLM calls in a fixed order: first an outline, then a blog post based on that outline. You'll see the result in the **Dapr CLI** window and the two steps on the Dev Dashboard. This hands-on lab takes about 6 minutes to complete.

## Before you start

If an application is still running in the **Dapr CLI** window, stop it by pressing `Ctrl+C`, and wait until the prompt is back.

## 1. Workflows and agents

The previous labs used a `DurableAgent`: the LLM decides which tool to call and when it's done. A Dapr workflow works the other way around. You decide the steps, and the LLM does the work inside them.

A workflow is a structured process where LLM calls and tools run in a sequence that you define. Compared to an autonomous agent, it gives you:

- Structure and predictability from the workflow definition.
- Intelligence and flexibility from the LLM calls inside the steps.
- Reliability and durability from the Dapr workflow engine: every step is saved, so a restart doesn't repeat the LLM calls that already finished.

This suits business-critical processes, where you need the intelligence of an LLM and the reliability of regular software.

## 2. The code

The demo app is `workflow-llms`. Use the **Editor** tab and open `05_workflow_llm.py` in the `agents/python/demo4-workflow-llm/workflow-llms` folder:

```python,nocopy
@wfr.workflow(name="analyze_topic")
def analyze_topic(ctx: DaprWorkflowContext, topic: str):
    outline = yield ctx.call_activity(create_outline, input=topic)
    blog_post = yield ctx.call_activity(write_blog, input=outline)
    return blog_post


@wfr.activity(name="create_outline")
def create_outline(ctx, topic: str) -> str:
    return str(llm.generate(messages=f"Create a very short outline about the topic '{topic}'. ..."))


@wfr.activity(name="write_blog")
def write_blog(ctx, outline: str) -> str:
    return str(llm.generate(messages=f"Write a short (2 paragraphs) friendly blog post following this outline:\n{outline}"))
```

- The workflow `analyze_topic` calls two activities in order. The output of `create_outline` is the input of `write_blog`.
- Each activity makes one call to the LLM with the same `DaprChatClient` as in the first lab, so the `llm-provider` component does the work.
- Dapr saves the result of each activity. If the app stops after the outline, it continues with the blog post and doesn't ask the LLM for the outline again.
- When the app starts, it schedules one workflow for the topic `AI Agents`, waits until it completes and prints the result. There is no HTTP endpoint and no agent.

## 3. How this works

1. The first activity asks the LLM for an outline of the topic.
2. The outline is the input of the second activity, which asks the LLM for the blog post.
3. The blog post is the output of the workflow. The workflow engine saves the result of every step, so the order and the progress don't depend on the LLM.

## 4. Run the workflow

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

Use the **Dapr CLI** window to go to the demo folder:

```bash,run
cd /root/university-labs/agents/python/demo4-workflow-llm
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder, `demo4-workflow-llm`. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

The workflow starts by itself, and the result appears after about 15 seconds. The output is similar to:

```text,nocopy
== APP - workflow-llms == Workflow started: 1a5b9f0c3c2d4e6f8a7b6c5d4e3f2a1b
== APP - workflow-llms == Outline: results=[LLMChatCandidate(message=AssistantMessage(content='1. What AI agents are ...

== APP - workflow-llms == ✅ Final Blog Post:
== APP - workflow-llms == "results=[LLMChatCandidate(message=AssistantMessage(content='**Understanding AI Agents** ...
```

The text of the blog post will differ. What matters is the structure: the workflow started, the outline came first, and the final blog post is the result of the workflow. The outline line can show up twice. The `print` is in the workflow code itself, and Dapr runs that code again (a replay) to rebuild its state after an activity completes. The activities themselves run once. The result is the raw response object of the LLM call, not plain text, because the demo converts the response with `str()`.

The app exits when it's done. The Dapr sidecar keeps running, so the Dev Dashboard can still show the workflow.

## 5. See the workflow on the Dev Dashboard

Open the **Dev Dashboard** tab and go to the **Workflows** page. The **Workflow executions** list has a row for `analyze_topic` with the app `workflow-llms` and the status `COMPLETED`. If you ran the workflow before, there is a row for each run: pick the newest one.

Select the instance. The details show the **Input** (`AI Agents`), the **Output** (the blog post) and the **Events**: a `create_outline` activity, followed by a `write_blog` activity. These are the two steps of the workflow, in the order they ran.

## 6. Stop the application

Use the **Dapr CLI** window to stop the Dapr sidecar by pressing `Ctrl+C`.

---

You ran a Dapr workflow that chains two LLM calls. You wrote the sequence, and Dapr made every step durable.

## What's next?

In the next lab you'll use a workflow that calls two agents as child workflows.

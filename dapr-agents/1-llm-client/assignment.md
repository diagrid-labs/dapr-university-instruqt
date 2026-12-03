# Call an LLM through Dapr

In this lab, you'll call a large language model (LLM) from a Python script that has no LLM provider code: the script talks to its Dapr sidecar, and the sidecar talks to OpenAI. This hands-on lab takes about 7 minutes to complete.

## Before you start

The terminals, and the applications running in them, stay as they are when you move between labs. If an application is still running in the **Dapr CLI** window, stop it by pressing `Ctrl+C`, and wait until the prompt is back.

An OpenAI API key has already been provisioned for this sandbox, so you don't need to bring your own. Use the **Dapr CLI** window to check that it is there:

> [!IMPORTANT]
> When you use the *Run* button on a command, select the matching terminal from the dropdown that appears.

```bash,run
ls /root/university-labs/agents/python/secrets.json
```

The key is ready when the output is the path of `secrets.json`, the file the demos read the key from. If the output says `No such file or directory`, the key was not provisioned: restart this track from Dapr University. If the file is still missing after that, send me [an email](mailto:marc@diagrid.io) and we'll figure it out together.

## 1. What is Dapr Agents?

Dapr Agents is a Python framework for building AI agents that keep working when things go wrong. It is built on Dapr, the open source runtime for distributed applications, and it uses Dapr features you may know from other labs:

- **The Conversation API** is how an agent talks to an LLM. The agent calls the Dapr sidecar, and a Dapr component connects the sidecar to the LLM provider.
- **Workflows** make an agent durable. Every step an agent takes is a workflow activity that Dapr saves, so a crashed agent can carry on where it stopped.
- **State stores and pub/sub** hold an agent's memory and let agents be started by messages and talk to each other.

Dapr Agents has two kinds of agents:

- **`Agent`** is stateless. It talks to the LLM and calls tools, and when the process stops, its work is gone.
- **`DurableAgent`** runs each task as a Dapr workflow, so its steps and conversation survive a restart.

You'll meet `DurableAgent` in the next labs. In this lab you start with the layer underneath: a single call to an LLM through the Conversation API, with no agent at all.

## 2. The components

The demos in this track use two Dapr components. Use the **Editor** tab and open the `resources` folder. It holds the components that every demo in this track shares.

`llm-provider.yaml` is the Conversation component:

```yaml,nocopy
apiVersion: dapr.io/v1alpha1
kind: Component
metadata:
  name: llm-provider
spec:
  type: conversation.openai
  version: v1
  metadata:
  - name: key
    secretKeyRef:
      name: openai-api-key
      key: openai-api-key
  - name: model
    value: gpt-4.1-mini
auth:
  secretStore: local-secret-store
```

The type `conversation.openai` and the `model` tell the sidecar which provider and which model to call. The API key is not in the file. `secretKeyRef` tells Dapr to look up the secret `openai-api-key` in the secret store `local-secret-store`.

`local-secret-store.yaml` is that secret store:

```yaml,nocopy
apiVersion: dapr.io/v1alpha1
kind: Component
metadata:
  name: local-secret-store
spec:
  type: secretstores.local.file
  version: v1
  metadata:
  - name: secretsFile
    value: ../../secrets.json
  - name: nestedSeparator
    value: ":"
```

It reads its secrets from the file `secrets.json` at the top of the Editor's file tree (`/root/university-labs/agents/python` in the terminal), where the sandbox setup put your key. The path is relative to the folder of the app, which is why it goes up two levels. There is no need to open `secrets.json`.

Together, the two components connect the app to OpenAI:

![llm-client sends the prompt to its Dapr sidecar, which calls OpenAI through the llm-provider component and reads the API key openai-api-key from local-secret-store, which reads secrets.json.](https://www.diagrid.io/university-images/dapr-agents/1-llm-client/conversation-v1.png)

A local file is convenient for development. In production you would use a secret store such as HashiCorp Vault, Azure Key Vault or AWS Secrets Manager, and the `llm-provider` component would stay the same.

> [!NOTE]
> Switching to another LLM provider is a component change, not a code change. Dapr supports many conversation components, such as Anthropic, Google AI, Mistral and Hugging Face. You change the `type` and the `metadata` of the component and keep the name `llm-provider`. In this sandbox only an OpenAI key is provisioned. See the [Dapr Conversation components](https://docs.dapr.io/reference/components-reference/supported-conversation/) for the list.

## 3. The code

The demo app is `llm-client`. Use the **Editor** tab and open `01_llm_client.py` in the `demo1-llm-client/llm-client` folder:

```python,nocopy
from dapr_agents.llm import DaprChatClient
from dapr_agents.types import LLMChatResponse

# Basic chat completion
llm = DaprChatClient(component_name="llm-provider")
response: LLMChatResponse = llm.generate(
    "Guess what is the weather in London right now!"
)

print("Response: ", response.get_message().content)
```

`DaprChatClient(component_name="llm-provider")` is a thin client for the Dapr Conversation API. It doesn't know which provider is behind the component. `generate` sends the prompt to the sidecar, the sidecar calls OpenAI with the key from the secret store, and the answer comes back as the response.

## 4. Run the demo

Use the **Dapr CLI** window to go to the demo folder:

```bash,run
cd /root/university-labs/agents/python/demo1-llm-client
```

> [!IMPORTANT]
> Run `dapr run -f .` from inside the demo folder, `demo1-llm-client`. The `resourcesPaths` in `dapr.yaml` are relative to that folder.

Run the application using the Dapr CLI:

```bash,run
dapr run -f .
```

> [!NOTE]
> When the app starts, the Editor shows a popup saying *Your application running on port `<number>` is available*. Close the popup, or click the settings gear to dismiss it. There is no UI to open, so don't click *Open in Browser*.

It takes a few seconds for the answer to appear, because the call goes all the way to OpenAI. The **Dapr CLI** window shows a line similar to this:

```text,nocopy
== APP - llm-client == Response:  I don't have access to real-time data, so I can't tell you the current weather in London. For the most accurate and up-to-date information, I recommend checking a reliable weather website or app.
```

The words of the answer will differ. The model has no tools in this lab, so it can't look up the weather and usually says so. What matters is that the `Response:` line is there: your script called an LLM through Dapr.

> [!NOTE]
> If the **Dapr CLI** window shows an error with `401` instead of a `Response:` line, the OpenAI API key isn't valid. Restart this track from Dapr University. If it still happens after that, send me [an email](mailto:marc@diagrid.io).

After the answer, the script ends with `Exited App successfully`. The app has stopped, but its Dapr sidecar keeps running until you press `Ctrl+C`.

## 5. See the components on the Dev Dashboard

Open the **Dev Dashboard** tab and go to the **Components** page. It lists the components that Dapr loaded, including:

- `llm-provider`, with the type `conversation.openai`
- `local-secret-store`, with the type `secretstores.local.file`

The list also has the `agent-*` and `runtime-config` components that the later labs use: they sit in the same `resources` folder. The **Applications** page lists `llm-client`, the app that loaded them.

## 6. Why go through the Conversation API?

Calling the LLM through Dapr instead of with a provider's SDK gives you:

1. **Provider flexibility.** Switch between providers such as OpenAI, Anthropic or Azure by changing the component, without changing your code.
2. **Secret management.** The API key comes from a secret store, not from your code or your component file.
3. **Caching.** Dapr can cache the responses to identical prompts, which lowers cost and latency.
4. **PII obfuscation.** Personal data such as phone numbers and email addresses can be removed from prompts and responses.
5. **Resiliency.** Retry policies, timeouts and circuit breakers protect your app from an LLM outage.
6. **Tracing.** Dapr's observability features help you monitor and debug LLM calls.

## 7. Stop the applications

Use the **Dapr CLI** window to stop the application by pressing `Ctrl+C`.

---

You called an LLM through the Dapr Conversation API: the script has no provider code and no key, and the components decide which model answers.

## What's next?

In the next lab you'll replace the plain LLM call with a `DurableAgent`: an agent with a tool and an HTTP endpoint, whose workflow Dapr saves at every step.

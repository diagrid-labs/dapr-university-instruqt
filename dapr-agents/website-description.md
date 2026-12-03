An AI agent that calls an LLM and runs tools can fail halfway: a crash, a restart, a slow tool. Dapr Agents lets you write agents that save every step and carry on from the last completed one.

In this 40-minute self-paced track you'll use Dapr Agents from Python, against OpenAI through the Dapr Conversation API. You'll start by calling an LLM through Dapr, then run a durable agent behind an HTTP endpoint, stop it while it runs a tool, and watch it finish after the restart.

Next you'll trigger the same agent with a pub/sub message, and build a workflow that chains LLM calls. Finally you'll run a workflow that orchestrates two agents as child workflows, and follow all of it in the Dapr Dev Dashboard.

You'll finish knowing what makes an agent durable, when to use a workflow instead of an autonomous agent, and how the pieces fit together.

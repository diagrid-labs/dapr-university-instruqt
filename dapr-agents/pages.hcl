resource "page" "llm_client" {
  title = "Call an LLM through Dapr"
  file  = "1-llm-client/assignment.md"
}

resource "page" "durable_agent_http" {
  title = "A durable agent with an HTTP endpoint"
  file  = "2-durable-agent-http/assignment.md"
}

resource "page" "durable_agent_pubsub" {
  title = "A durable agent triggered by pub/sub"
  file  = "3-durable-agent-pubsub/assignment.md"
}

resource "page" "workflow_llm" {
  title = "An LLM workflow"
  file  = "4-workflow-llm/assignment.md"
}

resource "page" "workflow_agents" {
  title = "A workflow of agents"
  file  = "5-workflow-agents/assignment.md"
}

resource "lab" "main" {
  title       = "Dapr Agents - Durable AI Agents and Agentic Workflows"
  description = <<-EOT
    *To begin, click the **Start** button. Setting up your sandbox takes around 2-3 minutes. Meanwhile, click the full screen icon in the top right to give the lab more space.*

    In this self-paced track, you'll learn:
    - What Dapr Agents is, and how it calls an LLM through the Dapr Conversation API
    - How a durable agent with an HTTP endpoint saves every step, and picks up where it left off after a restart
    - How a durable agent is triggered by a pub/sub message
    - How a workflow combines LLM calls in a fixed, durable order
    - How a workflow orchestrates agents as child workflows

    You'll probably need around 35 minutes to complete the 5 labs.

    The sandbox is available for 40 minutes in total, and you can extend that time by 10 minutes. If you are inactive for 10 minutes, the sandbox times out. After a timeout, you need to restart the track.

    Complete the track to collect the Dapr University Dapr Agents badge.

    <img src="https://www.diagrid.io/university-images/dapr-agents/5-workflow-agents/Diagrid-Dapr-Uni-Agents_x500-v1.png" alt="Dapr University Dapr Agents badge" width="192" height="192">

    Enjoy some cellular automata art while the sandbox is being prepared.

    <iframe src="https://www.diagrid.io/demos/sketches/dapr-university.html" width="500" height="500"></iframe>
  EOT

  settings {
    timelimit {
      duration   = "40m"
      extend     = "10m"
      show_timer = true
    }

    idle {
      enabled      = true
      timeout      = "10m"
      show_warning = true
    }
  }

  layout = resource.layout.main

  content {
    chapter "agents" {
      title = "Dapr Agents"

      page "llm_client" {
        reference = resource.page.llm_client
      }

      page "durable_agent_http" {
        reference = resource.page.durable_agent_http
      }

      page "durable_agent_pubsub" {
        reference = resource.page.durable_agent_pubsub
      }

      page "workflow_llm" {
        reference = resource.page.workflow_llm
      }

      page "workflow_agents" {
        reference = resource.page.workflow_agents
      }
    }
  }
}

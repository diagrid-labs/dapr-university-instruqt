resource "lab" "main" {
  title       = "Durable Agents - Durable execution for AI agents on Diagrid"
  description = <<-EOT
    *To begin, click the **Start** button. Setting up your sandbox takes around 2-3 minutes. Meanwhile, click the full screen icon in the top right to give the lab more space.*

    In this self-paced track, you'll learn:
    - Why an agent that calls tools needs durable execution, and what Diagrid adds on top of Dapr Workflow
    - How to run an agent built with CrewAI, LangGraph or Strands against Diagrid, and read its run in the Diagrid Console
    - What happens when an agent crashes halfway through its tools, and how it resumes from the last completed step
    - How to find, terminate, rerun and purge an agent run from the CLI, and read what it did in the Diagrid Console

    You'll probably need around 30 minutes to complete the 4 labs.

    The sandbox is available for 45 minutes in total, and you can extend that time by 10 minutes. If you are inactive for 10 minutes, the sandbox times out. After a timeout, you need to restart the track.

    **This track runs against your own Diagrid account**, which you'll create on the first page if you don't have one. The free plan is permanent, and a project with no activity for 7 days is deleted on its own, so there is nothing to clean up afterwards. The project you create is yours to keep.

    *Ship's log, starship Meridian, stardate 47659.2.* Hull plating on deck 7 reports a fault, and the damage-control officer works the same three steps every time: read the sensor log, check power routing, order the repair. Checking power routing is slow, and the officer is an AI agent that can be interrupted mid-check by anything from a deploy to a power cut.

    Over four labs you'll run that officer against Diagrid, crash it with its tools half-done, and watch it carry on from where it stopped rather than starting the sequence again.

    Enjoy some cellular automata art while the sandbox is being prepared.

    <iframe src="https://www.diagrid.io/demos/sketches/dapr-university.html" width="500" height="500"></iframe>
  EOT

  settings {
    timelimit {
      duration   = "45m"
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
    chapter "durable_agents" {
      title = "Durable Agents"

      page "durable_agents" {
        reference = resource.page.durable_agents
      }

      page "run_the_agent" {
        reference = resource.page.run_the_agent
      }

      page "crash_and_resume" {
        reference = resource.page.crash_and_resume
      }

      page "operate_the_run" {
        reference = resource.page.operate_the_run
      }
    }
  }
}

resource "lab" "main" {
  title       = "Dapr Workflows and Actors - When to Use Which, and How They Work Together"
  description = <<-EOT
    *To begin, click the **Start** button. Setting up your sandbox takes around 2-3 minutes. Meanwhile, click the full screen icon in the top right to give the lab more space.*

    In this self-paced track, you'll learn:
    - Why an actor is a thing and a workflow is a process, and why workflows run on actors themselves
    - What a crash halfway through a multi-step operation leaves behind with actors, and how a workflow carries on after the last completed step
    - What a workflow pays for durability on every step, and why a stream of small updates to one thing fits an actor
    - How a workflow waits for a timer and a person in straight-line code, and shows what it's waiting on
    - How an actor notices a problem, a workflow runs the process, and the actor's state stops it from running twice

    You'll probably need around 35 minutes to complete the 5 labs.

    This track compares the two building blocks rather than teaching them from scratch. New to Dapr workflows or actors? The [Dapr Workflow 101](https://www.diagrid.io/university/dapr-workflow) and [Dapr Actors](https://www.diagrid.io/university/dapr-actors) tracks cover each one in depth. They help, but you don't need them.

    The sandbox is available for 45 minutes in total, and you can extend that time by 10 minutes. If you are inactive for 10 minutes, the sandbox times out. After a timeout, you need to restart the track.

    *Ship's log, starship Meridian, stardate 47652.3.* Hours into the Tessaly Drift, a micrometeorite field, the hull sensors in section A disagree with each other. Captain Ilsa Varn won't take the ship any deeper until engineering can trust the hull readings.

    Lieutenant Commander Dayo Okafor, the chief engineer, has put you on it. You'll bring the sensor grid back up and find out why section A can't agree, and you'll pick the right Dapr tool for each job on the way.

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
    chapter "workflows-actors" {
      title = "Dapr Workflows and Actors"

      page "thing_and_process" {
        reference = resource.page.thing_and_process
      }

      page "crash_halfway" {
        reference = resource.page.crash_halfway
      }

      page "telemetry_firehose" {
        reference = resource.page.telemetry_firehose
      }

      page "waiting" {
        reference = resource.page.waiting
      }

      page "better_together" {
        reference = resource.page.better_together
      }
    }
  }
}

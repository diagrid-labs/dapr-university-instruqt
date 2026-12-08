resource "lab" "main" {
  title       = "Dapr Actors - Virtual Actors with State, Timers and Reminders"
  description = <<-EOT
    *To begin, click the **Start** button. Setting up your sandbox takes around 2-3 minutes. Meanwhile, click the full screen icon in the top right to give the lab more space.*

    In this self-paced track, you'll learn:
    - What a virtual actor is: an ID with its own state, activated on its first call and deactivated when idle
    - How turn-based concurrency keeps 100 concurrent updates to one actor from overwriting each other, and what it costs
    - How one actor calls others, and why a refusal is a result value rather than an exception
    - How timers and reminders differ, and why only a reminder survives a restart

    You'll probably need around 25 minutes to complete the 4 labs.

    The sandbox is available for 30 minutes in total, and you can extend that time by 10 minutes. If you are inactive for 10 minutes, the sandbox times out. After a timeout, you need to restart the track.

    *Ship's log, starship Meridian, stardate 47628.1.* The ship is docked at Calder Station, taking on cargo before a long run out. The quartermaster has the whole deck crew loading a single cargo hold at once, and a manifest that has to come out right. Lieutenant Commander Dayo Okafor, the chief engineer, wants the air on the cargo deck handled before the ship leaves.

    Over four labs you'll build that into the ship's console: a running count per cargo hold that doesn't need the hold kept open, a count that stays right when the whole crew loads at once, a quartermaster that moves crates between holds and refuses a move it cannot make, and a scrubber cycle on deck 7 that comes back after the console restarts.

    Complete the track to collect the Dapr University Dapr Actors badge.

    <img src="https://www.diagrid.io/university-images/dapr-actors/4-life-support/Diagrid-Dapr-Uni-badge-actors_x300-v1.png" alt="Dapr University Dapr Actors badge" width="192" height="192">

    Enjoy some cellular automata art while the sandbox is being prepared.

    <iframe src="https://www.diagrid.io/demos/sketches/dapr-university.html" width="500" height="500"></iframe>
  EOT

  settings {
    timelimit {
      duration   = "30m"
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
    chapter "actors" {
      title = "Dapr Actors"

      page "cargo_holds" {
        reference = resource.page.cargo_holds
      }

      page "loading_frenzy" {
        reference = resource.page.loading_frenzy
      }

      page "quartermaster" {
        reference = resource.page.quartermaster
      }

      page "life_support" {
        reference = resource.page.life_support
      }
    }
  }
}

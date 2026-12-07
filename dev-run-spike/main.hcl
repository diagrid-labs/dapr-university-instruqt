resource "lab" "main" {
  title       = "diagrid dev run spike (DEV-1032)"
  description = <<-EOT
    Throwaway lab. It exists to prove that `diagrid dev run` establishes a local app connection from inside an Instruqt sandbox VM. Delete it once that is answered.

    Not for learners. Do not publish.
  EOT

  settings {
    timelimit {
      duration   = "45m"
      extend     = "10m"
      show_timer = true
    }

    idle {
      enabled      = true
      timeout      = "15m"
      show_warning = true
    }
  }

  layout = resource.layout.main

  content {
    chapter "spike" {
      title = "dev run spike"

      page "dev_run" {
        reference = resource.page.dev_run
      }
    }
  }
}

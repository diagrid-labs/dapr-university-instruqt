resource "lab" "main" {
  title       = "Console tab spike (DEV-1031)"
  description = <<-EOT
    Throwaway lab. It exists to answer three questions about putting the Diagrid Console in an Instruqt 2.0 tab, and should be deleted once they are answered.

    Not for learners. Do not publish.
  EOT

  settings {
    timelimit {
      duration   = "30m"
      extend     = "10m"
      show_timer = true
    }

    # 5m rather than the usual 10m on purpose: question 3 is whether the idle timer keeps
    # counting while you are reading inside a detached Console window, and a 5-minute
    # timeout answers that in five minutes instead of ten.
    idle {
      enabled      = true
      timeout      = "5m"
      show_warning = true
    }
  }

  layout = resource.layout.main

  content {
    chapter "spike" {
      title = "Console tab spike"

      page "console" {
        reference = resource.page.console
      }
    }
  }
}

# The real lab's layout, minus the Editor: this spike is about the terminal and the
# connection, not about reading code.
resource "layout" "main" {
  column {
    width = "40"

    instructions {}
  }

  column {
    width = "60"

    row {
      height = "50"

      tab "console" {
        target = resource.virtual_browser.console
        title  = "Diagrid Console"
        active = true
      }
    }

    row {
      height = "50"

      column {
        tab "diagrid_cli" {
          target = resource.terminal.diagrid_cli
          title  = "Diagrid CLI"
          active = true
        }
      }

      column {
        tab "curl" {
          target = resource.terminal.curl
          title  = "curl"
          active = true
        }
      }
    }
  }
}

resource "layout" "main" {
  column {
    width = "40"

    instructions {}
  }

  # Right side: one panel on top with two tabs, the Diagrid Console and the Editor (open by
  # default), each replacing the other when selected; underneath, the two terminals side by side,
  # so both stay visible (the assignments' Run buttons only send commands to a terminal that is
  # shown on the current page). The terminal columns have no width so they share the row equally.
  column {
    width = "60"

    row {
      height = "60"

      # Declared before the Editor on purpose: in dapr-workflow-101, with the Editor declared
      # first and `active = true`, the lab still opened on the last tab in the panel. Declaration
      # order wins over `active`, so the tab the lab should open on goes last.
      tab "console" {
        target = resource.virtual_browser.console
        title  = "Diagrid Console"
        active = false
      }

      tab "editor" {
        target = resource.service.editor
        title  = "Editor"
        active = true
      }
    }

    row {
      height = "40"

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

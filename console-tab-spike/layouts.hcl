# Deliberately the layout the real lab will use (spec 5.1), so whatever this spike
# learns about tab behaviour transfers instead of having to be re-learned.
resource "layout" "main" {
  column {
    width = "40"

    instructions {}
  }

  column {
    width = "60"

    row {
      height = "60"

      # Console first, Editor last with active = true. The reference lab records that
      # declaration order beats `active`, so this ordering is the one being tested.
      tab "console" {
        target = resource.external_website.console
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

      tab "shell" {
        target = resource.terminal.shell
        title  = "Terminal"
        active = true
      }
    }
  }
}

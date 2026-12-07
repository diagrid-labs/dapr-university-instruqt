# The resource under test. Everything else here exists only to give it a lab to live in.
resource "external_website" "console" {
  url = "https://catalyst.diagrid.io"
}

# The Editor, so the spike also exercises the real lab's two-tabs-in-one-panel layout
# rather than testing the Console tab in isolation.
resource "service" "editor" {
  target = module.sandbox.output.vm
  port   = 8888
  scheme = "http"
  path   = "/"
}

resource "terminal" "shell" {
  target            = module.sandbox.output.vm
  shell             = "/bin/bash"
  working_directory = "/root/university-labs/durable-agents"
}
